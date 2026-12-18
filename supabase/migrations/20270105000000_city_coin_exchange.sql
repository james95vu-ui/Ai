-- One-way exchange into the player's construction balance; no legacy save import.
begin;

create table game_economy.city_coin_exchange_rules_v1 (
  singleton boolean primary key default true check(singleton),
  enabled boolean not null default false,
  personal_per_city integer not null check(personal_per_city between 20 and 1000000),
  daily_city_limit integer not null check(daily_city_limit between 1 and 10000)
);
insert into game_economy.city_coin_exchange_rules_v1 values(true,false,1000,1000);

create table game_economy.city_coin_exchange_receipts_v1 (
  player uuid not null references auth.users(id) on delete cascade,
  request_id uuid not null,
  utc_day date not null,
  city_units integer not null check(city_units between 1 and 10000),
  rate integer not null check(rate between 20 and 1000000),
  personal_spent bigint not null check(personal_spent=city_units::bigint*rate),
  personal_after bigint not null check(personal_after>=0),
  city_after bigint not null check(city_after>=0),
  primary key(player,request_id)
);
create index city_coin_exchange_player_day_v1 on game_economy.city_coin_exchange_receipts_v1(player,utc_day);
alter table game_economy.city_coin_exchange_rules_v1 enable row level security;
alter table game_economy.city_coin_exchange_receipts_v1 enable row level security;
revoke all on game_economy.city_coin_exchange_rules_v1,game_economy.city_coin_exchange_receipts_v1
  from public,anon,authenticated,service_role;

create function public.game_city_coin_exchange_status_v1()
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare
  actor uuid:=tycoon.private_build_actor();
  rules game_economy.city_coin_exchange_rules_v1%rowtype;
  balance_personal bigint;
  balance_city bigint;
  used_units bigint;
begin
  perform public.game_assert_gameplay_allowed();
  select * into rules from game_economy.city_coin_exchange_rules_v1 where singleton;
  if not coalesce(rules.enabled,false)
    or not exists(select 1 from game_economy.personal_wallet_bigint_rollout where singleton and enabled and legacy_writers_fenced) then
    return jsonb_build_object('enabled',false,'error','exchange_not_enabled');
  end if;
  select w.balance into balance_personal from game_economy.personal_wallet_bigint w
    join game_economy.personal_wallet_bigint_ready_players r using(player) where w.player=actor;
  if not found then return jsonb_build_object('enabled',false,'error','personal_wallet_required'); end if;
  if tycoon.private_build_city(actor) is null then
    return jsonb_build_object('enabled',false,'error','city_membership_required');
  end if;
  select city_balance into balance_city from tycoon.private_build_accounts where player=actor;
  select coalesce(sum(city_units),0) into used_units from game_economy.city_coin_exchange_receipts_v1
    where player=actor and utc_day=(statement_timestamp() at time zone 'UTC')::date;
  return jsonb_build_object('enabled',true,'rate',rules.personal_per_city,'daily_limit',rules.daily_city_limit,
    'remaining',greatest(0,rules.daily_city_limit-used_units),'personal_balance',balance_personal::text,
    'city_balance',coalesce(balance_city,0)::text);
end $$;

create function public.game_city_coin_exchange_v1(p_city_units integer,p_rate integer,p_request uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  actor uuid:=tycoon.private_build_actor();
  before_exchange jsonb;
  debit jsonb;
  before_personal bigint;
  after_personal bigint;
  after_city bigint;
  cost bigint;
  day_utc date;
  prior game_economy.city_coin_exchange_receipts_v1%rowtype;
begin
  perform public.game_assert_gameplay_allowed();
  if p_request is null or p_city_units is null or p_city_units not between 1 and 10000
    or p_rate is null or p_rate not between 20 and 1000000 then
    return jsonb_build_object('ok',false,'error','invalid_amount');
  end if;
  -- Same player lock as the authoritative wallet ledger and its other writes.
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select * into prior from game_economy.city_coin_exchange_receipts_v1
    where player=actor and request_id=p_request;
  if found then
    if prior.city_units<>p_city_units or prior.rate<>p_rate then
      return jsonb_build_object('ok',false,'error','request_conflict');
    end if;
    return jsonb_build_object('ok',true,'replayed',true,'city_units',prior.city_units,'rate',prior.rate,
      'personal_spent',prior.personal_spent::text,'personal_balance',prior.personal_after::text,
      'city_balance',prior.city_after::text);
  end if;
  perform 1 from game_economy.city_coin_exchange_rules_v1 where singleton for share;
  before_exchange:=public.game_city_coin_exchange_status_v1();
  if not (before_exchange->>'enabled')::boolean then
    return jsonb_build_object('ok',false,'error',before_exchange->>'error');
  end if;
  if p_rate<>(before_exchange->>'rate')::integer then
    return jsonb_build_object('ok',false,'error','rate_changed');
  end if;
  if p_city_units>(before_exchange->>'remaining')::integer then
    return jsonb_build_object('ok',false,'error','daily_limit');
  end if;
  day_utc:=(statement_timestamp() at time zone 'UTC')::date;
  cost:=p_city_units::bigint*p_rate;
  before_personal:=(before_exchange->>'personal_balance')::bigint;
  if cost>before_personal then
    return jsonb_build_object('ok',false,'error','insufficient_personal_balance');
  end if;
  debit:=game_economy.apply_personal_wallet_bigint_v1(actor,
    md5('city-coin-exchange:'||actor::text||':'||p_request::text)::uuid,'debit',cost,'gameplay');
  if not coalesce((debit->>'applied')::boolean,false) then
    raise exception 'City exchange wallet operation already exists without its exchange receipt' using errcode='55000';
  end if;
  after_personal:=(debit->>'balance')::bigint;
  insert into tycoon.private_build_accounts(player,city_balance) values(actor,p_city_units)
    on conflict(player) do update set city_balance=tycoon.private_build_accounts.city_balance+excluded.city_balance
    returning city_balance into after_city;
  insert into game_economy.city_coin_exchange_receipts_v1
    (player,request_id,utc_day,city_units,rate,personal_spent,personal_after,city_after)
    values(actor,p_request,day_utc,p_city_units,p_rate,cost,after_personal,after_city);
  return jsonb_build_object('ok',true,'replayed',false,'city_units',p_city_units,'rate',p_rate,
    'personal_spent',cost::text,'personal_balance',after_personal::text,'city_balance',after_city::text);
end $$;

revoke all on function public.game_city_coin_exchange_status_v1(),public.game_city_coin_exchange_v1(integer,integer,uuid)
  from public,anon,authenticated;
grant execute on function public.game_city_coin_exchange_status_v1(),public.game_city_coin_exchange_v1(integer,integer,uuid)
  to authenticated;

commit;
