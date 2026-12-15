-- Accrue the new specialist team's personal passive income only after a
-- player's trusted bigint wallet has been opened. Legacy manager aggregates
-- and their count*120 contract are deliberately untouched.
begin;

create table game_economy.personal_manager_income_state (
  player uuid not null references auth.users(id) on delete cascade,
  specialist smallint not null,
  settled_at timestamptz not null,
  rate_level smallint not null check(rate_level between 1 and 11),
  remainder numeric not null default 0 check(remainder >= 0 and remainder < 3600),
  pending_coins bigint not null default 0 check(pending_coins >= 0),
  primary key(player,specialist),
  foreign key(player,specialist) references tycoon.private_build_specialists(player,specialist) on delete cascade
);
alter table game_economy.personal_manager_income_state enable row level security;
revoke all on game_economy.personal_manager_income_state from public,anon,authenticated,service_role;

create table game_economy.personal_manager_income_requests (
  player uuid not null references auth.users(id) on delete cascade,
  request_id uuid not null,
  amount bigint not null check(amount >= 0),
  balance_after bigint not null check(balance_after >= 0),
  created_at timestamptz not null default clock_timestamp(),
  primary key(player,request_id)
);
alter table game_economy.personal_manager_income_requests enable row level security;
revoke all on game_economy.personal_manager_income_requests from public,anon,authenticated,service_role;

-- Exact copy of Godot Economy.manager_rate(level), with the result interpreted
-- as coins per hour. This is a formula version, not a configurable tariff.
create function game_economy.personal_manager_rate_v1(p_level integer)
returns bigint language plpgsql immutable strict set search_path='' as $$
declare n integer; bands integer; remainder_levels integer; stepped bigint;
begin
  if p_level not between 1 and 11 then raise exception 'Invalid specialist level' using errcode='22023'; end if;
  n:=p_level-1;
  bands:=n/10;
  remainder_levels:=n%10;
  stepped:=10*bands*(bands+1)/2 + remainder_levels*(bands+1);
  return 5*p_level + stepped - n;
end $$;
revoke all on function game_economy.personal_manager_rate_v1(integer) from public,anon,authenticated,service_role;

create function game_economy.settle_personal_manager_income_v1(
  p_player uuid,p_specialist integer,p_is_free boolean,p_at timestamptz default clock_timestamp()
) returns bigint language plpgsql volatile security definer set search_path='' as $$
declare state_row game_economy.personal_manager_income_state%rowtype;
  current_level integer; enabled_at timestamptz; elapsed numeric; units numeric; earned bigint:=0; effective_at timestamptz;
begin
  if p_player is null or p_specialist not between 0 and 39 or p_at is null then
    raise exception 'Invalid manager income settlement' using errcode='22023';
  end if;
  -- Shared order with tap/purchase/cutover: player lock 741, then bigint lock 239857.
  perform pg_advisory_xact_lock(hashtextextended(p_player::text,741));
  perform pg_advisory_xact_lock(hashtextextended(p_player::text,239857));
  effective_at:=greatest(p_at,clock_timestamp());
  select s.level into current_level from tycoon.private_build_specialists s
    where s.player=p_player and s.specialist=p_specialist;
  if not found then return 0; end if;
  select w.imported_at into enabled_at from game_economy.personal_wallet_bigint w where w.player=p_player;
  if not found then enabled_at:=effective_at; end if;
  insert into game_economy.personal_manager_income_state(player,specialist,settled_at,rate_level)
    values(p_player,p_specialist,effective_at,current_level) on conflict do nothing;
  select * into strict state_row from game_economy.personal_manager_income_state
    where player=p_player and specialist=p_specialist for update;
  if p_is_free and enabled_at<effective_at then
    elapsed:=greatest(0,extract(epoch from effective_at-greatest(state_row.settled_at,enabled_at)));
    units:=elapsed*game_economy.personal_manager_rate_v1(state_row.rate_level)+state_row.remainder;
    earned:=floor(units/3600)::bigint;
    state_row.remainder:=units-earned*3600;
  end if;
  update game_economy.personal_manager_income_state set settled_at=effective_at,
    rate_level=current_level,remainder=state_row.remainder,pending_coins=pending_coins+earned
    where player=p_player and specialist=p_specialist;
  return earned;
