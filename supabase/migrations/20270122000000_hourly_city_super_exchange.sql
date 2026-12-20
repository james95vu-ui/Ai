begin;

-- One shared quote per UTC hour. Read existing hours without taking a write lock.
create table game_economy.city_super_exchange_hourly_rates_v1 (
  starts_at timestamptz primary key,
  rate integer not null check (rate between 30 and 120)
);
alter table game_economy.city_super_exchange_hourly_rates_v1 enable row level security;
revoke all on game_economy.city_super_exchange_hourly_rates_v1 from public, anon, authenticated, service_role;

alter table game_economy.city_super_exchange_receipts_v1
  add column exchange_rate integer not null default 10 check (exchange_rate=10 or exchange_rate between 30 and 120),
  add column treasury_fee numeric(6,2) not null default 0 check (treasury_fee=0 or treasury_fee=city_units*0.05),
  add column city_fraction_after numeric(2,2) not null default 0 check (city_fraction_after in (0,0.50));
-- Existing construction prices and transfers remain in whole city coins.
alter table tycoon.private_build_accounts
  add column exchange_fraction numeric(2,2) not null default 0 check (exchange_fraction in (0,0.50));
alter table tycoon.private_build_treasuries alter column balance type numeric(32,2);

create function game_economy.city_super_hourly_rate_v1(p_hour timestamptz)
returns integer language plpgsql volatile security invoker set search_path='' as $$
declare
  chosen integer;
  previous integer;
begin
  select rate into chosen from game_economy.city_super_exchange_hourly_rates_v1 where starts_at=p_hour;
  if found then return chosen; end if;
  select rate into previous from game_economy.city_super_exchange_hourly_rates_v1 where starts_at=p_hour-interval '1 hour';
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
  quote_start timestamptz:=date_trunc('hour',statement_timestamp(),'UTC');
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
  select coalesce(sum(city_units),0) into used_units from game_economy.city_super_exchange_receipts_v1
    where player=actor and utc_day=(statement_timestamp() at time zone 'UTC')::date;
  return jsonb_build_object('enabled',true,'rate',game_economy.city_super_hourly_rate_v1(quote_start),
    'rate_seconds',ceil(extract(epoch from quote_start+interval '1 hour'-statement_timestamp()))::integer,'lot',10,'daily_limit',1000,'fee_percent',5,
    'remaining',greatest(0,1000-used_units),'super_balance',coalesce(wallet,0)::text,
    'city_balance',coalesce(construction,0)::text,'city_fraction',coalesce(construction_fraction,0)::text,'legacy_retired',exists(select 1 from game_economy.legacy_super_coin_retirements_v1 where player=actor));
end $$;

create function game_economy.city_super_exchange_v2(p_city_units integer,p_rate integer,p_request uuid,p_fee_percent integer)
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
  if p_request is null or p_city_units is null or p_city_units not between 10 and 1000
    or p_city_units%10<>0 or p_rate is null then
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

revoke all on function game_economy.city_super_exchange_v2(integer,integer,uuid,integer) from public, anon, authenticated, service_role;

-- Legacy clients can retrieve an old receipt, but cannot authorize a new fee.
create or replace function public.game_city_super_exchange_v1(p_city_units integer,p_rate integer,p_request uuid)
returns jsonb language sql volatile security definer set search_path='' as $$
  select game_economy.city_super_exchange_v2(p_city_units,p_rate,p_request,null);
$$;

create function public.game_city_super_exchange_v2(p_city_units integer,p_rate integer,p_request uuid,p_fee_percent integer)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
begin
  if p_fee_percent is distinct from 5 then
    return jsonb_build_object('ok',false,'error','fee_changed');
  end if;
  return game_economy.city_super_exchange_v2(p_city_units,p_rate,p_request,p_fee_percent);
end $$;
revoke all on function public.game_city_super_exchange_v2(integer,integer,uuid,integer) from public, anon, authenticated, service_role;
grant execute on function public.game_city_super_exchange_v2(integer,integer,uuid,integer) to authenticated;

CREATE OR REPLACE FUNCTION public.private_build_view_v1()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare a uuid := tycoon.private_build_actor(); c text := tycoon.private_build_city(a);
begin
  return jsonb_build_object(
    'city_balance', coalesce((select city_balance from tycoon.private_build_accounts where player=a),0),
    'city_fraction', coalesce((select exchange_fraction from tycoon.private_build_accounts where player=a),0)::text,
    'homes', coalesce((select jsonb_agg(to_jsonb(h)-'request_id'-'owner_id' order by h.id)
        from tycoon.private_build_homes h where h.owner_id=a),'[]'::jsonb),
    'specialists', coalesce((select jsonb_agg(to_jsonb(s)-'player' order by s.specialist)
        from tycoon.private_build_specialists s where s.player=a),'[]'::jsonb),
    'board', coalesce((select jsonb_agg(to_jsonb(q)) from (
      select o.id, h.id as home_id, h.name, o.phase, o.step_idx, o.rate, h.owner_id=a as own,
        tycoon.private_build_work(h.floors,h.area,h.phase,h.step_idx)-h.progress as remaining
      from tycoon.private_build_orders o join tycoon.private_build_homes h on h.id=o.home_id
      where o.status='open' and (o.rate>0 or h.owner_id=a) and h.city_id=c
        and tycoon.private_build_city(h.owner_id)=c order by o.id desc limit 100) q),'[]'::jsonb),
    'my_jobs', coalesce((select jsonb_agg(to_jsonb(q)) from (
      select o.id,h.id as home_id,o.worker=a as mine,h.name,o.phase,o.step_idx,o.status,o.payout,o.rate,o.specialist,o.last_beat_seq,h.owner_id=a as own
      from tycoon.private_build_orders o join tycoon.private_build_homes h on h.id=o.home_id
      where o.worker=a or (h.owner_id=a and o.status in ('open','active')) order by (o.status='active' and o.worker=a) desc nulls last,(o.status='active') desc,o.id desc limit 60) q),'[]'::jsonb),
    'completion_reports', coalesce((select jsonb_agg(jsonb_build_object('home_id',h.id,'helpers',r.helpers,'orders',r.orders,'spent',r.spent))
      from tycoon.private_build_homes h cross join lateral (
        select count(distinct o.worker) filter (where o.worked>0) as helpers,
          count(*) filter (where o.worker is not null) as orders,coalesce(sum(o.payout),0) as spent
        from tycoon.private_build_orders o where o.home_id=h.id and o.rate>0) r
      where h.owner_id=a and h.completed_at is not null),'[]'::jsonb)
  );
end $function$;
commit;
