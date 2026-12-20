begin;
-- Older receipts only record a UTC date. Preserve replay but start the new
-- rolling window at rollout, using exact times for all newly posted receipts.
alter table game_economy.city_super_exchange_receipts_v1 add column exchanged_at timestamptz;
alter table game_economy.city_super_exchange_receipts_v1 alter column exchanged_at set default statement_timestamp();
create index city_super_exchange_rolling_window_v1
  on game_economy.city_super_exchange_receipts_v1(player,exchanged_at) where exchanged_at is not null;

create or replace function game_economy.city_super_hourly_rate_v1(p_hour timestamptz)
returns integer language plpgsql volatile security invoker set search_path='' as $$
declare
  chosen integer;
  previous integer;
begin
  select rate into chosen from game_economy.city_super_exchange_hourly_rates_v1 where starts_at=p_hour;
  if found then return chosen; end if;
  select rate into previous from game_economy.city_super_exchange_hourly_rates_v1 where starts_at=p_hour-interval '20 minutes';
  if previous is null then
    chosen:=30+floor(random()*91)::integer;
  else
    chosen:=30+floor(random()*90)::integer;
    if chosen>=previous then chosen:=chosen+1; end if;
  end if;
  insert into game_economy.city_super_exchange_hourly_rates_v1(starts_at,rate)
    values(p_hour,chosen) on conflict(starts_at) do nothing;
  select rate into strict chosen from game_economy.city_super_exchange_hourly_rates_v1 where starts_at=p_hour;
  return chosen;
end $$;
revoke all on function game_economy.city_super_hourly_rate_v1(timestamptz) from public, anon, authenticated, service_role;

create or replace function public.game_city_super_exchange_status_v1()
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare
  actor uuid:=tycoon.private_build_actor();
  wallet bigint;
  construction bigint;
  construction_fraction numeric(2,2);
  used_units bigint;
  oldest_trade timestamptz;
  quote_start timestamptz:=date_bin(interval '20 minutes',statement_timestamp(),'2000-01-01 00:00:00+00'::timestamptz);
begin
  perform public.game_assert_gameplay_allowed();
  if not exists(select 1 from game_economy.city_super_exchange_rules_v1 where singleton and enabled)
    or not exists(select 1 from game_economy.personal_wallet_bigint_rollout where singleton and enabled and legacy_writers_fenced) then
    return jsonb_build_object('enabled',false,'error','exchange_not_enabled');
  end if;
  if not exists(select 1 from game_economy.personal_wallet_bigint w
    join game_economy.personal_wallet_bigint_ready_players r using(player) where w.player=actor) then
    return jsonb_build_object('enabled',false,'error','personal_wallet_required');
  end if;
  if tycoon.private_build_city(actor) is null then
    return jsonb_build_object('enabled',false,'error','city_membership_required');
  end if;
  select balance into wallet from game_economy.server_super_coin_wallet_v1 where player=actor;
  select city_balance,exchange_fraction into construction,construction_fraction from tycoon.private_build_accounts where player=actor;
  select coalesce(sum(city_units),0),min(exchanged_at) into used_units,oldest_trade from game_economy.city_super_exchange_receipts_v1
    where player=actor and exchanged_at>statement_timestamp()-interval '5 hours';
  return jsonb_build_object('enabled',true,'rate',game_economy.city_super_hourly_rate_v1(quote_start),
    'rate_seconds',ceil(extract(epoch from quote_start+interval '20 minutes'-statement_timestamp()))::integer,'lot',10,'daily_limit',1000,'fee_percent',5,
    'limit_window_seconds',18000,
    'limit_seconds',coalesce(ceil(extract(epoch from oldest_trade+interval '5 hours'-statement_timestamp()))::integer,0),
    'remaining',greatest(0,1000-used_units),'super_balance',coalesce(wallet,0)::text,
    'city_balance',coalesce(construction,0)::text,'city_fraction',coalesce(construction_fraction,0)::text,'legacy_retired',exists(select 1 from game_economy.legacy_super_coin_retirements_v1 where player=actor));
end $$;

commit;