end $$;
revoke all on function game_economy.settle_personal_manager_income_v1(uuid,integer,boolean,timestamptz) from public,anon,authenticated,service_role;

create function game_economy.seed_personal_manager_income_v1()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  perform pg_advisory_xact_lock(hashtextextended(new.player::text,741));
  perform pg_advisory_xact_lock(hashtextextended(new.player::text,239857));
  insert into game_economy.personal_manager_income_state(player,specialist,settled_at,rate_level)
    values(new.player,new.specialist,clock_timestamp(),new.level)
    on conflict(player,specialist) do nothing;
  return new;
end $$;
revoke all on function game_economy.seed_personal_manager_income_v1() from public,anon,authenticated,service_role;
create trigger seed_personal_manager_income_v1 after insert on tycoon.private_build_specialists
for each row execute function game_economy.seed_personal_manager_income_v1();

create function game_economy.settle_personal_manager_level_change_v1()
returns trigger language plpgsql security definer set search_path='' as $$
declare earned bigint; busy_now boolean;
begin
  if new.level=old.level then return new; end if;
  perform pg_advisory_xact_lock(hashtextextended(new.player::text,741));
  perform pg_advisory_xact_lock(hashtextextended(new.player::text,239857));
  select exists(select 1 from tycoon.private_build_orders o where o.worker=new.player
    and o.specialist=new.specialist and o.status='active') into busy_now;
  earned:=game_economy.settle_personal_manager_income_v1(new.player,new.specialist,not busy_now,clock_timestamp());
  return new;
end $$;
revoke all on function game_economy.settle_personal_manager_level_change_v1() from public,anon,authenticated,service_role;
create trigger settle_personal_manager_level_change_v1 after update of level on tycoon.private_build_specialists
for each row execute function game_economy.settle_personal_manager_level_change_v1();

create function game_economy.settle_personal_manager_assignment_v1()
returns trigger language plpgsql security definer set search_path='' as $$
declare player_id uuid; specialist_id integer; was_free boolean; settled_at timestamptz:=clock_timestamp();
begin
  if old.status<>'active' and new.status='active' then
    player_id:=new.worker;specialist_id:=new.specialist;was_free:=true;
  elsif old.status='active' and new.status<>'active' then
    player_id:=old.worker;specialist_id:=old.specialist;was_free:=false;
  else return new;
  end if;
  if player_id is null or specialist_id is null then return new; end if;
  perform pg_advisory_xact_lock(hashtextextended(player_id::text,741));
  perform pg_advisory_xact_lock(hashtextextended(player_id::text,239857));
  perform game_economy.settle_personal_manager_income_v1(player_id,specialist_id,was_free,settled_at);
  return new;
end $$;
revoke all on function game_economy.settle_personal_manager_assignment_v1() from public,anon,authenticated,service_role;
create trigger settle_personal_manager_assignment_v1 before update of status,worker,specialist on tycoon.private_build_orders
for each row execute function game_economy.settle_personal_manager_assignment_v1();

-- Managers already present when this layer is installed start accruing at this
-- migration boundary, never retroactively from their purchase time.
insert into game_economy.personal_manager_income_state(player,specialist,settled_at,rate_level)
select s.player,s.specialist,clock_timestamp(),s.level from tycoon.private_build_specialists s
on conflict(player,specialist) do nothing;

create or replace function public.private_build_choose_first_v1(p_specialist integer)
returns void language plpgsql volatile security definer set search_path='' as $$
declare a uuid:=tycoon.private_build_actor();
begin
  perform public.game_assert_gameplay_allowed();
  perform pg_advisory_xact_lock(hashtextextended(a::text,741));
  perform pg_advisory_xact_lock(hashtextextended(a::text,239857));
  perform pg_advisory_xact_lock(hashtextextended(a::text,61710));
  if tycoon.private_build_city(a) is null or p_specialist is null or p_specialist not between 0 and 39 then
    raise exception 'Choose a specialist in your city';
  end if;
  if exists(select 1 from tycoon.private_build_specialists where player=a and specialist=p_specialist) then return; end if;
  if exists(select 1 from tycoon.private_build_specialists where player=a) then raise exception 'First specialist already chosen'; end if;
  insert into tycoon.private_build_specialists(player,specialist,level) values(a,p_specialist,1);
