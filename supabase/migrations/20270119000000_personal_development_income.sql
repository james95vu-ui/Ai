-- Personal development shares one settlement clock and wallet receipt with passive income.
-- Existing fractional_numerator is in microcoins. Carry sub-microcoin division residue separately.
alter table game_economy.personal_income_upgrade_state_v1
  add column development_levels smallint[] not null default '{0,0,0,0}'
    check (array_dims(development_levels) is not distinct from '[1:4]'
      and array_position(development_levels,null) is null
      and 0 <= all(development_levels) and 10 >= all(development_levels)),
  add column division_remainder smallint not null default 0 check (division_remainder between 0 and 3599);

-- Preserve purchase and settle receipts. Bind new purchases to type, quoted level and account.
alter table game_economy.personal_income_upgrade_requests_v1
  drop constraint personal_income_upgrade_requests_v1_action_check,
  add constraint personal_income_upgrade_requests_v1_action_check
    check (action in ('purchase','settle') or action ~ '^dev:[0-3]:[0-9]:[0-9a-f-]{36}$');

create function game_economy.development_catalog_v1(levels smallint[])
returns jsonb language sql immutable set search_path='' as $$
  with items as (
    select i, coalesce(levels[i],0)::integer n,
      (array[320000,500000,420000,250000])[i] cost,
      (array[8000,12000,10000,6000])[i] rate
    from generate_series(1,4) i
  )
  select jsonb_build_object(
    'levels',array_agg(n order by i),
    'prices',array_agg(case when n=10 then 0 else cost*(1000+120*n+8*n*(n-1))/1000 end order by i),
    'rates',array_agg(rate*(50*n+n*(n-1))/50 order by i),
    'hourly',sum(rate*(50*n+n*(n-1))/50))
  from items
$$;
revoke all on function game_economy.development_catalog_v1(smallint[]) from public,anon,authenticated,service_role;

create or replace function public.game_personal_income_upgrade_status_v1()
returns jsonb language plpgsql stable security definer set search_path='' as $$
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
    'enabled',true,'balance',balance_now,'level',level_now,'max_level',20,
    'income_per_hour',game_economy.personal_income_upgrade_rate_v1(level_now),
    'next_price',case when level_now<20 then game_economy.personal_income_upgrade_price_v1(level_now) else 0 end,
    'claimable',claimable_now,'development',catalog,'source','server_personal_income_upgrade_v1'
  );
end $$;
revoke all on function public.game_personal_income_upgrade_status_v1() from public,anon;
grant execute on function public.game_personal_income_upgrade_status_v1() to authenticated;

create or replace function public.game_personal_income_upgrade_action_v1(p_action text,p_request uuid)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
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
    return jsonb_build_object('enabled',true,'action',p_action,'request',p_request,'replayed',true,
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
  return jsonb_build_object('enabled',true,'action',p_action,'request',p_request,'replayed',false,
    'balance',balance_now,'level',next_level,'max_level',20,
    'income_per_hour',game_economy.personal_income_upgrade_rate_v1(next_level),
    'next_price',case when next_level<20 then game_economy.personal_income_upgrade_price_v1(next_level) else 0 end,
    'claimable',claimable_now,'charged',price_now,'credited',credited_now,
    'development',catalog,'source','server_personal_income_upgrade_v1');
end $$;
revoke all on function public.game_personal_income_upgrade_action_v1(text,uuid) from public,anon;
grant execute on function public.game_personal_income_upgrade_action_v1(text,uuid) to authenticated;
