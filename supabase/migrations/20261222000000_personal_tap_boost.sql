-- Server-authoritative 60-second tap boost for bigint-wallet players.
begin;

create table game_economy.personal_tap_boost_state (
  player uuid primary key references auth.users(id) on delete cascade,
  boost_until timestamptz not null default 'epoch'::timestamptz,
  updated_at timestamptz not null default clock_timestamp()
);
alter table game_economy.personal_tap_boost_state enable row level security;
revoke all on game_economy.personal_tap_boost_state from public, anon, authenticated, service_role;

create table game_economy.personal_tap_boost_requests (
  player uuid not null references auth.users(id) on delete cascade,
  request_id uuid not null,
  price bigint not null check (price > 0),
  boost_until timestamptz not null,
  balance_after bigint not null check (balance_after >= 0),
  created_at timestamptz not null default clock_timestamp(),
  primary key(player,request_id)
);
alter table game_economy.personal_tap_boost_requests enable row level security;
revoke all on game_economy.personal_tap_boost_requests from public, anon, authenticated, service_role;

-- Reject reuse of one nonce across boost, energy refill, or capacity/rate purchases.
create function game_economy.fence_personal_action_nonce_v1()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  if tg_table_name='personal_tap_boost_requests' and (
       exists(select 1 from game_economy.personal_energy_refill_requests where player=new.player and request_id=new.request_id)
    or exists(select 1 from game_economy.personal_energy_upgrade_requests where player=new.player and request_id=new.request_id)
    or exists(select 1 from game_economy.personal_tap_request_receipts where player=new.player and request_id=new.request_id)) then
    raise exception 'Request id already used for another action' using errcode='22023';
  elsif tg_table_name='personal_energy_refill_requests' and
       exists(select 1 from game_economy.personal_tap_boost_requests where player=new.player and request_id=new.request_id) then
    raise exception 'Request id already used for another action' using errcode='22023';
  elsif tg_table_name='personal_energy_upgrade_requests' and
       exists(select 1 from game_economy.personal_tap_boost_requests where player=new.player and request_id=new.request_id) then
    raise exception 'Request id already used for another action' using errcode='22023';
  end if;
  return new;
end $$;
revoke all on function game_economy.fence_personal_action_nonce_v1() from public, anon, authenticated, service_role;
create trigger personal_tap_boost_nonce_fence before insert on game_economy.personal_tap_boost_requests
  for each row execute function game_economy.fence_personal_action_nonce_v1();
create trigger personal_energy_refill_nonce_fence before insert on game_economy.personal_energy_refill_requests
  for each row execute function game_economy.fence_personal_action_nonce_v1();
create trigger personal_energy_upgrade_nonce_fence before insert on game_economy.personal_energy_upgrade_requests
  for each row execute function game_economy.fence_personal_action_nonce_v1();

create or replace function public.game_personal_energy_status_v1()
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid()); balance_now bigint; state jsonb; boost_end timestamptz; now_at timestamptz;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated'); end if;
  state:=game_economy.personal_energy_view_v1(actor);
  now_at:=clock_timestamp();
  select s.boost_until into boost_end from game_economy.personal_tap_boost_state s where s.player=actor;
  boost_end:=coalesce(boost_end,'epoch'::timestamptz);
  return state || jsonb_build_object('enabled',true,'balance',balance_now,'source','server_energy',
    'boost_until',boost_end,'boost_active',boost_end>now_at,
    'boost_seconds_remaining',greatest(0,ceil(extract(epoch from (boost_end-now_at))))::integer,
    'boost_cost',24,'boost_duration_seconds',60);
end $$;
revoke all on function public.game_personal_energy_status_v1() from public, anon;
grant execute on function public.game_personal_energy_status_v1() to authenticated;

create function public.game_personal_tap_boost_v1(p_request uuid)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid()); prior game_economy.personal_tap_boost_requests%rowtype;
  balance_now bigint; wallet_result jsonb; boost_end timestamptz; price bigint:=24; state jsonb; now_at timestamptz;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_request is null or substring(p_request::text from 15 for 1)<>'4'
    or substring(p_request::text from 20 for 1) not in ('8','9','a','b') then
    raise exception 'A random UUIDv4 request id is required' using errcode='22023';
  end if;
  -- Match the wallet/energy lock order: account locks, wallet row, boost row.
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select * into prior from game_economy.personal_tap_boost_requests where player=actor and request_id=p_request;
  if found then
    select balance into balance_now from game_economy.personal_wallet_bigint where player=actor;
    state:=public.game_personal_energy_status_v1();
    return state || jsonb_build_object('replayed',true,'price',prior.price);
  end if;
  if exists(select 1 from game_economy.personal_wallet_bigint_operations where player=actor and operation_key=p_request) then
    raise exception 'Request id already used for another action' using errcode='22023';
  end if;
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor for update;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated'); end if;
  now_at:=clock_timestamp();
  insert into game_economy.personal_tap_boost_state(player,boost_until,updated_at)
    values(actor,'epoch'::timestamptz,now_at) on conflict(player) do nothing;
  select s.boost_until into boost_end from game_economy.personal_tap_boost_state s where s.player=actor for update;
  if boost_end>now_at then raise exception 'Tap boost is already active' using errcode='23514'; end if;
  if balance_now<price then raise exception 'Insufficient server wallet balance' using errcode='23514'; end if;
  wallet_result:=game_economy.apply_personal_wallet_bigint_v1(actor,p_request,'debit',price,'gameplay');
  balance_now:=(wallet_result->>'balance')::bigint;
  boost_end:=clock_timestamp()+interval '60 seconds';
  update game_economy.personal_tap_boost_state set boost_until=boost_end,updated_at=clock_timestamp() where player=actor;
  insert into game_economy.personal_tap_boost_requests(player,request_id,price,boost_until,balance_after)
    values(actor,p_request,price,boost_end,balance_now);
  state:=public.game_personal_energy_status_v1();
  return state || jsonb_build_object('replayed',false,'price',price,'source','server_tap_boost');
