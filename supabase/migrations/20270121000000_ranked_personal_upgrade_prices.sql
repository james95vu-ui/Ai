begin;
create function game_economy.personal_upgrade_price_multiplier_v1(actor uuid)
returns bigint language sql stable set search_path='' as $$
  select coalesce((select attained_rank_index+1 from game_economy.personal_wallet_reward_rank where player=actor),1)::bigint
$$;
revoke all on function game_economy.personal_upgrade_price_multiplier_v1(uuid) from public,anon,authenticated,service_role;

CREATE OR REPLACE FUNCTION public.game_personal_energy_upgrade_status_v1()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid := (select auth.uid()); balance_now bigint;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated'); end if;
  return jsonb_build_object('enabled',true,'price_multiplier',game_economy.personal_upgrade_price_multiplier_v1(actor),'balance',balance_now,
    'levels',game_economy.personal_energy_upgrade_levels_v1(actor),'source','server_wallet_bigint');
end $function$;

CREATE OR REPLACE FUNCTION public.game_personal_income_upgrade_action_v2(p_action text, p_request uuid, p_quoted_price bigint)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  actor uuid := (select auth.uid()); enabled_now boolean; balance_now bigint; now_at timestamptz;
  catalog jsonb;
  state_row game_economy.personal_income_upgrade_state_v1%rowtype;
  slot integer;
  prior game_economy.personal_income_upgrade_requests_v1%rowtype;
  level_now integer; next_level integer; price_now bigint:=0; credited_now bigint:=0;
  elapsed_microseconds bigint:=0; numerator bigint:=0; earned_coins bigint:=0; next_remainder bigint:=0;
  claimable_now bigint:=0; wallet_result jsonb; settled_at timestamptz;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers')?'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_action is null or (p_action not in ('purchase','settle') and
      (p_action !~ '^dev:[0-3]:[0-9]:[0-9a-f-]{36}$' or split_part(p_action,':',4) <> actor::text)) or p_request is null
    or substring(p_request::text from 15 for 1)<>'4'
    or substring(p_request::text from 20 for 1) not in ('8','9','a','b') then
    raise exception 'UUIDv4 request and supported action are required' using errcode='22023';
  end if;

  -- Shared order with confirmed taps, energy, specialists, ordinary managers and wallet cutover.
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select enabled into enabled_now from game_economy.personal_wallet_bigint_rollout where singleton for share;
  if not coalesce(enabled_now,false)
    or not exists(select 1 from game_economy.personal_wallet_bigint_ready_players where player=actor) then
    return jsonb_build_object('enabled',false,'error','server_wallet_not_enabled');
  end if;
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor for update;
  if balance_now is null then return jsonb_build_object('enabled',false,'error','server_wallet_not_enabled'); end if;
  now_at:=clock_timestamp();
  select * into prior from game_economy.personal_income_upgrade_requests_v1 where player=actor and request_id=p_request;
  if found then
    if prior.action<>p_action then raise exception 'Request id already belongs to another income-upgrade action' using errcode='22023'; end if;
    select * into state_row from game_economy.personal_income_upgrade_state_v1 where player=actor;
    catalog:=game_economy.development_catalog_v1(state_row.development_levels);
    return jsonb_build_object('enabled',true,'price_multiplier',game_economy.personal_upgrade_price_multiplier_v1(actor),'action',p_action,'request',p_request,'replayed',true,
      'balance',balance_now,'level',state_row.level,'max_level',20,
      'income_per_hour',game_economy.personal_income_upgrade_rate_v1(state_row.level),
      'next_price',case when state_row.level<20 then game_economy.personal_income_upgrade_price_v1(state_row.level) else 0 end,
      'claimable',state_row.pending_coins,'charged',prior.charged,'credited',prior.credited,
      'development',catalog,'source','server_personal_income_upgrade_v1');
  end if;
  if exists(select 1 from game_economy.personal_wallet_bigint_operations where player=actor and operation_key=p_request) then
    raise exception 'Request id already belongs to another personal-wallet operation' using errcode='22023';
  end if;
  insert into game_economy.personal_income_upgrade_state_v1(player,last_settled_at)
    values(actor,now_at) on conflict(player) do nothing;
  select * into state_row from game_economy.personal_income_upgrade_state_v1 where player=actor for update;
  level_now:=state_row.level; settled_at:=state_row.last_settled_at;
  catalog:=game_economy.development_catalog_v1(state_row.development_levels);
  elapsed_microseconds:=greatest(0,floor(extract(epoch from (least(now_at,settled_at+interval '2 hours')-settled_at))*1000000))::bigint;
  numerator:=elapsed_microseconds*(game_economy.personal_income_upgrade_rate_v1(level_now)
    +(catalog->>'hourly')::bigint)+state_row.division_remainder;
  state_row.division_remainder:=numerator%3600;
  numerator:=numerator/3600 + state_row.fractional_numerator;
  earned_coins:=numerator/1000000;
  next_remainder:=numerator%1000000;
  claimable_now:=state_row.pending_coins+earned_coins;
  next_level:=level_now;

  if left(p_action,4)='dev:' then
    slot:=split_part(p_action,':',2)::integer+1;
    if state_row.development_levels[slot]>=10 or state_row.development_levels[slot]<>split_part(p_action,':',3)::integer then
      raise exception 'Development level changed or capped' using errcode='22023';
    end if;
    price_now:=(catalog->'prices'->>(slot-1))::bigint;
    state_row.development_levels[slot]:=state_row.development_levels[slot]+1;
    catalog:=game_economy.development_catalog_v1(state_row.development_levels);
  elsif p_action='purchase' then
    if level_now>=20 then raise exception 'Personal income upgrade is at maximum level' using errcode='22023'; end if;
    next_level:=level_now+1;
    price_now:=game_economy.personal_income_upgrade_price_v1(level_now);
  end if;
  if p_action<>'settle' then
    price_now:=price_now*game_economy.personal_upgrade_price_multiplier_v1(actor);
    if p_quoted_price is distinct from price_now and not (p_quoted_price is null and game_economy.personal_upgrade_price_multiplier_v1(actor)=1) then
      raise exception 'Upgrade price changed or client update required' using errcode='22023';
    end if;
    if balance_now<price_now then raise exception 'Insufficient server wallet balance' using errcode='23514'; end if;
    wallet_result:=game_economy.apply_personal_wallet_bigint_v1(actor,p_request,'debit',price_now,'gameplay');
    balance_now:=(wallet_result->>'balance')::bigint;
    update game_economy.personal_income_upgrade_state_v1 set level=next_level,
      development_levels=state_row.development_levels,last_settled_at=now_at,
      pending_coins=claimable_now,division_remainder=state_row.division_remainder,fractional_numerator=next_remainder,updated_at=now_at where player=actor;
  else
    credited_now:=claimable_now;
    if credited_now>0 then
      wallet_result:=game_economy.apply_personal_wallet_bigint_v1(actor,p_request,'credit',credited_now,'gameplay');
      balance_now:=(wallet_result->>'balance')::bigint;
    end if;
    update game_economy.personal_income_upgrade_state_v1 set last_settled_at=now_at,pending_coins=0,
      division_remainder=state_row.division_remainder,fractional_numerator=next_remainder,updated_at=now_at where player=actor;
    claimable_now:=0;
  end if;
  insert into game_economy.personal_income_upgrade_requests_v1(player,request_id,action,level_after,charged,credited,balance_after)
    values(actor,p_request,p_action,next_level,price_now,credited_now,balance_now);
  return jsonb_build_object('enabled',true,'price_multiplier',game_economy.personal_upgrade_price_multiplier_v1(actor),'action',p_action,'request',p_request,'replayed',false,
    'balance',balance_now,'level',next_level,'max_level',20,
    'income_per_hour',game_economy.personal_income_upgrade_rate_v1(next_level),
    'next_price',case when next_level<20 then game_economy.personal_income_upgrade_price_v1(next_level) else 0 end,
    'claimable',claimable_now,'charged',price_now,'credited',credited_now,
    'development',catalog,'source','server_personal_income_upgrade_v1');