end $$;

create or replace function public.private_build_accept_v1(p_order bigint,p_specialist integer)
returns void language plpgsql volatile security definer set search_path='' as $$
declare a uuid:=tycoon.private_build_actor();h tycoon.private_build_homes;o tycoon.private_build_orders;t timestamptz:=clock_timestamp();
begin
  perform public.game_assert_gameplay_allowed();
  -- Take manager/cutover locks before any order or specialist row locks.
  perform pg_advisory_xact_lock(hashtextextended(a::text,741));
  perform pg_advisory_xact_lock(hashtextextended(a::text,239857));
  t:=clock_timestamp();
  select * into h from tycoon.private_build_homes where id=(select home_id from tycoon.private_build_orders where id=p_order) for update;
  select * into o from tycoon.private_build_orders where id=p_order for update;
  if not found or tycoon.private_build_city(a) is distinct from h.city_id
    or tycoon.private_build_city(h.owner_id) is distinct from h.city_id or (o.rate=0)<>(a=h.owner_id) then
    raise exception 'Order unavailable' using errcode='42501';
  end if;
  if o.status='active' and o.worker=a and o.specialist=p_specialist then return; end if;
  if o.status<>'open' or o.phase<>h.phase or o.step_idx<>h.step_idx then raise exception 'Order already taken'; end if;
  perform 1 from tycoon.private_build_specialists s where s.player=a and s.specialist=p_specialist for update;
  if not found then raise exception 'Specialist not owned'; end if;
  update tycoon.private_build_orders set status='active',worker=a,specialist=p_specialist,started_at=t,last_beat=t where id=o.id;
end $$;

