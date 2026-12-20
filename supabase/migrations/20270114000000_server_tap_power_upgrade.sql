begin;

-- Add the tap-power kind to the existing protected account-upgrade purchase flow.
alter table game_economy.personal_energy_upgrades
  drop constraint personal_energy_upgrades_level_check,
  drop constraint personal_energy_upgrades_upgrade_kind_check,
  add constraint personal_energy_upgrades_upgrade_kind_check check (upgrade_kind in ('energy','regen','power')),
  add constraint personal_energy_upgrades_level_check
    check (level between 1 and (case when upgrade_kind='power' then 50 else 30 end));
alter table game_economy.personal_energy_upgrade_requests
  drop constraint personal_energy_upgrade_requests_level_after_check,
  drop constraint personal_energy_upgrade_requests_upgrade_kind_check,
  add constraint personal_energy_upgrade_requests_upgrade_kind_check check (upgrade_kind in ('energy','regen','power')),
  add constraint personal_energy_upgrade_requests_level_after_check
    check (level_after between 2 and (case when upgrade_kind='power' then 50 else 30 end));

create function game_economy.personal_tap_power_reward_v1(p_player uuid)
returns integer language sql stable security definer set search_path='' as $$
  select 20 + 10 * (n / 10) * ((n / 10) + 1) / 2 + (n % 10) * ((n / 10) + 1)
  from (select coalesce((select u.level from game_economy.personal_energy_upgrades u
    where u.player=p_player and u.upgrade_kind='power'),1)-1 as n) levels
$$;
revoke all on function game_economy.personal_tap_power_reward_v1(uuid) from public,anon,authenticated,service_role;