end $function$;
revoke all on function public.game_personal_income_upgrade_action_v2(text,uuid,bigint) from public,anon;
grant execute on function public.game_personal_income_upgrade_action_v2(text,uuid,bigint) to authenticated;
create or replace function public.game_personal_income_upgrade_action_v1(p_action text, p_request uuid) returns jsonb
language sql volatile security definer set search_path='' as $$
  select public.game_personal_income_upgrade_action_v2(p_action,p_request,null)
$$;

CREATE OR REPLACE FUNCTION public.game_personal_income_upgrade_status_v1()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  actor uuid := (select auth.uid()); enabled_now boolean; balance_now bigint;
  catalog jsonb;
  state_row game_economy.personal_income_upgrade_state_v1%rowtype;
  level_now integer := 0; pending_now bigint := 0; remainder_now bigint := 0;
  settled_at timestamptz; now_at timestamptz := statement_timestamp();
  elapsed_microseconds bigint := 0; earned_numerator bigint := 0; claimable_now bigint := 0;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers')?'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  select enabled into enabled_now from game_economy.personal_wallet_bigint_rollout where singleton;
  if not coalesce(enabled_now,false)
    or not exists(select 1 from game_economy.personal_wallet_bigint_ready_players where player=actor) then
    return jsonb_build_object('enabled',false,'error','server_wallet_not_enabled');
  end if;
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor;
  if balance_now is null then return jsonb_build_object('enabled',false,'error','server_wallet_not_enabled'); end if;
  select * into state_row from game_economy.personal_income_upgrade_state_v1 where player=actor;
  if found then
    level_now:=state_row.level; pending_now:=state_row.pending_coins;
    remainder_now:=state_row.fractional_numerator; settled_at:=state_row.last_settled_at;
  else
    settled_at:=now_at;
  end if;
  catalog:=game_economy.development_catalog_v1(state_row.development_levels);
  elapsed_microseconds:=greatest(0,floor(extract(epoch from (least(now_at,settled_at+interval '2 hours')-settled_at))*1000000))::bigint;
  earned_numerator:=(elapsed_microseconds*(game_economy.personal_income_upgrade_rate_v1(level_now)
    +(catalog->>'hourly')::bigint)+coalesce(state_row.division_remainder,0))/3600 + remainder_now;
  claimable_now:=pending_now+earned_numerator/1000000;
  return jsonb_build_object(
    'enabled',true,'price_multiplier',game_economy.personal_upgrade_price_multiplier_v1(actor),'balance',balance_now,'level',level_now,'max_level',20,
    'income_per_hour',game_economy.personal_income_upgrade_rate_v1(level_now),
    'next_price',case when level_now<20 then game_economy.personal_income_upgrade_price_v1(level_now) else 0 end,
    'claimable',claimable_now,'development',catalog,'source','server_personal_income_upgrade_v1'
  );
