begin;

create table game_economy.owner_rule_config_v1 (
  key text primary key,
  value jsonb not null,
  revision bigint not null default 1,
  updated_at timestamptz not null default clock_timestamp()
);
create table game_economy.owner_workshop_income_changes_v1 (
  workshop_type integer not null check (workshop_type between 1 and 12),
  starts_at timestamptz not null,
  daily_numerator integer not null check (daily_numerator between 60 and 1740000),
  primary key (workshop_type,starts_at)
);
alter table game_economy.owner_rule_config_v1 enable row level security;
alter table game_economy.owner_workshop_income_changes_v1 enable row level security;
revoke all on game_economy.owner_rule_config_v1,game_economy.owner_workshop_income_changes_v1 from public,anon,authenticated;

create or replace function game_economy.owner_default_rule_v1(p_key text)
returns jsonb language sql immutable set search_path='' as $$
 select case p_key
  when 'rate' then '{"min":30,"max":120,"minutes":20,"fee":5}'::jsonb
  when 'limits' then '{"city_limit":1000,"city_hours":5,"gift_limit":1000,"gift_min":100}'::jsonb
  when 'rewards' then '{"daily_login":500,"daily_taps":3000,"daily_boost":750,"weekly_taps":12000,"gift":3000}'::jsonb
  else null end
$$;

create or replace function game_economy.owner_rule_v1(p_key text)
returns jsonb language sql stable set search_path='' as $$
 select coalesce((select c.value from game_economy.owner_rule_config_v1 c where c.key=p_key),game_economy.owner_default_rule_v1(p_key));
$$;
revoke all on function game_economy.owner_default_rule_v1(text),game_economy.owner_rule_v1(text) from public,anon,authenticated;

-- Validate exact field sets and bounded integers before any casts or changes.
create or replace function game_economy.admin_integer_v1(v jsonb,k text,low integer,high integer)
returns integer language plpgsql immutable set search_path='' as $$
declare result integer; raw text:=v->>k;
begin
  if jsonb_typeof(v->k) is distinct from 'number' or raw is null or raw !~ '^[0-9]{1,9}$' then
    raise exception 'Недопустимое поле: %',k using errcode='22023';
  end if;
  result:=raw::integer;
  if result not between low and high then
    raise exception 'Значение вне диапазона: %',k using errcode='22023';
  end if;
  return result;
end $$;
revoke all on function game_economy.admin_integer_v1(jsonb,text,integer,integer) from public,anon,authenticated;

create or replace function game_economy.owner_default_workshop_v1(n integer)
returns jsonb language sql immutable strict set search_path='' as $$
 select jsonb_build_object('open_price',n::bigint*n*10000*(1000+40*(n-1)+6*(n-1)*(n-2))/1000,
   'upgrades',(select jsonb_agg(n::bigint*n*2500*m/100 order by i)
    from unnest(case (n-1)%3 when 0 then array[100,225,400,700] when 1 then array[115,255,380,610] else array[130,285,430,550] end) with ordinality as g(m,i)),
   'daily_numerator',(array[72,76,80,84,88,92,98,102,108,114,120,126])[n]*60);
$$;
revoke all on function game_economy.owner_default_workshop_v1(integer) from public,anon,authenticated;

create or replace function public.game_owner_rule_state_v1(p_key text)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare base jsonb; saved game_economy.owner_rule_config_v1%rowtype;
begin
  if public.game_is_owner() is not true then raise exception 'Недостаточно прав' using errcode='42501';end if;
  base:=game_economy.owner_default_rule_v1(p_key);
  if p_key ~ '^workshop_([1-9]|1[0-2])$' then
    base:=game_economy.owner_default_workshop_v1(split_part(p_key,'_',2)::integer);
  end if;
  if base is null then raise exception 'Неизвестный редактор' using errcode='22023';end if;
  select * into saved from game_economy.owner_rule_config_v1 where key=p_key;
  return jsonb_build_object('key',p_key,'revision',coalesce(saved.revision,0),'value',coalesce(saved.value,base));
end $$;

