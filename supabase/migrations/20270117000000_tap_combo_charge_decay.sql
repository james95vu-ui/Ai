begin;

-- Keep fractional charge as it drains; rounded-down charge determines the bonus paid.
alter table game_economy.personal_tap_batch_budget_v1 alter column combo_count type numeric;

CREATE OR REPLACE FUNCTION public.city_record_confirmed_taps_v4(p_city_id text, p_requests uuid[])
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  actor uuid := tycoon.actor();
  at_time timestamptz; utc_day date; req uuid; boost_end timestamptz; bonus_hash text; bonus uuid;
  tap_prize integer; combo_now numeric:=0; combo_prize integer; requested integer := cardinality(p_requests); daily_left integer; cap integer; regen numeric;
  available numeric; quota integer; accepted integer := 0; points bigint; total_taps bigint;
  current_balance bigint; before_balance bigint; bank game_economy.personal_tap_batch_budget_v1%rowtype;
  energy_state game_economy.personal_energy_state%rowtype; score tycoon.tap_scores%rowtype; receipt game_economy.personal_tap_request_receipts%rowtype;
  rr jsonb; tap_rewards jsonb := '{}'::jsonb; tap_combo jsonb := '{}'::jsonb; confirmed uuid[] := '{}'; reason text := '';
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
  if bank.seen_tap=score.last_tap then
    combo_now:=greatest(0,bank.combo_count-24*greatest(0,extract(epoch from (at_time-score.last_tap))-0.15));
  end if;
  foreach req in array p_requests loop
    select * into receipt from game_economy.personal_tap_request_receipts r where r.player=actor and r.request_id=req;
    if found then
      if receipt.wallet_path='bigint' then confirmed := array_append(confirmed,req); end if;
      continue;
    end if;
    if accepted>=quota then continue; end if;
    combo_now:=least(50,combo_now+1);
    combo_prize:=tap_prize+floor(tap_prize*floor(combo_now)/100)::integer;
    tap_combo:=tap_combo || jsonb_build_object(req::text,floor(combo_now)::integer);
    rr := game_economy.apply_personal_wallet_bigint_v1(actor,req,'credit',combo_prize,'confirmed_tap');
    if coalesce(boost_end,'epoch'::timestamptz)>at_time then
      bonus_hash := md5(actor::text||':'||req::text||':personal_boost');
      bonus := (substr(bonus_hash,1,8)||'-'||substr(bonus_hash,9,4)||'-'||substr(bonus_hash,13,4)||'-'||substr(bonus_hash,17,4)||'-'||substr(bonus_hash,21,12))::uuid;
      rr := game_economy.apply_personal_wallet_bigint_v1(actor,bonus,'credit',combo_prize,'confirmed_tap');
    end if;
    tap_rewards := tap_rewards || jsonb_build_object(req::text,combo_prize *
      (case when coalesce(boost_end,'epoch'::timestamptz)>at_time then 2 else 1 end));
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
    insert into game_economy.personal_tap_batch_budget_v1(player,tokens,seen_tap,combo_count)
      values(actor,available-accepted,at_time,combo_now)
      on conflict (player) do update set tokens=excluded.tokens,seen_tap=excluded.seen_tap,combo_count=excluded.combo_count;
    energy_state.energy := energy_state.energy-accepted;
    update game_economy.personal_energy_state set energy=energy_state.energy,updated_at=at_time where player=actor;
  end if;
  if cardinality(confirmed)<requested then
    reason := case when daily_left<=accepted then 'daily_limit' when energy_state.energy<1 then 'energy' when available-accepted<1 then 'rate' else 'rejected' end;
  end if;
  return jsonb_build_object('confirmed',to_jsonb(confirmed),'accepted',accepted,'combo',floor(combo_now)::integer,'tap_rewards',tap_rewards,'tap_combo',tap_combo,'reason',reason,'taps',total_taps,
    'wallet_path','bigint','wallet_balance',current_balance::text,'credited',(current_balance-before_balance)::text,
    'super_balance',coalesce((select s.balance from game_economy.server_super_coin_wallet_v1 s where s.player=actor),0)::text,
    'energy',energy_state.energy,'capacity',cap,'energy_rate',regen,'refill_count',energy_state.refill_count,
    'refill_price',ceil(greatest(0,ceil(cap-energy_state.energy))*0.4*(1+least(energy_state.refill_count,25)*0.01)));
end $function$;

commit;