end $function$;

CREATE OR REPLACE FUNCTION public.game_purchase_personal_energy_upgrade_v2(p_request uuid, p_upgrade text, p_quoted_price bigint)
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
    return jsonb_build_object('enabled',true,'price_multiplier',game_economy.personal_upgrade_price_multiplier_v1(actor),'replayed',true,'balance',balance_now,
      'upgrade',p_upgrade,'level',(levels->>p_upgrade)::integer,'price',prior.price,'levels',levels);
  end if;
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor for update;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated'); end if;
  current_level:=coalesce((select level from game_economy.personal_energy_upgrades where player=actor and upgrade_kind=p_upgrade),1);
  next_level:=current_level+1;
  if next_level>(case when p_upgrade='power' then 50 else 30 end) then raise exception 'Personal upgrade is already at its maximum level' using errcode='22023'; end if;
  base_price:=case p_upgrade when 'energy' then 1200 when 'power' then 600 else 900 end;
  price:=round(base_price::numeric*(1+0.12*(current_level-1)+0.008*(current_level-1)*(current_level-2)))::bigint;
  price:=price*game_economy.personal_upgrade_price_multiplier_v1(actor);
    if p_quoted_price is distinct from price and not (p_quoted_price is null and game_economy.personal_upgrade_price_multiplier_v1(actor)=1) then
      raise exception 'Upgrade price changed or client update required' using errcode='22023';
    end if;
    if balance_now<price then raise exception 'Insufficient server wallet balance' using errcode='23514'; end if;
  wallet_result:=game_economy.apply_personal_wallet_bigint_v1(actor,p_request,'debit',price,'gameplay');
  balance_now:=(wallet_result->>'balance')::bigint;
  insert into game_economy.personal_energy_upgrades(player,upgrade_kind,level,updated_at)
    values(actor,p_upgrade,next_level,clock_timestamp())
    on conflict(player,upgrade_kind) do update set level=excluded.level,updated_at=excluded.updated_at;
  insert into game_economy.personal_energy_upgrade_requests(player,request_id,upgrade_kind,price,level_after,balance_after)
    values(actor,p_request,p_upgrade,price,next_level,balance_now);
  levels:=game_economy.personal_energy_upgrade_levels_v1(actor);
  return jsonb_build_object('enabled',true,'price_multiplier',game_economy.personal_upgrade_price_multiplier_v1(actor),'replayed',false,'balance',balance_now,
    'upgrade',p_upgrade,'level',next_level,'price',price,'levels',levels,'source','server_wallet_bigint');
end $function$;
revoke all on function public.game_purchase_personal_energy_upgrade_v2(uuid,text,bigint) from public,anon;
grant execute on function public.game_purchase_personal_energy_upgrade_v2(uuid,text,bigint) to authenticated;
create or replace function public.game_purchase_personal_energy_upgrade_v1(p_request uuid, p_upgrade text) returns jsonb
language sql volatile security definer set search_path='' as $$
  select public.game_purchase_personal_energy_upgrade_v2(p_request,p_upgrade,null)
$$;

commit;