CREATE OR REPLACE FUNCTION game_economy.personal_energy_upgrade_levels_v1(p_player uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select jsonb_build_object(
    'energy', coalesce((select level from game_economy.personal_energy_upgrades where player=p_player and upgrade_kind='energy'),1),
    'power', coalesce((select level from game_economy.personal_energy_upgrades where player=p_player and upgrade_kind='power'),1),
    'regen', coalesce((select level from game_economy.personal_energy_upgrades where player=p_player and upgrade_kind='regen'),1)
  )
$function$;

CREATE OR REPLACE FUNCTION public.game_purchase_personal_energy_upgrade_v1(p_request uuid, p_upgrade text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid := (select auth.uid()); prior game_economy.personal_energy_upgrade_requests%rowtype;
  current_level integer; next_level integer; base_price bigint; price bigint; balance_now bigint;
  wallet_result jsonb; levels jsonb;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_request is null or substring(p_request::text from 15 for 1)<>'4'
    or substring(p_request::text from 20 for 1) not in ('8','9','a','b')
    or p_upgrade is null or p_upgrade not in ('energy','regen','power') then
    raise exception 'Invalid personal upgrade request' using errcode='22023';
  end if;
  -- Match confirmed taps, manager income and specialist purchase: 741, then 239857.
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  if exists(select 1 from game_economy.personal_energy_refill_requests where player=actor and request_id=p_request) then
    raise exception 'Request id already used for another action' using errcode='22023';
  end if;
  select * into prior from game_economy.personal_energy_upgrade_requests where player=actor and request_id=p_request;
  if found then
    if prior.upgrade_kind<>p_upgrade then raise exception 'Request id already used for another action' using errcode='22023'; end if;
    select balance into balance_now from game_economy.personal_wallet_bigint where player=actor;
    levels:=game_economy.personal_energy_upgrade_levels_v1(actor);
    return jsonb_build_object('enabled',true,'replayed',true,'balance',balance_now,
      'upgrade',p_upgrade,'level',(levels->>p_upgrade)::integer,'price',prior.price,'levels',levels);
  end if;
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor for update;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated'); end if;
  current_level:=coalesce((select level from game_economy.personal_energy_upgrades where player=actor and upgrade_kind=p_upgrade),1);
  next_level:=current_level+1;
  if next_level>(case when p_upgrade='power' then 50 else 30 end) then raise exception 'Personal upgrade is already at its maximum level' using errcode='22023'; end if;
  base_price:=case p_upgrade when 'energy' then 1200 when 'power' then 600 else 900 end;
  price:=round(base_price::numeric*(1+0.12*(current_level-1)+0.008*(current_level-1)*(current_level-2)))::bigint;
  if balance_now<price then raise exception 'Insufficient server wallet balance' using errcode='23514'; end if;
  wallet_result:=game_economy.apply_personal_wallet_bigint_v1(actor,p_request,'debit',price,'gameplay');
  balance_now:=(wallet_result->>'balance')::bigint;
  insert into game_economy.personal_energy_upgrades(player,upgrade_kind,level,updated_at)
    values(actor,p_upgrade,next_level,clock_timestamp())
    on conflict(player,upgrade_kind) do update set level=excluded.level,updated_at=excluded.updated_at;
  insert into game_economy.personal_energy_upgrade_requests(player,request_id,upgrade_kind,price,level_after,balance_after)
    values(actor,p_request,p_upgrade,price,next_level,balance_now);
  levels:=game_economy.personal_energy_upgrade_levels_v1(actor);
  return jsonb_build_object('enabled',true,'replayed',false,'balance',balance_now,
    'upgrade',p_upgrade,'level',next_level,'price',price,'levels',levels,'source','server_wallet_bigint');
end $function$;

CREATE OR REPLACE FUNCTION public.city_record_confirmed_tap_v2(p_city_id text, p_request uuid)
 RETURNS TABLE(taps bigint, earned bigint, replayed boolean, wallet_path text, wallet_balance bigint)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid:=tycoon.actor();receipt game_economy.personal_tap_request_receipts%rowtype;
 new_taps bigint;new_earned bigint;balance_now bigint;path_now text;wallet_result jsonb;
begin
 perform public.game_assert_gameplay_allowed();
 if coalesce(auth.jwt()->>'is_anonymous','false')='true' then
  raise exception 'Confirmed sign-in required for city taps' using errcode='28000';
 end if;
 if p_request is null or substring(p_request::text from 15 for 1)<>'4'
 or substring(p_request::text from 20 for 1) not in ('8','9','a','b') then
  raise exception 'A random UUIDv4 tap request id is required' using errcode='22023';
 end if;
 perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
 perform 1 from public.city_members m join public.cities c on c.display_name=m.city
 where m.user_id=actor and c.id=p_city_id for update of m;
 if not found then raise exception 'City membership changed' using errcode='42501';end if;
 perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
 select * into receipt from game_economy.personal_tap_request_receipts
 where player=actor and request_id=p_request;
 if found then
  taps:=receipt.taps;earned:=receipt.earned;replayed:=true;
  wallet_path:=receipt.wallet_path;wallet_balance:=receipt.wallet_balance;return next;return;
 end if;

 select score.taps,score.earned into new_taps,new_earned
 from game_economy.increment_authoritative_tap_score_v1(actor) as score;
 select wallet.balance into balance_now from game_economy.personal_wallet_bigint as wallet where wallet.player=actor;
 if found then
  path_now:='bigint';
  wallet_result:=game_economy.apply_personal_wallet_bigint_v1(actor,p_request,'credit',game_economy.personal_tap_power_reward_v1(actor),'confirmed_tap');
  balance_now:=(wallet_result->>'balance')::bigint;
 else
  path_now:='legacy_integer';
  insert into tycoon.wallets(player,coins,materials) values(actor,20,0)
  on conflict(player) do update set coins=tycoon.wallets.coins+20
  where tycoon.wallets.coins<=2147483627;
  if not found then raise exception 'Server wallet is at its integer ceiling';end if;
  select wallet.coins::bigint into balance_now from tycoon.wallets as wallet where wallet.player=actor;
 end if;
 insert into game_economy.personal_tap_request_receipts(player,request_id,taps,earned,wallet_path,wallet_balance)
 values(actor,p_request,new_taps,new_earned,path_now,balance_now);
 taps:=new_taps;earned:=new_earned;replayed:=false;wallet_path:=path_now;wallet_balance:=balance_now;return next;
end $function$;

CREATE OR REPLACE FUNCTION public.city_record_confirmed_tap_v3(p_city_id text, p_request uuid)
 RETURNS TABLE(taps bigint, earned bigint, replayed boolean, wallet_path text, wallet_balance bigint, energy numeric, capacity integer, energy_rate numeric, server_time timestamp with time zone, refill_count integer, refill_price bigint)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
      wallet_result:=game_economy.apply_personal_wallet_bigint_v1(actor,bonus_request,'credit',game_economy.personal_tap_power_reward_v1(actor),'confirmed_tap');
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
end $function$;

CREATE OR REPLACE FUNCTION public.city_record_confirmed_taps_v4(p_city_id text, p_requests uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  actor uuid := tycoon.actor();
  at_time timestamptz; utc_day date; req uuid; boost_end timestamptz; bonus_hash text; bonus uuid;
  tap_prize integer; requested integer := cardinality(p_requests); daily_left integer; cap integer; regen numeric;
  available numeric; quota integer; accepted integer := 0; points bigint; total_taps bigint;
  current_balance bigint; before_balance bigint; bank game_economy.personal_tap_batch_budget_v1%rowtype;
  energy_state game_economy.personal_energy_state%rowtype; score tycoon.tap_scores%rowtype; receipt game_economy.personal_tap_request_receipts%rowtype;
  rr jsonb; confirmed uuid[] := '{}'; reason text := '';
begin
  perform public.game_assert_gameplay_allowed();
  if actor is null or coalesce(auth.jwt()->>'is_anonymous','false')='true' then
    raise exception 'Confirmed sign-in required for taps' using errcode='28000';
  end if;
  if requested is null or requested not between 1 and 50 or array_ndims(p_requests) <> 1
     or requested <> (select count(distinct t.id) from unnest(p_requests) t(id))
     or exists(select 1 from unnest(p_requests) t(id) where substring(t.id::text,15,1)<>'4'
       or substring(t.id::text,20,1) not in ('8','9','a','b')) then
    raise exception 'Expected 1 to 50 distinct UUIDv4 tap requests' using errcode='22023';
  end if;
  -- Same player locking order as the existing v3 tap/refill/boost path.
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  perform 1 from public.city_members m join public.cities c on c.display_name=m.city
   where m.user_id=actor and c.id=p_city_id for update of m;
  if not found then raise exception 'City membership changed' using errcode='42501';end if;
  select w.balance into current_balance from game_economy.personal_wallet_bigint w where w.player=actor;
  if not found then raise exception 'Batch taps require the server wallet' using errcode='55000';end if;
  before_balance := current_balance;
  at_time := clock_timestamp();
  utc_day := (at_time at time zone 'UTC')::date;
  cap := game_economy.personal_energy_capacity_v1(actor);
  regen := game_economy.personal_energy_rate_v1(actor);
  insert into game_economy.personal_energy_state(player,energy,refill_count,updated_at)
    values(actor,400,0,at_time) on conflict(player) do nothing;
  select * into energy_state from game_economy.personal_energy_state where player=actor for update;
  energy_state.energy := least(cap,energy_state.energy + greatest(0,least(28800,extract(epoch from (at_time-energy_state.updated_at))) * regen));
  insert into tycoon.tap_scores(player) values(actor) on conflict do nothing;
  select * into score from tycoon.tap_scores t where t.player=actor for update;
  select * into bank from game_economy.personal_tap_batch_budget_v1 t where t.player=actor for update;
  available := least(50, greatest(0,extract(epoch from (at_time-coalesce(score.last_tap, at_time-interval '1 second')))*50)
    + case when bank.seen_tap=score.last_tap then bank.tokens else 0 end);
  daily_left := 10000 - case when score.day=utc_day then score.day_taps else 0 end;
  quota := greatest(0,least(floor(available)::integer,floor(energy_state.energy)::integer,daily_left));
  select s.boost_until into boost_end from game_economy.personal_tap_boost_state s where s.player=actor;
  total_taps := score.taps;
  points := score.earned;
  tap_prize := game_economy.personal_tap_power_reward_v1(actor);
  foreach req in array p_requests loop
    select * into receipt from game_economy.personal_tap_request_receipts r where r.player=actor and r.request_id=req;
    if found then
      if receipt.wallet_path='bigint' then confirmed := array_append(confirmed,req); end if;
      continue;
    end if;
    if accepted>=quota then continue; end if;
    rr := game_economy.apply_personal_wallet_bigint_v1(actor,req,'credit',tap_prize,'confirmed_tap');
    if coalesce(boost_end,'epoch'::timestamptz)>at_time then
      bonus_hash := md5(actor::text||':'||req::text||':personal_boost');
      bonus := (substr(bonus_hash,1,8)||'-'||substr(bonus_hash,9,4)||'-'||substr(bonus_hash,13,4)||'-'||substr(bonus_hash,17,4)||'-'||substr(bonus_hash,21,12))::uuid;
      rr := game_economy.apply_personal_wallet_bigint_v1(actor,bonus,'credit',tap_prize,'confirmed_tap');
    end if;
    current_balance := (rr->>'balance')::bigint;
    accepted := accepted + 1;
    total_taps := total_taps+1;
    points := points+1;
    -- One receipt per tap retains the existing task, supercoin and idempotency contracts.
    -- Mark only receipts already validated against the locked server energy and tap quota.
    perform set_config('game.personal_energy_v3','on',true);
    insert into game_economy.personal_tap_request_receipts(player,request_id,taps,earned,wallet_path,wallet_balance,created_at)
      values(actor,req,total_taps,points,'bigint',current_balance,at_time);
    perform set_config('game.personal_energy_v3','off',true);
    confirmed := array_append(confirmed,req);
  end loop;
  if accepted>0 then
    update tycoon.tap_scores
      set taps=total_taps,earned=points,last_tap=at_time,day=utc_day,day_taps=10000-daily_left+accepted
      where player=actor;
    insert into game_economy.personal_tap_batch_budget_v1(player,tokens,seen_tap)
      values(actor,available-accepted,at_time)
      on conflict (player) do update set tokens=excluded.tokens,seen_tap=excluded.seen_tap;
    energy_state.energy := energy_state.energy-accepted;
    update game_economy.personal_energy_state set energy=energy_state.energy,updated_at=at_time where player=actor;
  end if;
  if cardinality(confirmed)<requested then
    reason := case when daily_left<=accepted then 'daily_limit' when energy_state.energy<1 then 'energy' when available-accepted<1 then 'rate' else 'rejected' end;
  end if;
  return jsonb_build_object('confirmed',to_jsonb(confirmed),'accepted',accepted,'reason',reason,'taps',total_taps,
    'wallet_path','bigint','wallet_balance',current_balance::text,'credited',(current_balance-before_balance)::text,
    'super_balance',coalesce((select s.balance from game_economy.server_super_coin_wallet_v1 s where s.player=actor),0)::text,
    'energy',energy_state.energy,'capacity',cap,'energy_rate',regen,'refill_count',energy_state.refill_count,
    'refill_price',ceil(greatest(0,ceil(cap-energy_state.energy))*0.4*(1+least(energy_state.refill_count,25)*0.01)));
end $function$;

commit;