end $$;
revoke all on function public.game_personal_tap_boost_v1(uuid) from public, anon;
grant execute on function public.game_personal_tap_boost_v1(uuid) to authenticated;

create or replace function public.city_record_confirmed_tap_v3(p_city_id text,p_request uuid)
returns table(taps bigint,earned bigint,replayed boolean,wallet_path text,wallet_balance bigint,
  energy numeric,capacity integer,energy_rate numeric,server_time timestamptz,refill_count integer,refill_price bigint)
language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid()); tap_row record; energy_state game_economy.personal_energy_state%rowtype;
  cap integer; rate numeric; now_at timestamptz; current_balance bigint; boost_end timestamptz;
  bonus_request uuid; bonus_hash text; wallet_result jsonb;
begin
  if actor is null then raise exception 'Sign-in required' using errcode='28000'; end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  perform set_config('game.personal_energy_v3','on',true);
  select * into tap_row from public.city_record_confirmed_tap_v2(p_city_id,p_request);
  perform set_config('game.personal_energy_v3','off',true);
  if tap_row.wallet_path<>'bigint' then raise exception 'Server energy requires bigint wallet mode' using errcode='55000'; end if;
  select balance into current_balance from game_economy.personal_wallet_bigint where player=actor;
  cap:=game_economy.personal_energy_capacity_v1(actor);
  rate:=game_economy.personal_energy_rate_v1(actor);
  now_at:=clock_timestamp();
  insert into game_economy.personal_energy_state(player,energy,refill_count,updated_at)
    values(actor,400,0,now_at) on conflict(player) do nothing;
  select * into energy_state from game_economy.personal_energy_state where player=actor for update;
  energy_state.energy:=least(cap,energy_state.energy + greatest(0,least(28800,extract(epoch from (now_at-energy_state.updated_at))) * rate));
  if not tap_row.replayed then
    if energy_state.energy<1 then raise exception 'Insufficient server energy' using errcode='23514'; end if;
    energy_state.energy:=energy_state.energy-1;
    select s.boost_until into boost_end from game_economy.personal_tap_boost_state s where s.player=actor for update;
    if coalesce(boost_end,'epoch'::timestamptz)>now_at then
      -- The existing boost doubles the personal coin part only. The city score remains +1.
      bonus_hash:=md5(actor::text||':'||p_request::text||':personal_boost');
      bonus_request:=(substr(bonus_hash,1,8)||'-'||substr(bonus_hash,9,4)||'-'||substr(bonus_hash,13,4)||'-'||substr(bonus_hash,17,4)||'-'||substr(bonus_hash,21,12))::uuid;
      wallet_result:=game_economy.apply_personal_wallet_bigint_v1(actor,bonus_request,'credit',20,'confirmed_tap');
      current_balance:=(wallet_result->>'balance')::bigint;
      update game_economy.personal_tap_request_receipts set wallet_balance=current_balance where player=actor and request_id=p_request;
    end if;
  end if;
  update game_economy.personal_energy_state set energy=energy_state.energy,updated_at=now_at where player=actor;
  taps:=tap_row.taps; earned:=tap_row.earned; replayed:=tap_row.replayed;
  wallet_path:=tap_row.wallet_path; wallet_balance:=current_balance;
  energy:=energy_state.energy; capacity:=cap; energy_rate:=rate; server_time:=now_at;
  refill_count:=energy_state.refill_count;
  refill_price:=ceil(greatest(0,ceil(cap-energy_state.energy))*0.4*(1+least(energy_state.refill_count,25)*0.01));
  return next;
end $$;
revoke all on function public.city_record_confirmed_tap_v3(text,uuid) from public, anon;
grant execute on function public.city_record_confirmed_tap_v3(text,uuid) to authenticated;

commit;
