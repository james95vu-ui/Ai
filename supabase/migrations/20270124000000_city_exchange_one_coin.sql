begin;
alter table game_economy.city_super_exchange_receipts_v1
  drop constraint city_super_exchange_receipts_v1_city_units_check,
  drop constraint city_super_exchange_receipts_v1_city_fraction_after_check,
  add constraint city_super_exchange_receipts_v1_city_units_check check(city_units between 1 and 1000),
  add constraint city_super_exchange_receipts_v1_city_fraction_after_check check(city_fraction_after>=0 and city_fraction_after<1);
alter table tycoon.private_build_accounts
  drop constraint private_build_accounts_exchange_fraction_check,
  add constraint private_build_accounts_exchange_fraction_check check(exchange_fraction>=0 and exchange_fraction<1);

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
    'rate_seconds',ceil(extract(epoch from quote_start+interval '20 minutes'-statement_timestamp()))::integer,'lot',1,'daily_limit',1000,'fee_percent',5,
    'limit_window_seconds',18000,
    'limit_seconds',coalesce(ceil(extract(epoch from oldest_trade+interval '5 hours'-statement_timestamp()))::integer,0),
    'remaining',greatest(0,1000-used_units),'super_balance',coalesce(wallet,0)::text,
    'city_balance',coalesce(construction,0)::text,'city_fraction',coalesce(construction_fraction,0)::text,'legacy_retired',exists(select 1 from game_economy.legacy_super_coin_retirements_v1 where player=actor));
end $$;

create or replace function game_economy.city_super_exchange_v2(p_city_units integer,p_rate integer,p_request uuid,p_fee_percent integer)
returns jsonb language plpgsql volatile security invoker set search_path='' as $$
declare
  actor uuid:=tycoon.private_build_actor();
  before_exchange jsonb;
  after_super bigint;
  after_city bigint;
  after_fraction numeric(2,2);
  credited numeric(6,2);
  cost bigint;
  fee numeric(6,2);
  city_key text;
  prior game_economy.city_super_exchange_receipts_v1%rowtype;
begin
  perform public.game_assert_gameplay_allowed();
  if p_request is null or p_city_units is null or p_city_units not between 1 and 1000
    or p_rate is null then
    return jsonb_build_object('ok',false,'error','invalid_amount');
  end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select * into prior from game_economy.city_super_exchange_receipts_v1 where player=actor and request_id=p_request;
  if found then
    if prior.city_units<>p_city_units or prior.exchange_rate<>p_rate then return jsonb_build_object('ok',false,'error','request_conflict');end if;
    if coalesce(p_fee_percent,0)<>(case when prior.treasury_fee=0 then 0 else 5 end) then
      return jsonb_build_object('ok',false,'error','request_conflict');
    end if;
    return jsonb_build_object('ok',true,'replayed',true,'city_units',prior.city_units,
      'super_spent',(prior.city_units*prior.exchange_rate)::bigint::text,
      'treasury_fee',prior.treasury_fee::text,'credited_city_units',(prior.city_units-prior.treasury_fee)::text,
      'super_balance',prior.super_after::text,'city_balance',prior.city_after::text,'city_fraction',prior.city_fraction_after::text);
  end if;
  if p_fee_percent is null then
    return jsonb_build_object('ok',false,'error','client_update_required');
  end if;
  if p_fee_percent<>5 then
    return jsonb_build_object('ok',false,'error','fee_changed');
  end if;
  perform 1 from game_economy.city_super_exchange_rules_v1 where singleton for share;
  before_exchange:=public.game_city_super_exchange_status_v1();
  if not (before_exchange->>'enabled')::boolean then
    return jsonb_build_object('ok',false,'error',before_exchange->>'error');
  end if;
  if p_rate is distinct from (before_exchange->>'rate')::integer then
    return jsonb_build_object('ok',false,'error','rate_changed');
  end if;
  if p_city_units>(before_exchange->>'remaining')::integer then
    return jsonb_build_object('ok',false,'error','daily_limit');
  end if;
  -- Resolve the current city once, before charging. Keep the existing personal city wallet.
  city_key:=tycoon.private_build_city(actor);
  if city_key is null then return jsonb_build_object('ok',false,'error','city_membership_required'); end if;
  fee:=p_city_units*0.05;
  credited:=p_city_units-fee;
  cost:=p_city_units*p_rate;
  update game_economy.server_super_coin_wallet_v1 set balance=balance-cost where player=actor and balance>=cost
    returning balance into after_super;
  if not found then return jsonb_build_object('ok',false,'error','insufficient_super_balance');end if;
  insert into tycoon.private_build_accounts as account(player,city_balance,exchange_fraction)
    values(actor,floor(credited)::bigint,credited-floor(credited))
    on conflict(player) do update set
      city_balance=account.city_balance+excluded.city_balance+floor(account.exchange_fraction+excluded.exchange_fraction)::bigint,
      exchange_fraction=mod(account.exchange_fraction+excluded.exchange_fraction,1)
    returning city_balance,exchange_fraction into after_city,after_fraction;
  insert into tycoon.private_build_treasuries(city_id,balance) values(city_key,fee)
    on conflict(city_id) do update set balance=tycoon.private_build_treasuries.balance+excluded.balance;
  insert into game_economy.city_super_exchange_receipts_v1(player,request_id,utc_day,city_units,super_after,city_after,exchange_rate,treasury_fee,city_fraction_after)
    values(actor,p_request,(statement_timestamp() at time zone 'UTC')::date,p_city_units,after_super,after_city,p_rate,fee,after_fraction);
  return jsonb_build_object('ok',true,'replayed',false,'city_units',p_city_units,'super_spent',cost::text,'treasury_fee',fee::text,'credited_city_units',credited::text,
    'super_balance',after_super::text,'city_balance',after_city::text,'city_fraction',after_fraction::text);
end $$;
commit;