-- Keep the established hire/upgrade formula and integer source while adding
-- the bigint lock before wallet/specialist row locks. The payout route is a
-- separate follow-up; this change only settles passive time on level changes.
create or replace function public.game_purchase_specialist_v1(p_request uuid,p_specialist integer,p_upgrade boolean)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());enabled_now boolean;balance_now bigint;current_level integer;
  purchased_count integer;next_level integer;rank_cap integer:=1;rank_index integer:=0;
  thresholds bigint[]:=array[0,5000,25000,100000,1000000,2000000,10000000,50000000,100000000,1000000000,18000000000];
  delta bigint;price bigint;base_price bigint;curve_weight numeric;existing game_economy.personal_wallet_operations%rowtype;
  purchase_source text;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not(coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers')?'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_request is null or p_specialist is null or p_specialist not between 0 and 39 then raise exception 'Invalid purchase request' using errcode='22023';end if;
  select enabled into enabled_now from game_economy.personal_wallet_rollout where singleton;
  if not coalesce(enabled_now,false) then return jsonb_build_object('enabled',false,'error','server_wallet_not_enabled');end if;
  purchase_source:='specialist:'||case when p_upgrade then 'upgrade:' else 'hire:' end||p_specialist::text;
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select * into existing from game_economy.personal_wallet_operations where player=actor and operation_key=p_request;
  if found then
    if existing.source<>purchase_source then raise exception 'Request id already used for another action' using errcode='22023';end if;
    select coins into balance_now from tycoon.wallets where player=actor;
    select level into current_level from tycoon.private_build_specialists where player=actor and specialist=p_specialist;
    return jsonb_build_object('enabled',true,'replayed',true,'balance',coalesce(balance_now,0),'level',current_level);
  end if;
  if to_regclass('tycoon.wallets') is null or to_regclass('tycoon.private_build_specialists') is null then
    return jsonb_build_object('enabled',false,'error','server_economy_schema_unavailable');end if;
  select coins into balance_now from tycoon.wallets where player=actor for update;
  if not found then balance_now:=0;end if;
  for current_level in 0..10 loop if balance_now>=thresholds[current_level+1] then rank_index:=current_level;end if;end loop;
  rank_cap:=rank_index+1;
  select level into current_level from tycoon.private_build_specialists where player=actor and specialist=p_specialist for update;
  if not found then current_level:=0;end if;
  if p_upgrade<>(current_level>0) then raise exception 'Specialist action does not match current ownership' using errcode='22023';end if;
  if exists(select 1 from tycoon.private_build_orders where worker=actor and specialist=p_specialist and status='active') then raise exception 'Specialist is busy';end if;
  select count(*) into purchased_count from tycoon.private_build_specialists where player=actor;
  next_level:=current_level+1;
  if next_level>rank_cap then raise exception 'Current wallet rank does not allow this level';end if;
  if current_level=0 then
    if purchased_count=0 then price:=0;
    else base_price:=3600*(5*1);price:=round(base_price*(1+0.12*purchased_count+0.008*purchased_count*(purchased_count-1)));end if;
  else
    delta:=(5*next_level+((next_level-1)/10)*((next_level-1)/10+1)*5/2+((next_level-1)%10)*(((next_level-1)/10)+1)-(next_level-1))
      -(5*current_level+((current_level-1)/10)*((current_level-1)/10+1)*5/2+((current_level-1)%10)*(((current_level-1)/10)+1)-(current_level-1));
    base_price:=round(3600*delta*(1+0.12*(current_level-1)+0.008*(current_level-1)*(current_level-2)));
    curve_weight:=case mod(p_specialist+p_specialist/4,4) when 0 then 0.83+current_level*0.029
      when 1 then 0.93+current_level*0.010 when 2 then 1.16-least(current_level,22)*0.014 else 1.04+current_level*0.005 end;
    price:=greatest(1,round(base_price*curve_weight));
  end if;
  if balance_now<price then raise exception 'Insufficient server wallet balance';end if;
  if price>0 then update tycoon.wallets set coins=coins-price::integer where player=actor and coins>=price;
    if not found then raise exception 'Insufficient server wallet balance';end if;end if;
  insert into tycoon.private_build_specialists(player,specialist,level) values(actor,p_specialist,next_level)
    on conflict(player,specialist) do update set level=excluded.level;
  select coins into balance_now from tycoon.wallets where player=actor;
  insert into game_economy.personal_wallet_operations(player,operation_key,operation_kind,amount,balance_after,source)
    values(actor,p_request,'debit',greatest(price,1),balance_now,purchase_source);
  return jsonb_build_object('enabled',true,'replayed',false,'balance',balance_now,'level',next_level,'price',price,'rank_cap',rank_cap);
end $$;

-- The worker is read before row locks so the worker-income locks precede the
-- order lock. If an open order becomes active in between, fail and retry rather
-- than taking locks out of order and risking a cycle with specialist purchase.
create or replace function public.private_build_work_v1(p_order bigint,p_seq bigint,p_cancel boolean default false,p_resume boolean default false)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare a uuid:=tycoon.private_build_actor();expected_worker uuid;h tycoon.private_build_homes;o tycoon.private_build_orders;
  t timestamptz;needed integer;lvl integer;speed numeric;work_done numeric;gap numeric;total numeric;amount bigint;
  next_phase integer;next_step integer;finished boolean;
begin
  select worker into expected_worker from tycoon.private_build_orders where id=p_order;
  perform pg_advisory_xact_lock(hashtextextended(coalesce(expected_worker,a)::text,741));
  perform pg_advisory_xact_lock(hashtextextended(coalesce(expected_worker,a)::text,239857));
  select * into h from tycoon.private_build_homes where id=(select home_id from tycoon.private_build_orders where id=p_order) for update;
  select * into o from tycoon.private_build_orders where id=p_order for update;
  if not found or (a<>h.owner_id and a is distinct from o.worker) then raise exception 'Order unavailable' using errcode='42501';end if;
  if o.worker is distinct from expected_worker then raise exception 'Order changed; retry' using errcode='40001';end if;
  if o.status in ('finished','cancelled') then return jsonb_build_object('status',o.status,'payout',o.payout);end if;
  needed:=tycoon.private_build_work(h.floors,h.area,o.phase,o.step_idx);
  if needed is null or needed<=0 then raise exception 'Invalid server substep';end if;
  t:=clock_timestamp();work_done:=o.worked;
  if not coalesce(p_cancel,false) then
    perform public.game_assert_gameplay_allowed();
    if o.status<>'active' or a is distinct from o.worker or p_seq is null or p_seq<=0
      or tycoon.private_build_city(a) is distinct from h.city_id
      or tycoon.private_build_city(h.owner_id) is distinct from h.city_id then raise exception 'Invalid heartbeat';end if;
    if p_seq<=o.last_beat_seq then return jsonb_build_object('status',o.status,'work',h.progress);end if;
    select s.level into strict lvl from tycoon.private_build_specialists s where s.player=o.worker and s.specialist=o.specialist;
    speed:=case when o.specialist/4=o.phase then 1+(lvl-1)*0.10 else 1::numeric/3 end;
    gap:=greatest(0,extract(epoch from t-o.last_beat));
    if o.rate=0 or (gap<=15 and not coalesce(p_resume,false)) then work_done:=least(needed-o.start_progress,work_done+gap*speed);end if;
    update tycoon.private_build_orders set last_beat=t,last_beat_seq=p_seq,worked=work_done where id=o.id;
  end if;
  total:=least(needed,o.start_progress+work_done);finished:=total>=needed;
  if not finished and not coalesce(p_cancel,false) then
    update tycoon.private_build_homes set progress=total where id=h.id;
    return jsonb_build_object('status','active','work',total,'needed',needed);
  end if;
  amount:=case when o.worker is null then 0 when finished then o.rate else floor(o.rate::numeric*work_done/(needed-o.start_progress))::bigint end;
  if o.rate>0 then
    if o.worker is not null then insert into tycoon.private_build_accounts(player) values(o.worker) on conflict do nothing;end if;
    perform 1 from tycoon.private_build_accounts w where w.player in(h.owner_id,o.worker) order by w.player for update;
    update tycoon.private_build_accounts set city_balance=city_balance+(o.rate-amount) where player=h.owner_id;
    if amount>0 then update tycoon.private_build_accounts set city_balance=city_balance+amount where player=o.worker;end if;
  end if;
  update tycoon.private_build_orders set status=case when finished then 'finished' else 'cancelled' end,worked=work_done,payout=amount where id=o.id;
  if finished then
    next_phase:=h.phase;next_step:=h.step_idx+1;
    if tycoon.private_build_work(h.floors,h.area,next_phase,next_step)=0 then next_phase:=next_phase+1;next_step:=0;end if;
    update tycoon.private_build_homes set phase=next_phase,step_idx=next_step,progress=0,
      completed_at=case when next_phase=10 then t else null end where id=h.id;
  else update tycoon.private_build_homes set progress=total where id=h.id;
  end if;
  return jsonb_build_object('status',case when finished then 'finished' else 'cancelled' end,'payout',amount);
end $$;

create or replace function public.game_personal_manager_income_status_v1()
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare actor uuid:=tycoon.private_build_actor();balance_now bigint;imported_at timestamptz;
  available bigint;hourly bigint;
begin
  perform public.game_assert_gameplay_allowed();
  select w.balance,w.imported_at into balance_now,imported_at
    from game_economy.personal_wallet_bigint w where w.player=actor;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated');end if;
  select coalesce(sum(q.claimable),0),coalesce(sum(q.hourly_rate),0) into available,hourly
  from (
    select s.specialist,
      st.pending_coins + case when not exists(select 1 from tycoon.private_build_orders o
        where o.worker=actor and o.specialist=s.specialist and o.status='active') then
        floor((greatest(0,extract(epoch from clock_timestamp()-greatest(st.settled_at,imported_at)))*
          game_economy.personal_manager_rate_v1(st.rate_level)+st.remainder)/3600)::bigint else 0 end as claimable,
      case when not exists(select 1 from tycoon.private_build_orders o
        where o.worker=actor and o.specialist=s.specialist and o.status='active')
        then game_economy.personal_manager_rate_v1(s.level) else 0 end as hourly_rate
    from tycoon.private_build_specialists s
    left join game_economy.personal_manager_income_state st on st.player=s.player and st.specialist=s.specialist
    where s.player=actor
  ) q;
  return jsonb_build_object('enabled',true,'balance',balance_now,'claimable',available,'hourly_rate',hourly,
    'source','server_wallet_bigint','specialists',coalesce((select jsonb_agg(jsonb_build_object(
      'specialist',s.specialist,'level',s.level,'busy',exists(select 1 from tycoon.private_build_orders o
        where o.worker=actor and o.specialist=s.specialist and o.status='active'),
      'hourly_rate',case when exists(select 1 from tycoon.private_build_orders o
        where o.worker=actor and o.specialist=s.specialist and o.status='active') then 0
        else game_economy.personal_manager_rate_v1(s.level) end,
      'claimable',coalesce(st.pending_coins,0)+case when st.player is not null and not exists(select 1 from tycoon.private_build_orders o
        where o.worker=actor and o.specialist=s.specialist and o.status='active') then
        floor((greatest(0,extract(epoch from clock_timestamp()-greatest(st.settled_at,imported_at)))*
          game_economy.personal_manager_rate_v1(st.rate_level)+st.remainder)/3600)::bigint else 0 end)
      order by s.specialist) from tycoon.private_build_specialists s
      left join game_economy.personal_manager_income_state st on st.player=s.player and st.specialist=s.specialist
      where s.player=actor),'[]'::jsonb));
end $$;
revoke all on function public.game_personal_manager_income_status_v1() from public,anon;
grant execute on function public.game_personal_manager_income_status_v1() to authenticated;

create function public.game_personal_manager_income_v1(p_request uuid)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=tycoon.private_build_actor();request_row game_economy.personal_manager_income_requests%rowtype;
  item record;earned bigint;total bigint:=0;wallet_result jsonb;balance_now bigint;settled_now timestamptz:=clock_timestamp();
begin
  perform public.game_assert_gameplay_allowed();
  if p_request is null or substring(p_request::text from 15 for 1)<>'4'
    or substring(p_request::text from 20 for 1) not in('8','9','a','b') then raise exception 'A random UUIDv4 request is required' using errcode='22023';end if;
  -- Consistent with tap/purchase: 741 then 239857. No client time/rate/amount is accepted.
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  settled_now:=clock_timestamp();
  select * into request_row from game_economy.personal_manager_income_requests where player=actor and request_id=p_request;
  if found then return jsonb_build_object('enabled',true,'replayed',true,'amount',request_row.amount,'balance',request_row.balance_after);end if;
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor for update;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated');end if;
  for item in select s.specialist from tycoon.private_build_specialists s where s.player=actor order by s.specialist loop
    earned:=game_economy.settle_personal_manager_income_v1(actor,item.specialist,
      not exists(select 1 from tycoon.private_build_orders o where o.worker=actor and o.specialist=item.specialist and o.status='active'),settled_now);
  end loop;
  select coalesce(sum(st.pending_coins),0) into total from game_economy.personal_manager_income_state st where st.player=actor;
  if total>0 then
    wallet_result:=game_economy.apply_personal_wallet_bigint_v1(actor,p_request,'credit',total,'manager');
    balance_now:=(wallet_result->>'balance')::bigint;
    update game_economy.personal_manager_income_state set pending_coins=0 where player=actor;
  end if;
  insert into game_economy.personal_manager_income_requests(player,request_id,amount,balance_after)
    values(actor,p_request,total,balance_now);
  return jsonb_build_object('enabled',true,'replayed',false,'amount',total,'balance',balance_now);
end $$;
revoke all on function public.game_personal_manager_income_v1(uuid) from public,anon;
grant execute on function public.game_personal_manager_income_v1(uuid) to authenticated;

commit;