create or replace function public.game_owner_apply_rule_v1(p_key text,p_expected bigint,p_value jsonb,p_reason text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  before_state jsonb; prior jsonb; previous_revision bigint; n integer; i integer;
  actor uuid:=auth.uid(); a integer; b integer;
begin
  if public.game_is_owner() is not true then raise exception 'Недостаточно прав' using errcode='42501';end if;
  if char_length(btrim(coalesce(p_reason,''))) not between 10 and 1000 or p_expected is null
    or jsonb_typeof(p_value) is distinct from 'object' or octet_length(p_value::text)>4096 then
    raise exception 'Нужны параметры, версия и причина (10–1000 символов)' using errcode='22023';
  end if;
  -- Separate namespace for rule edits. Economic RPCs take the same lock in shared mode.
  perform pg_advisory_xact_lock(17431,case when p_key like 'workshop_%' then 4 when p_key='rate' then 1 when p_key='limits' then 2 else 3 end);
  before_state:=public.game_owner_rule_state_v1(p_key);
  prior:=before_state->'value'; previous_revision:=(before_state->>'revision')::bigint;
  if p_value=prior then return before_state||jsonb_build_object('changed',false);end if;
  if p_expected<>previous_revision then
    return jsonb_build_object('ok',false,'error','revision_changed','current',before_state);
  end if;
  if (select count(*) from jsonb_object_keys(p_value))<>(select count(*) from jsonb_object_keys(prior)) then
    raise exception 'Неверный набор параметров' using errcode='22023';
  end if;
  if p_key='rate' then
    a:=game_economy.admin_integer_v1(p_value,'min',1,10000);
    b:=game_economy.admin_integer_v1(p_value,'max',a,10000);
    perform game_economy.admin_integer_v1(p_value,'minutes',1,1440);
    perform game_economy.admin_integer_v1(p_value,'fee',0,99);
  elsif p_key='limits' then
    perform game_economy.admin_integer_v1(p_value,'city_limit',1,9000);
    perform game_economy.admin_integer_v1(p_value,'city_hours',1,168);
    a:=game_economy.admin_integer_v1(p_value,'gift_limit',1,100000);
    perform game_economy.admin_integer_v1(p_value,'gift_min',1,a);
  elsif p_key='rewards' then
    foreach prior in array array['"daily_login"'::jsonb,'"daily_taps"'::jsonb,'"daily_boost"'::jsonb,'"weekly_taps"'::jsonb,'"gift"'::jsonb] loop
      perform game_economy.admin_integer_v1(p_value,prior#>>'{}',1,10000000);
    end loop;
    prior:=before_state->'value';
  else
    n:=split_part(p_key,'_',2)::integer;
    perform game_economy.admin_integer_v1(p_value,'open_price',1,100000000);
    perform game_economy.admin_integer_v1(p_value,'daily_numerator',60,1740000);
    if jsonb_typeof(p_value->'upgrades') is distinct from 'array' or jsonb_array_length(p_value->'upgrades')<>4 then
      raise exception 'Нужны четыре цены улучшений' using errcode='22023';
    end if;
    for i in 0..3 loop
      perform game_economy.admin_integer_v1(jsonb_build_object('price',p_value->'upgrades'->i),'price',1,100000000);
    end loop;
    if p_value->'daily_numerator' <> prior->'daily_numerator' then
      insert into game_economy.owner_workshop_income_changes_v1 values
        (n,clock_timestamp(),(p_value->>'daily_numerator')::integer);
    end if;
  end if;
  insert into game_economy.owner_rule_config_v1 as existing(key,value,revision) values(p_key,p_value,previous_revision+1)
    on conflict(key) do update set value=excluded.value,revision=excluded.revision,updated_at=clock_timestamp();
  insert into public.game_admin_audit(actor,action,note) values(actor,'owner_rule_changed',
    jsonb_build_object('key',p_key,'before',prior,'after',p_value,'reason',btrim(p_reason),'revision',previous_revision+1)::text);
  return jsonb_build_object('ok',true,'changed',true,'key',p_key,'revision',previous_revision+1,'value',p_value);
end $$;

revoke all on function public.game_owner_rule_state_v1(text),public.game_owner_apply_rule_v1(text,bigint,jsonb,text) from public,anon,authenticated;
grant execute on function public.game_owner_rule_state_v1(text),public.game_owner_apply_rule_v1(text,bigint,jsonb,text) to authenticated;

alter table game_economy.city_super_exchange_hourly_rates_v1
  drop constraint city_super_exchange_hourly_rates_v1_rate_check,
  add constraint city_super_exchange_hourly_rates_v1_rate_check check(rate between 1 and 10000);
alter table game_economy.city_super_exchange_receipts_v1
  drop constraint city_super_exchange_receipts_v1_check,
  drop constraint city_super_exchange_receipts_v1_city_units_check,
  drop constraint city_super_exchange_receipts_v1_exchange_rate_check,
  add constraint city_super_exchange_receipts_v1_check check(treasury_fee>=0 and treasury_fee<city_units and treasury_fee*100%city_units=0),
  add constraint city_super_exchange_receipts_v1_city_units_check check(city_units between 1 and 9000),
  add constraint city_super_exchange_receipts_v1_exchange_rate_check check(exchange_rate between 1 and 10000);
alter table game_economy.super_gift_receipts_v1
  drop constraint super_gift_receipts_v1_amount_check,
  add constraint super_gift_receipts_v1_amount_check check(amount between 1 and 100000);
create or replace function game_economy.city_super_hourly_rate_v1(p_hour timestamptz)
returns integer language plpgsql set search_path='' as $$
declare
  cfg jsonb:=game_economy.owner_rule_v1('rate');
  lo integer:=(cfg->>'min')::integer; hi integer:=(cfg->>'max')::integer;
  chosen integer; previous integer;
begin
  select rate into chosen from game_economy.city_super_exchange_hourly_rates_v1 where starts_at=p_hour;
  if chosen between lo and hi then return chosen; end if;
  select rate into previous from game_economy.city_super_exchange_hourly_rates_v1
    where starts_at=p_hour-make_interval(mins=>(cfg->>'minutes')::integer);
  if hi>lo and previous between lo and hi then
    chosen:=lo+floor(random()*(hi-lo))::integer;
    if chosen>=previous then chosen:=chosen+1;end if;
  else
    chosen:=lo+floor(random()*(hi-lo+1))::integer;
  end if;
  insert into game_economy.city_super_exchange_hourly_rates_v1 as existing(starts_at,rate)
    values(p_hour,chosen) on conflict(starts_at) do update set rate=excluded.rate
    where existing.rate<lo or existing.rate>hi;
  select rate into strict chosen from game_economy.city_super_exchange_hourly_rates_v1 where starts_at=p_hour;
  return chosen;
end $$;
CREATE OR REPLACE FUNCTION public.game_city_super_exchange_status_v1()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  actor uuid:=tycoon.private_build_actor();
  wallet bigint;
  construction bigint;
  construction_fraction numeric(2,2);
  used_units bigint;
  oldest_trade timestamptz;
  rate_cfg jsonb;
  limit_cfg jsonb;
  quote_step interval;
  limit_window interval;
  maximum integer;
  quote_start timestamptz;
begin
  perform public.game_assert_gameplay_allowed();
  perform pg_advisory_xact_lock_shared(17431,1);
  perform pg_advisory_xact_lock_shared(17431,2);
  rate_cfg:=game_economy.owner_rule_v1('rate');
  limit_cfg:=game_economy.owner_rule_v1('limits');
  quote_step:=make_interval(mins=>(rate_cfg->>'minutes')::integer);
  limit_window:=make_interval(hours=>(limit_cfg->>'city_hours')::integer);
  maximum:=(limit_cfg->>'city_limit')::integer;
  quote_start:=date_bin(quote_step,statement_timestamp(),'2000-01-01 00:00:00+00'::timestamptz);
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
    where player=actor and exchanged_at>statement_timestamp()-limit_window;
  return jsonb_build_object('enabled',true,'rate',game_economy.city_super_hourly_rate_v1(quote_start),
    'rate_seconds',ceil(extract(epoch from quote_start+quote_step-statement_timestamp()))::integer,'lot',1,'daily_limit',maximum,'fee_percent',(rate_cfg->>'fee')::integer,
    'limit_window_seconds',extract(epoch from limit_window)::integer,
    'limit_seconds',coalesce(ceil(extract(epoch from oldest_trade+limit_window-statement_timestamp()))::integer,0),
    'remaining',greatest(0,maximum-used_units),'super_balance',coalesce(wallet,0)::text,
    'city_balance',coalesce(construction,0)::text,'city_fraction',coalesce(construction_fraction,0)::text,'legacy_retired',exists(select 1 from game_economy.legacy_super_coin_retirements_v1 where player=actor));
end $function$;
CREATE OR REPLACE FUNCTION game_economy.city_super_exchange_v2(p_city_units integer, p_rate integer, p_request uuid, p_fee_percent integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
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
  if p_request is null or p_city_units is null or p_city_units not between 1 and 9000
    or p_rate is null then
    return jsonb_build_object('ok',false,'error','invalid_amount');
  end if;
  perform pg_advisory_xact_lock_shared(17431,1);
  perform pg_advisory_xact_lock_shared(17431,2);
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select * into prior from game_economy.city_super_exchange_receipts_v1 where player=actor and request_id=p_request;
  if found then
    if prior.city_units<>p_city_units or prior.exchange_rate<>p_rate then return jsonb_build_object('ok',false,'error','request_conflict');end if;
    if coalesce(p_fee_percent,0)<>(prior.treasury_fee*100/prior.city_units) then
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
  perform 1 from game_economy.city_super_exchange_rules_v1 where singleton for share;
  before_exchange:=public.game_city_super_exchange_status_v1();
  if not (before_exchange->>'enabled')::boolean then
    return jsonb_build_object('ok',false,'error',before_exchange->>'error');
  end if;
  if p_fee_percent is distinct from (before_exchange->>'fee_percent')::integer then
    return jsonb_build_object('ok',false,'error','fee_changed');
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
  fee:=p_city_units::numeric*p_fee_percent/100;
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
end $function$;
CREATE OR REPLACE FUNCTION public.game_city_super_exchange_v2(p_city_units integer, p_rate integer, p_request uuid, p_fee_percent integer)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  return game_economy.city_super_exchange_v2(p_city_units,p_rate,p_request,p_fee_percent);
end $function$;
CREATE OR REPLACE FUNCTION public.game_super_gift_verify_v1(p_nickname text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  actor uuid:=tycoon.private_build_actor();
  target record;
  balance_now bigint;
  sent numeric;
  rank_index integer;
  city_name text;
  confirmation uuid;
  clean_name text:=lower(btrim(p_nickname));
  state jsonb;
  rule_cfg jsonb;
  maximum integer;
  minimum integer;
begin
  perform public.game_assert_gameplay_allowed();
  perform pg_advisory_xact_lock_shared(17431,2);
  rule_cfg:=game_economy.owner_rule_v1('limits');
  maximum:=(rule_cfg->>'gift_limit')::integer;
  minimum:=(rule_cfg->>'gift_min')::integer;
  if not exists(select 1 from game_economy.personal_wallet_bigint where player=actor) then
    return jsonb_build_object('ok',false,'error','wallet_unavailable');
  end if;
  select balance into balance_now from game_economy.server_super_coin_wallet_v1 where player=actor;
  select coalesce(sum(amount),0) into sent from game_economy.super_gift_receipts_v1
    where sender=actor and utc_day=(statement_timestamp() at time zone 'UTC')::date;
  state:=jsonb_build_object('ok',true,'super_balance',coalesce(balance_now,0)::text,'minimum',minimum,'daily_limit',maximum,'remaining',greatest(0,maximum-sent));
  if p_nickname is null then return state; end if;
  if clean_name='' or char_length(clean_name)>32 then return jsonb_build_object('ok',false,'error','invalid_nickname'); end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select p.player,p.nickname,p.avatar_id into target from public.game_player_profiles p
    where lower(btrim(p.nickname))=clean_name
      and exists(select 1 from game_economy.personal_wallet_bigint w where w.player=p.player);
  if not found then return jsonb_build_object('ok',false,'error','not_found'); end if;
  select attained_rank_index into rank_index from game_economy.personal_wallet_reward_rank where player=target.player;
  select city into city_name from public.city_members where user_id=target.player limit 1;
  if target.player<>actor then
    confirmation:=gen_random_uuid();
  insert into game_economy.super_gift_verified_v1 as v(sender,recipient,ticket,nickname,expires_at)
    values(actor,target.player,confirmation,target.nickname,clock_timestamp()+interval '10 minutes')
    on conflict(sender) do update set recipient=excluded.recipient,ticket=excluded.ticket,
      nickname=excluded.nickname,expires_at=excluded.expires_at;
  end if;
  return state||jsonb_build_object('ticket',confirmation,'recipient',jsonb_build_object(
    'is_self',target.player=actor,'nickname',target.nickname,'avatar_id',target.avatar_id,'city',coalesce(city_name,''),
    'rank_index',coalesce(rank_index,0),'level',game_economy.personal_confirmed_tap_level_v1(target.player)));
end $function$;
CREATE OR REPLACE FUNCTION public.game_super_gift_send_v1(p_ticket uuid, p_amount integer, p_request uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  actor uuid:=tycoon.private_build_actor();
  target uuid;
  locked_player uuid;
  prior game_economy.super_gift_receipts_v1%rowtype;
  sent numeric;
  balance_now bigint;
  today date;
  rule_cfg jsonb;
  maximum integer;
  minimum integer;
begin
  perform public.game_assert_gameplay_allowed();
  perform pg_advisory_xact_lock_shared(17431,2);
  rule_cfg:=game_economy.owner_rule_v1('limits');
  maximum:=(rule_cfg->>'gift_limit')::integer;
  minimum:=(rule_cfg->>'gift_min')::integer;
  if p_ticket is null or p_request is null or p_amount is null or p_amount not between 1 and 100000 then
    return jsonb_build_object('ok',false,'error','invalid_amount');
  end if;
  select coalesce(
    (select r.recipient from game_economy.super_gift_receipts_v1 r where r.sender=actor and r.request_id=p_request),
    (select v.recipient from game_economy.super_gift_verified_v1 v where v.sender=actor and v.ticket=p_ticket))
    into target;
  if target is null or target=actor then return jsonb_build_object('ok',false,'error','verify_again'); end if;
  -- Same player lock as taps and the city exchange. Sorting avoids opposite-direction deadlocks.
  for locked_player in select u from unnest(array[actor,target]) as q(u) order by u loop
    perform pg_advisory_xact_lock(hashtextextended(locked_player::text,239857));
  end loop;
  today:=(clock_timestamp() at time zone 'UTC')::date;
  select * into prior from game_economy.super_gift_receipts_v1 where sender=actor and request_id=p_request;
  select coalesce(sum(amount),0) into sent from game_economy.super_gift_receipts_v1 where sender=actor and utc_day=today;
  if prior.request_id is not null then
    if prior.ticket<>p_ticket or prior.amount<>p_amount then return jsonb_build_object('ok',false,'error','request_conflict'); end if;
    select balance into balance_now from game_economy.server_super_coin_wallet_v1 where player=actor;
    return jsonb_build_object('ok',true,'replayed',true,'amount',p_amount,
      'super_balance',coalesce(balance_now,0)::text,'minimum',minimum,'daily_limit',maximum,'remaining',greatest(0,maximum-sent));
  end if;
  -- Leave receipts from before the minimum replayable without another debit.
  if p_amount<minimum then
    return jsonb_build_object('ok',false,'error','minimum_amount','minimum',minimum);
  end if;
  if not exists(select 1 from game_economy.personal_wallet_bigint where player=actor)
    or not exists(select 1 from game_economy.personal_wallet_bigint where player=target) then
    return jsonb_build_object('ok',false,'error','wallet_unavailable');
  end if;
  perform 1 from game_economy.super_gift_verified_v1 v join public.game_player_profiles p
    on p.player=v.recipient and p.nickname=v.nickname
    where v.sender=actor and v.recipient=target and v.ticket=p_ticket and v.expires_at>clock_timestamp()
    for share of p;
  if not found then return jsonb_build_object('ok',false,'error','verify_again'); end if;
  if sent+p_amount>maximum then return jsonb_build_object('ok',false,'error','daily_limit','minimum',minimum,'daily_limit',maximum,'remaining',greatest(0,maximum-sent)); end if;
  update game_economy.server_super_coin_wallet_v1 set balance=balance-p_amount
    where player=actor and balance>=p_amount returning balance into balance_now;
  if not found then return jsonb_build_object('ok',false,'error','insufficient_balance'); end if;
  insert into game_economy.server_super_coin_wallet_v1 as w(player,balance) values(target,p_amount)
    on conflict(player) do update set balance=w.balance+excluded.balance;
  insert into game_economy.super_gift_receipts_v1(sender,request_id,recipient,ticket,amount,utc_day)
    values(actor,p_request,target,p_ticket,p_amount,today);
  return jsonb_build_object('ok',true,'replayed',false,'amount',p_amount,
    'super_balance',balance_now::text,'minimum',minimum,'daily_limit',maximum,'remaining',maximum-sent-p_amount);
end $function$;
CREATE OR REPLACE FUNCTION public.game_personal_claim_daily_login_unranked_v1()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid:=(select auth.uid());balance_now bigint;now_at timestamptz:=clock_timestamp();period_day date;
  prior game_economy.personal_daily_task_claims%rowtype;wallet_result jsonb;operation_key uuid;
begin
  perform pg_advisory_xact_lock_shared(17431,3);
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor for update;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated'); end if;
  period_day:=game_economy.personal_daily_period_v1(now_at);
  select * into prior from game_economy.personal_daily_task_claims c
    where c.player=actor and c.task_id='daily_login' and c.period_start=period_day;
  if found then
    return jsonb_build_object('enabled',true,'claimed',true,'replayed',true,'task_id','daily_login',
      'period_start',period_day,'period_ends_at',((period_day+1)::timestamp at time zone 'UTC'),
      'reward_coins',prior.reward_coins,'balance',balance_now,'server_time',now_at);
  end if;
  operation_key:=md5('personal-daily-login-v1:'||actor::text||':'||period_day::text)::uuid;
  wallet_result:=game_economy.apply_personal_wallet_bigint_v1(actor,operation_key,'credit',(game_economy.owner_rule_v1('rewards')->>'daily_login')::integer,'gameplay');
  if coalesce((wallet_result->>'replayed')::boolean,false) then
    raise exception 'Daily wallet operation exists without a task receipt' using errcode='55000';
  end if;
  balance_now:=(wallet_result->>'balance')::bigint;
  insert into game_economy.personal_daily_task_claims(player,task_id,period_start,reward_coins,balance_after)
    values(actor,'daily_login',period_day,(game_economy.owner_rule_v1('rewards')->>'daily_login')::integer,balance_now);
  return jsonb_build_object('enabled',true,'claimed',true,'replayed',false,'task_id','daily_login',
    'period_start',period_day,'period_ends_at',((period_day+1)::timestamp at time zone 'UTC'),
    'reward_coins',(game_economy.owner_rule_v1('rewards')->>'daily_login')::integer,'balance',balance_now,'server_time',now_at);
end $function$;
CREATE OR REPLACE FUNCTION public.game_personal_claim_periodic_tap_task_unranked_v1(p_task_id text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  actor uuid:=(select auth.uid()); balance_now bigint; now_at timestamptz:=clock_timestamp();
  day_start date; week_start date; enabled_at timestamptz; progress bigint; goal bigint; reward bigint;
  reward_period date; wallet_result jsonb; operation_key uuid; prior_balance bigint;
  daily_prior game_economy.personal_daily_task_claims%rowtype;
  weekly_prior game_economy.personal_weekly_task_claims%rowtype; replayed boolean:=false;
begin
  perform pg_advisory_xact_lock_shared(17431,3);
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_task_id is null or p_task_id not in ('daily_confirmed_taps_1000','daily_boost','weekly_confirmed_taps_15000') then
    raise exception 'Unknown server task' using errcode='22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor for update;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated'); end if;
  select r.enabled_at into enabled_at from game_economy.personal_tap_task_rollout_v1 r where r.singleton;
  day_start:=game_economy.personal_daily_period_v1(now_at);
  week_start:=game_economy.personal_week_period_v1(now_at);
  if p_task_id='daily_confirmed_taps_1000' then
    goal:=1000; reward:=(game_economy.owner_rule_v1('rewards')->>'daily_taps')::integer; reward_period:=day_start;
    select count(*) into progress from game_economy.personal_tap_request_receipts r
      where r.player=actor and r.created_at>=enabled_at
        and r.created_at>=(day_start::timestamp at time zone 'UTC')
        and r.created_at<((day_start+1)::timestamp at time zone 'UTC');
    select * into daily_prior from game_economy.personal_daily_task_claims c
      where c.player=actor and c.task_id=p_task_id and c.period_start=day_start;
    replayed:=found;
  elsif p_task_id='daily_boost' then
    goal:=1; reward:=(game_economy.owner_rule_v1('rewards')->>'daily_boost')::integer; reward_period:=day_start;
    select count(*) into progress from game_economy.personal_tap_boost_requests r
      where r.player=actor and r.created_at>=enabled_at
        and r.created_at>=(day_start::timestamp at time zone 'UTC')
        and r.created_at<((day_start+1)::timestamp at time zone 'UTC');
    select * into daily_prior from game_economy.personal_daily_task_claims c
      where c.player=actor and c.task_id=p_task_id and c.period_start=day_start;
    replayed:=found;
  else
    goal:=15000; reward:=(game_economy.owner_rule_v1('rewards')->>'weekly_taps')::integer; reward_period:=week_start;
    select count(*) into progress from game_economy.personal_tap_request_receipts r
      where r.player=actor and r.created_at>=enabled_at
        and r.created_at>=(week_start::timestamp at time zone 'UTC')
        and r.created_at<((week_start+7)::timestamp at time zone 'UTC');
    select * into weekly_prior from game_economy.personal_weekly_task_claims c
      where c.player=actor and c.task_id=p_task_id and c.period_start=week_start;
    replayed:=found;
  end if;
  if replayed then
    if p_task_id='weekly_confirmed_taps_15000' then prior_balance:=weekly_prior.balance_after;
    else prior_balance:=daily_prior.balance_after; end if;
    return jsonb_build_object('enabled',true,'claimed',true,'replayed',true,'task_id',p_task_id,
      'period_start',reward_period,'progress',progress,'goal',goal,'reward_coins',reward,
      'balance',balance_now,'receipt_balance',prior_balance,'server_time',now_at);
  end if;
  if progress<goal then raise exception 'Server task threshold is not reached' using errcode='22023'; end if;
  operation_key:=md5('personal-periodic-task-v1:'||actor::text||':'||p_task_id||':'||reward_period::text)::uuid;
  wallet_result:=game_economy.apply_personal_wallet_bigint_v1(actor,operation_key,'credit',reward,'gameplay');
  if coalesce((wallet_result->>'replayed')::boolean,false) then
    raise exception 'Task wallet operation exists without a receipt' using errcode='55000';
  end if;
  balance_now:=(wallet_result->>'balance')::bigint;
  if p_task_id='weekly_confirmed_taps_15000' then
    insert into game_economy.personal_weekly_task_claims(player,task_id,period_start,reward_coins,balance_after)
      values(actor,p_task_id,week_start,reward,balance_now);
  else
    insert into game_economy.personal_daily_task_claims(player,task_id,period_start,reward_coins,balance_after)
      values(actor,p_task_id,day_start,reward,balance_now);
  end if;
  return jsonb_build_object('enabled',true,'claimed',true,'replayed',false,'task_id',p_task_id,
    'period_start',reward_period,'progress',progress,'goal',goal,'reward_coins',reward,
    'balance',balance_now,'server_time',now_at,'reward_power_level',1);
end $function$;
CREATE OR REPLACE FUNCTION game_economy.claim_super_gift_task_v1()
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare
  actor uuid:=tycoon.private_build_actor();
  operation uuid:=game_economy.super_gift_task_key_v1(actor);
  paid bigint;
  balance_now bigint;
  result jsonb;
begin
  perform pg_advisory_xact_lock_shared(17431,3);
  perform public.game_assert_gameplay_allowed();
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  if not exists(select 1 from game_economy.personal_wallet_bigint_rollout where singleton and enabled) then
    return jsonb_build_object('enabled',false,'error','wallet_unavailable');
  end if;
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor;
  if not found then return jsonb_build_object('enabled',false,'error','wallet_unavailable'); end if;
  select amount into paid from game_economy.personal_wallet_bigint_operations where player=actor and operation_key=operation;
  if paid is not null then
    return jsonb_build_object('enabled',true,'claimed',true,'replayed',true,
      'task_id','gift_supercoins_1000','balance',balance_now::text,'reward_coins',paid);
  end if;
  if game_economy.super_gift_task_progress_v1(actor)<1000 then
    return jsonb_build_object('enabled',true,'claimed',false,'error','goal_not_reached');
  end if;
  result:=game_economy.credit_personal_reward_v1(actor,operation,(game_economy.owner_rule_v1('rewards')->>'gift')::integer,'achievement');
  return jsonb_build_object('enabled',true,'claimed',true,'replayed',false,
    'task_id','gift_supercoins_1000','balance',result->>'balance','reward_coins',result->'amount');
end $function$;
CREATE OR REPLACE FUNCTION public.game_personal_daily_tasks_status_v1()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare who uuid:=auth.uid();result jsonb;balance_now bigint;rank_now smallint;mult smallint;
begin
  result:=public.game_personal_daily_tasks_status_unranked_v1();
  if coalesce((result->>'enabled')::boolean,false)=false then return result; end if;
  balance_now:=(result->>'balance')::bigint;
  select attained_rank_index into rank_now from game_economy.personal_wallet_reward_rank where player=who;
  rank_now:=coalesce(rank_now,0);mult:=rank_now+1;
  return result||jsonb_build_object('current_rank_index',game_economy.personal_reward_rank_for_balance_v1(balance_now),
    'attained_rank_index',rank_now,'reward_multiplier',mult,'reward_source','highest_server_attained_rank',
    'daily_login_base_reward',(game_economy.owner_rule_v1('rewards')->>'daily_login')::integer,'daily_login_reward',(game_economy.owner_rule_v1('rewards')->>'daily_login')::integer*mult);
end $function$;
CREATE OR REPLACE FUNCTION public.game_personal_periodic_tap_tasks_status_v1()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare who uuid:=auth.uid();result jsonb;balance_now bigint;rank_now smallint;mult smallint;gift_paid bigint;
begin
  result:=public.game_personal_periodic_tap_tasks_status_unranked_v1();
  if coalesce((result->>'enabled')::boolean,false)=false then return result; end if;
  balance_now:=(result->>'balance')::bigint;
  select attained_rank_index into rank_now from game_economy.personal_wallet_reward_rank where player=who;
  rank_now:=coalesce(rank_now,0);mult:=rank_now+1;
  select amount into gift_paid from game_economy.personal_wallet_bigint_operations
    where player=who and operation_key=game_economy.super_gift_task_key_v1(who);
  return result||jsonb_build_object('current_rank_index',game_economy.personal_reward_rank_for_balance_v1(balance_now),
    'attained_rank_index',rank_now,'reward_multiplier',mult,'reward_source','highest_server_attained_rank',
    'daily_login_base_reward',(game_economy.owner_rule_v1('rewards')->>'daily_login')::integer,'daily_login_reward',(game_economy.owner_rule_v1('rewards')->>'daily_login')::integer*mult,
    'daily_taps_base_reward',(game_economy.owner_rule_v1('rewards')->>'daily_taps')::integer,'daily_taps_reward',(game_economy.owner_rule_v1('rewards')->>'daily_taps')::integer*mult,
    'daily_boost_base_reward',(game_economy.owner_rule_v1('rewards')->>'daily_boost')::integer,'daily_boost_reward',(game_economy.owner_rule_v1('rewards')->>'daily_boost')::integer*mult,
    'weekly_taps_base_reward',(game_economy.owner_rule_v1('rewards')->>'weekly_taps')::integer,'weekly_taps_reward',(game_economy.owner_rule_v1('rewards')->>'weekly_taps')::integer*mult,
    'gift_supercoins_progress',case when gift_paid is not null then 1000 else game_economy.super_gift_task_progress_v1(who) end,
    'gift_supercoins_claimed',gift_paid is not null,'gift_supercoins_reward',coalesce(gift_paid,(game_economy.owner_rule_v1('rewards')->>'gift')::integer*mult));
end $function$;

create or replace function game_economy.workshop_open_base_price_v1(slot integer)
returns bigint language sql stable strict set search_path='' as $$
 select (coalesce(game_economy.owner_rule_v1('workshop_'||slot),game_economy.owner_default_workshop_v1(slot))->>'open_price')::bigint;
$$;
create or replace function game_economy.workshop_upgrade_base_price_v1(slot integer,current_level integer)
returns bigint language sql stable strict set search_path='' as $$
 select (coalesce(game_economy.owner_rule_v1('workshop_'||slot),game_economy.owner_default_workshop_v1(slot))->'upgrades'->>(current_level-1))::bigint;
$$;
create or replace function game_economy.workshop_base_daily_numerator_v1(slot integer)
returns integer language sql stable strict set search_path='' as $$
 select (coalesce(game_economy.owner_rule_v1('workshop_'||slot),game_economy.owner_default_workshop_v1(slot))->>'daily_numerator')::integer;
$$;

-- Integrate a rate only from its effective timestamp, preserving old fractions.
create or replace function game_economy.workshop_cycle_units_v3(started timestamptz,settled timestamptz,checked_at timestamptz,slot integer,workshop_level smallint,prior_units bigint)
returns bigint language sql stable strict set search_path='' as $$
 with bounds as (
    select least(checked_at,started+interval '24 hours') as ending, game_economy.workshop_rate_cutover_v1() as cutover
 ), timeline as (
    select greatest(settled,cutover) as opens, ending from bounds where ending>greatest(settled,cutover)
    union all
    select c.starts_at,b.ending from game_economy.owner_workshop_income_changes_v1 c cross join bounds b
      where c.workshop_type=slot and c.starts_at>greatest(settled,b.cutover) and c.starts_at<b.ending
 ), slices as (
    select opens,lead(opens,1,ending) over (order by opens) as closes from timeline
 )
 select prior_units + workshop_level * (
   greatest(0,floor(extract(epoch from (least(ending,cutover)-settled))*1000000))::bigint*5800
   + coalesce((select sum(floor(extract(epoch from (s.closes-s.opens))*1000000)::bigint *
       coalesce((select c.daily_numerator from game_economy.owner_workshop_income_changes_v1 c where c.workshop_type=slot and c.starts_at<=s.opens order by c.starts_at desc limit 1),
          (game_economy.owner_default_workshop_v1(slot)->>'daily_numerator')::integer))
     from slices s),0)::bigint
 ) from bounds;
$$;
CREATE OR REPLACE FUNCTION public.game_personal_workshops_v3(p_action text DEFAULT 'status'::text, p_request uuid DEFAULT NULL::uuid, p_slot integer DEFAULT 0, p_expected integer DEFAULT 0, p_quoted_price bigint DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  who uuid:=auth.uid();
  t timestamptz;
  base jsonb;
  ws game_economy.personal_workshops_v1%rowtype;
  cycle game_economy.personal_workshop_cycles_v2%rowtype;
  receipt game_economy.personal_workshop_receipts_v1%rowtype;
  denominator constant bigint:=5184000000000;
  units bigint;
  amount bigint:=0;
  super_now bigint;
  replayed boolean:=false;
  slots jsonb;
  sum_claimable bigint;
  daily_total bigint;
  levels_sum bigint;
  saved bigint:=0;
  share_units bigint;
  i integer;
begin
  perform pg_advisory_xact_lock_shared(17431,4);
  if p_action is null or p_action not in ('status','open','open_choice','upgrade','collect','legacy')
    or p_slot is null or p_expected is null or p_quoted_price is null
    or (p_action<>'status' and (p_request is null or p_request::text !~ '^........-....-4...-[89ab]...-............$')) then
    raise exception 'Invalid workshop request' using errcode='22023';
  end if;
  -- The private status routine checks Google auth, sanctions and wallet rollout,
  -- and holds the shared wallet locks for the remainder of this transaction.
  base:=public.workshop_shared_cycle_v1();
  if not (base->>'enabled')::boolean then return base; end if;
  t:=clock_timestamp();
  select * into strict ws from game_economy.personal_workshops_v1 where player=who;
  if not ws.uses_separate_cycles then
    select coalesce(sum(level),0) into levels_sum from unnest(ws.levels) level;
    units:=greatest(0,floor(extract(epoch from
      (least(t,ws.collected_at+interval '24 hours')-ws.settled_at))*1000000))::bigint*levels_sum*5800 + ws.accrued;
    for i in 1..cardinality(ws.levels) loop
      -- Allocate whole earned coins by level; keep the exact remainder and all
      -- indivisible coins on the last workshop so the old payout is not reduced.
      share_units:=case when i=cardinality(ws.levels) then units-saved
        else (units/denominator*ws.levels[i]/levels_sum)*denominator end;
      insert into game_economy.personal_workshop_cycles_v2(player,slot,started_at,settled_at,accrued)
        values(who,i,ws.collected_at,t,share_units);
      saved:=saved+share_units;
    end loop;
    update game_economy.personal_workshops_v1 set uses_separate_cycles=true where player=who;
  end if;

  if p_action='collect' then
    select * into receipt from game_economy.personal_workshop_receipts_v1 where player=who and request=p_request;
    if found then
      if receipt.action<>'collect' or receipt.slot<>p_slot or receipt.expected<>p_expected or receipt.quoted_price<>p_quoted_price then
        raise exception 'Workshop request already used' using errcode='22023';
      end if;
      replayed:=true;
      amount:=receipt.amount;
    else
      if p_slot<1 or p_slot>cardinality(ws.levels) or p_expected<>0 or p_quoted_price<>0 then
        raise exception 'Select one workshop to collect' using errcode='22023';
      end if;
      if exists(select 1 from game_economy.personal_wallet_bigint_operations where player=who and operation_key=p_request)
        or exists(select 1 from game_economy.personal_ordinary_manager_requests_v1 where player=who and request_id=p_request) then
        raise exception 'Wallet request already used' using errcode='22023';
      end if;
      select * into strict cycle from game_economy.personal_workshop_cycles_v2 where player=who and slot=p_slot;
      units:=game_economy.workshop_cycle_units_v3(cycle.started_at,cycle.settled_at,t,coalesce(ws.workshop_types[p_slot],p_slot),ws.levels[p_slot],cycle.accrued);
      amount:=units/denominator;
      if amount>0 then
        insert into game_economy.server_super_coin_wallet_v1(player,balance) values(who,amount)
        on conflict(player) do update set balance=game_economy.server_super_coin_wallet_v1.balance+excluded.balance;
      end if;
      if amount>0 or t>=cycle.started_at+interval '24 hours' then
        update game_economy.personal_workshop_cycles_v2 set started_at=t,settled_at=t,accrued=units%denominator
          where player=who and slot=p_slot;
      end if;
      insert into game_economy.personal_workshop_receipts_v1 values(who,p_request,p_action,p_slot,0,amount,0);
    end if;
  elsif p_action<>'status' then
    -- Reuse the existing server quotes, wallet rules and idempotent receipts.
    -- The shared accrual fields are historical; never call shared collect here.
    base:=public.workshop_shared_cycle_v1(p_action,p_request,p_slot,p_expected,p_quoted_price);
    replayed:=coalesce((base->>'replayed')::boolean,false);
    amount:=coalesce((base->>'amount')::bigint,0);
    if not replayed and p_action in ('open','open_choice') then
      insert into game_economy.personal_workshop_cycles_v2(player,slot,started_at,settled_at,accrued)
        values(who,cardinality(ws.levels)+1,t,t,0);
    elsif not replayed and p_action='upgrade' then
      select * into strict cycle from game_economy.personal_workshop_cycles_v2 where player=who and slot=p_slot;
      units:=game_economy.workshop_cycle_units_v3(cycle.started_at,cycle.settled_at,t,coalesce(ws.workshop_types[p_slot],p_slot),ws.levels[p_slot],cycle.accrued);
      update game_economy.personal_workshop_cycles_v2 set settled_at=t,accrued=units where player=who and slot=p_slot;
    end if;
    select * into strict ws from game_economy.personal_workshops_v1 where player=who;
  end if;

  select coalesce(balance,0) into super_now from game_economy.server_super_coin_wallet_v1 where player=who;
  select coalesce(jsonb_agg(jsonb_build_object('slot',slot,'level',level,'claimable',claimable,
      'remaining_seconds',remaining,'daily_numerator',daily_numerator) order by slot),'[]'),coalesce(sum(claimable),0),coalesce(sum(daily_numerator),0)
    into slots,sum_claimable,daily_total
  from (
    select c.slot,ws.levels[c.slot] as level,
      game_economy.workshop_cycle_units_v3(c.started_at,c.settled_at,t,coalesce(ws.workshop_types[c.slot],c.slot),ws.levels[c.slot],c.accrued)/denominator as claimable,
      ws.levels[c.slot]*game_economy.workshop_base_daily_numerator_v1(coalesce(ws.workshop_types[c.slot],c.slot)) as daily_numerator,
      greatest(0,ceil(extract(epoch from c.started_at+interval '24 hours'-t)))::int as remaining
    from game_economy.personal_workshop_cycles_v2 c where c.player=who
  ) result;
  return (base - 'elapsed_seconds') || jsonb_build_object('action',p_action,'request',p_request,'replayed',replayed,
    'amount',amount,'claimable',sum_claimable,'cycles',slots,'super_balance',coalesce(super_now,0)::text,
    'daily_numerator',daily_total,
    'workshop_types',coalesce(ws.workshop_types,array(select generate_series(1,cardinality(ws.levels)))),
    'opening_offers',coalesce((
      select jsonb_agg(jsonb_build_object('type',n,'price',
        game_economy.workshop_open_base_price_v1(n)*(base->>'price_multiplier')::integer) order by n)
      from generate_series(1,12) n
      where not (n=any(coalesce(ws.workshop_types,array(select generate_series(1,cardinality(ws.levels))))))
    ),'[]'::jsonb),
    'daily_base_numerators',
    (select jsonb_agg(game_economy.workshop_base_daily_numerator_v1(n) order by n) from generate_series(1,12) n));
end $function$;
CREATE OR REPLACE FUNCTION public.workshop_shared_cycle_v1(p_action text DEFAULT 'status'::text, p_request uuid DEFAULT NULL::uuid, p_slot integer DEFAULT 0, p_expected integer DEFAULT 0, p_quoted_price bigint DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  who uuid:=auth.uid();
  t timestamptz;
  old_state game_economy.personal_ordinary_manager_state_v1%rowtype;
  ws game_economy.personal_workshops_v1%rowtype;
  receipt game_economy.personal_workshop_receipts_v1%rowtype;
  -- Units are microseconds ? summed levels ? 5800. This denominator is exact.
  denominator constant bigint:=5184000000000;
  units bigint;
  elapsed bigint;
  levels_sum bigint;
  amount bigint:=0;
  price bigint:=0;
  multiplier integer;
  balance_now bigint;
  super_now bigint;
  taps bigint;
  wallet_result jsonb;
  repeated boolean:=false;
begin
  perform pg_advisory_xact_lock_shared(17431,4);
  if who is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers')?'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_action is null or p_action not in ('status','open','open_choice','upgrade','collect','legacy') or p_slot is null or p_expected is null or p_quoted_price is null
    or (p_action<>'status' and (p_request is null or p_request::text !~ '^........-....-4...-[89ab]...-............$')) then
    raise exception 'Invalid workshop request' using errcode='22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(who::text,741));
  perform pg_advisory_xact_lock(hashtextextended(who::text,239857));
  if not exists(select 1 from game_economy.personal_wallet_bigint_rollout where singleton and enabled)
    or not exists(select 1 from game_economy.personal_wallet_bigint_ready_players where player=who) then
    return jsonb_build_object('enabled',false,'error','server_wallet_not_enabled');
  end if;
  select balance into balance_now from game_economy.personal_wallet_bigint where player=who for update;
  if not found then return jsonb_build_object('enabled',false,'error','server_wallet_not_enabled');end if;
  select coalesce((select score.taps from tycoon.tap_scores score where score.player=who),0) into taps;
  select coalesce((select attained_rank_index+1 from game_economy.personal_wallet_reward_rank where player=who),1) into multiplier;
  t:=clock_timestamp();
  select * into ws from game_economy.personal_workshops_v1 where player=who;
  if not found then
    select * into old_state from game_economy.personal_ordinary_manager_state_v1 where player=who;
    elapsed:=greatest(0,floor(extract(epoch from
      (least(t,old_state.last_claim_at+interval '24 hours')-greatest(old_state.last_settled_at,old_state.last_claim_at)))*1000000))::bigint;
    insert into game_economy.personal_workshops_v1(player,levels,settled_at,collected_at,legacy_due)
    values(who,array_fill(1::smallint,array[coalesce(old_state.manager_count,0)]),t,t,
      coalesce(old_state.pending_coins+(elapsed*old_state.manager_count::bigint*120+old_state.fractional_numerator)/3600000000,0))
    returning * into ws;
  end if;
  select coalesce(sum(level),0) into levels_sum from unnest(ws.levels) level;
  elapsed:=greatest(0,floor(extract(epoch from (least(t,ws.collected_at+interval '24 hours')-ws.settled_at))*1000000))::bigint;
  units:=ws.accrued+elapsed*levels_sum*5800;
  if p_action<>'status' then
    select * into receipt from game_economy.personal_workshop_receipts_v1 where player=who and request=p_request;
    if found then
      if receipt.action<>p_action or receipt.slot<>p_slot or receipt.expected<>p_expected or receipt.quoted_price<>p_quoted_price then
        raise exception 'Workshop request already used' using errcode='22023';
      end if;
      repeated:=true;
      amount:=receipt.amount;
    else
      if exists(select 1 from game_economy.personal_wallet_bigint_operations where player=who and operation_key=p_request)
        or exists(select 1 from game_economy.personal_ordinary_manager_requests_v1 where player=who and request_id=p_request) then
        raise exception 'Wallet request already used' using errcode='22023';
      end if;
      if p_action in ('open','open_choice') then
        if cardinality(ws.levels)>=12 or p_expected<>cardinality(ws.levels) or taps<1000 then
          raise exception 'Opening is unavailable or quote expired' using errcode='22023';
        end if;
        if p_action='open_choice' then
          if not ws.uses_separate_cycles or p_slot not between 1 and 12 then
            raise exception 'Select an available workshop' using errcode='22023';
          end if;
          ws.workshop_types:=coalesce(ws.workshop_types,array(select generate_series(1,cardinality(ws.levels))));
          if p_slot=any(ws.workshop_types) then
            raise exception 'Workshop already owned' using errcode='22023';
          end if;
          ws.workshop_types:=array_append(ws.workshop_types,p_slot);
          price:=game_economy.workshop_open_base_price_v1(p_slot);
        else
          if ws.workshop_types is not null then
            raise exception 'Select which workshop to open' using errcode='22023';
          end if;
          price:=game_economy.workshop_open_base_price_v1(p_expected+1);
        end if;
        if p_expected=0 then ws.collected_at:=t; end if;
        ws.levels:=array_append(ws.levels,1::smallint);
      elsif p_action='upgrade' then
        if p_slot<1 or p_slot>cardinality(ws.levels) or p_expected not between 1 and 4 or ws.levels[p_slot]<>p_expected then
          raise exception 'Upgrade is unavailable or quote expired' using errcode='22023';
        end if;
        price:=game_economy.workshop_upgrade_base_price_v1(coalesce(ws.workshop_types[p_slot],p_slot),p_expected);
        ws.levels[p_slot]:=(p_expected+1)::smallint;
      elsif p_action='collect' then
        amount:=units/denominator;
        if amount>0 then
          insert into game_economy.server_super_coin_wallet_v1(player,balance) values(who,amount)
          on conflict(player) do update set balance=game_economy.server_super_coin_wallet_v1.balance+excluded.balance;
          units:=units%denominator;
          ws.collected_at:=t;
        end if;
      else
        amount:=ws.legacy_due;
        if amount>0 then
          wallet_result:=game_economy.apply_personal_wallet_bigint_v1(who,p_request,'credit',amount,'gameplay');
          balance_now:=(wallet_result->>'balance')::bigint;
          ws.legacy_due:=0;
        end if;
      end if;
      if price>0 then
        price:=price*multiplier;
        if price<>p_quoted_price then raise exception 'Workshop price changed' using errcode='22023';end if;
        if balance_now<price then raise exception 'Insufficient personal balance' using errcode='23514';end if;
        wallet_result:=game_economy.apply_personal_wallet_bigint_v1(who,p_request,'debit',price,'gameplay');
        balance_now:=(wallet_result->>'balance')::bigint;
        amount:=price;
      end if;
      update game_economy.personal_workshops_v1 set levels=ws.levels,workshop_types=ws.workshop_types,settled_at=t,
        collected_at=ws.collected_at,accrued=units,legacy_due=ws.legacy_due where player=who;
      insert into game_economy.personal_workshop_receipts_v1 values(who,p_request,p_action,p_slot,p_expected,amount,p_quoted_price);
    end if;
  end if;
  select coalesce(balance,0) into super_now from game_economy.server_super_coin_wallet_v1 where player=who;
  select coalesce(sum(level),0) into levels_sum from unnest(ws.levels) level;
  return jsonb_build_object('enabled',true,'action',p_action,'request',p_request,'replayed',repeated,'amount',amount,
    'levels',ws.levels,'next_price',case when cardinality(ws.levels)<12 then game_economy.workshop_open_base_price_v1(cardinality(ws.levels)+1)*multiplier else 0 end,
    'upgrade_prices',(select coalesce(jsonb_agg(case when n<5 then game_economy.workshop_upgrade_base_price_v1(coalesce(ws.workshop_types[i],i::integer),n)*multiplier else 0 end order by i),'[]') from unnest(ws.levels) with ordinality as l(n,i)),
    'claimable',units/denominator,'daily_numerator',levels_sum*5800,'daily_denominator',60,
    'elapsed_seconds',least(86400,greatest(0,extract(epoch from (t-ws.collected_at))))::int,
    'price_multiplier',multiplier,'legacy_due',ws.legacy_due,'confirmed_taps',taps,'balance',balance_now::text,'super_balance',coalesce(super_now,0)::text);
end $function$;

notify pgrst,'reload schema';
commit;
