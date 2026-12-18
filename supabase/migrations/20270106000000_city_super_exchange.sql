begin;

-- Rollout is independent from the old personal-coin exchange.
create table game_economy.city_super_exchange_rules_v1 (
  singleton boolean primary key default true check(singleton),
  enabled boolean not null default false
);
insert into game_economy.city_super_exchange_rules_v1 values(true,false);

create table game_economy.server_super_coin_wallet_v1 (
  player uuid primary key references auth.users(id) on delete cascade,
  balance bigint not null check(balance>=0)
);
create table game_economy.city_super_exchange_receipts_v1 (
  player uuid not null references auth.users(id) on delete cascade,
  request_id uuid not null,
  utc_day date not null,
  city_units integer not null check(city_units between 10 and 1000 and city_units%10=0),
  super_after bigint not null check(super_after>=0),
  city_after bigint not null check(city_after>=0),
  primary key(player,request_id)
);
create index city_super_exchange_day_v1 on game_economy.city_super_exchange_receipts_v1(player,utc_day);
alter table game_economy.city_super_exchange_rules_v1 enable row level security;
alter table game_economy.server_super_coin_wallet_v1 enable row level security;
alter table game_economy.city_super_exchange_receipts_v1 enable row level security;
revoke all on game_economy.city_super_exchange_rules_v1,game_economy.server_super_coin_wallet_v1,
  game_economy.city_super_exchange_receipts_v1 from public,anon,authenticated,service_role;

create function game_economy.credit_super_coin_for_confirmed_tap_v1()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  insert into game_economy.server_super_coin_wallet_v1(player,balance) values(new.player,1)
  on conflict(player) do update set balance=game_economy.server_super_coin_wallet_v1.balance+1;
  return new;
end $$;
revoke all on function game_economy.credit_super_coin_for_confirmed_tap_v1() from public,anon,authenticated,service_role;
-- Freeze the receipt stream only for the initial snapshot and installation,
-- so no confirmed tap falls between the historical count and the trigger.
lock table game_economy.personal_tap_request_receipts in share row exclusive mode;
insert into game_economy.server_super_coin_wallet_v1(player,balance)
  select player,count(*) from game_economy.personal_tap_request_receipts where wallet_path='bigint' group by player;
create trigger credit_super_coin_for_confirmed_tap_v1 after insert on game_economy.personal_tap_request_receipts
  for each row when (new.wallet_path='bigint') execute function game_economy.credit_super_coin_for_confirmed_tap_v1();

-- A private, per-account snapshot exists only when that owner has requested a legacy reset.
create table game_economy.legacy_super_coin_retirements_v1 (
  player uuid primary key references auth.users(id) on delete cascade,
  prior_save jsonb,
  prior_revision bigint,
  approved_at timestamptz not null default clock_timestamp()
);
alter table game_economy.legacy_super_coin_retirements_v1 enable row level security;
revoke all on game_economy.legacy_super_coin_retirements_v1 from public,anon,authenticated,service_role;

create function game_economy.guard_retired_legacy_super_coins_v1()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  if exists(select 1 from game_economy.legacy_super_coin_retirements_v1 where player=new.player) then
    new.payload:=jsonb_set(new.payload,'{super_coins}','0'::jsonb,true);
  end if;
  return new;
end $$;
revoke all on function game_economy.guard_retired_legacy_super_coins_v1() from public,anon,authenticated,service_role;
create trigger guard_retired_legacy_super_coins_v1 before insert or update of payload on tycoon.game_saves
  for each row execute function game_economy.guard_retired_legacy_super_coins_v1();

create function public.game_city_super_exchange_status_v1()
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare
  actor uuid:=tycoon.private_build_actor();
  wallet bigint;
  construction bigint;
  used_units bigint;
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
  select city_balance into construction from tycoon.private_build_accounts where player=actor;
  select coalesce(sum(city_units),0) into used_units from game_economy.city_super_exchange_receipts_v1
    where player=actor and utc_day=(statement_timestamp() at time zone 'UTC')::date;
  return jsonb_build_object('enabled',true,'rate',10,'lot',10,'daily_limit',1000,
    'remaining',greatest(0,1000-used_units),'super_balance',coalesce(wallet,0)::text,
    'city_balance',coalesce(construction,0)::text,'legacy_retired',exists(select 1 from game_economy.legacy_super_coin_retirements_v1 where player=actor));
end $$;

create function public.game_city_super_exchange_v1(p_city_units integer,p_rate integer,p_request uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  actor uuid:=tycoon.private_build_actor();
  before_exchange jsonb;
  after_super bigint;
  after_city bigint;
  cost bigint;
  prior game_economy.city_super_exchange_receipts_v1%rowtype;
begin
  perform public.game_assert_gameplay_allowed();
  if p_request is null or p_city_units is null or p_city_units not between 10 and 1000
    or p_city_units%10<>0 or p_rate is distinct from 10 then
    return jsonb_build_object('ok',false,'error','invalid_amount');
  end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select * into prior from game_economy.city_super_exchange_receipts_v1 where player=actor and request_id=p_request;
  if found then
    if prior.city_units<>p_city_units then return jsonb_build_object('ok',false,'error','request_conflict');end if;
    return jsonb_build_object('ok',true,'replayed',true,'city_units',prior.city_units,'super_spent',(prior.city_units*10)::text,
      'super_balance',prior.super_after::text,'city_balance',prior.city_after::text);
  end if;
  perform 1 from game_economy.city_super_exchange_rules_v1 where singleton for share;
  before_exchange:=public.game_city_super_exchange_status_v1();
  if not (before_exchange->>'enabled')::boolean then
    return jsonb_build_object('ok',false,'error',before_exchange->>'error');
  end if;
  if p_city_units>(before_exchange->>'remaining')::integer then
    return jsonb_build_object('ok',false,'error','daily_limit');
  end if;
  cost:=p_city_units*10;
  update game_economy.server_super_coin_wallet_v1 set balance=balance-cost where player=actor and balance>=cost
    returning balance into after_super;
  if not found then return jsonb_build_object('ok',false,'error','insufficient_super_balance');end if;
  insert into tycoon.private_build_accounts(player,city_balance) values(actor,p_city_units)
    on conflict(player) do update set city_balance=tycoon.private_build_accounts.city_balance+excluded.city_balance
    returning city_balance into after_city;
  insert into game_economy.city_super_exchange_receipts_v1(player,request_id,utc_day,city_units,super_after,city_after)
    values(actor,p_request,(statement_timestamp() at time zone 'UTC')::date,p_city_units,after_super,after_city);
  return jsonb_build_object('ok',true,'replayed',false,'city_units',p_city_units,'super_spent',cost::text,
    'super_balance',after_super::text,'city_balance',after_city::text);
end $$;

revoke all on function public.game_city_super_exchange_status_v1(),public.game_city_super_exchange_v1(integer,integer,uuid)
  from public,anon,authenticated;
grant execute on function public.game_city_super_exchange_status_v1(),public.game_city_super_exchange_v1(integer,integer,uuid)
  to authenticated;
commit;
