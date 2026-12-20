-- Read-only opt-in bridge from the existing server wallet to the game client.
-- This migration never imports local saves and never credits tap scores.
begin;

create schema if not exists game_economy;
revoke all on schema game_economy from public, anon, authenticated;

create table game_economy.personal_wallet_operations (
  id bigint generated always as identity primary key,
  player uuid not null references auth.users(id) on delete cascade,
  operation_key uuid not null,
  operation_kind text not null check (operation_kind in ('opening_snapshot', 'credit', 'debit')),
  amount bigint not null check (amount > 0),
  balance_after bigint not null check (balance_after >= 0),
  source text not null check (source in ('existing_wallet', 'confirmed_tap', 'manager', 'gameplay') or source like 'specialist:%'),
  created_at timestamptz not null default clock_timestamp(),
  unique (player, operation_key)
);
alter table game_economy.personal_wallet_operations enable row level security;
revoke all on game_economy.personal_wallet_operations from public, anon, authenticated;

create table game_economy.personal_wallet_rollout (
  singleton boolean primary key default true check (singleton),
  enabled boolean not null default false
);
insert into game_economy.personal_wallet_rollout(singleton, enabled) values(true, false);
alter table game_economy.personal_wallet_rollout enable row level security;
revoke all on game_economy.personal_wallet_rollout from public, anon, authenticated;

create function public.game_personal_wallet_v1()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare actor uuid := (select auth.uid());
  enabled_now boolean;
  balance_now bigint;
  thresholds bigint[] := array[0,5000,25000,100000,1000000,2000000,10000000,50000000,100000000,1000000000,18000000000];
  rank_index integer := 0;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean, false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider' = 'google', false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google', false)) then
    raise exception 'Google authentication required' using errcode = '28000';
  end if;

  select enabled into enabled_now from game_economy.personal_wallet_rollout where singleton;
  if not coalesce(enabled_now, false) then
    return jsonb_build_object('enabled',false,'error','server_wallet_not_enabled');
  end if;

  if to_regclass('tycoon.wallets') is null then
    return jsonb_build_object('enabled',false,'error','server_wallet_unavailable');
  end if;
  if not exists (
    select 1 from pg_attribute
    where attrelid = to_regclass('tycoon.wallets') and attname='player' and not attisdropped and atttypid='uuid'::regtype
  ) or not exists (
    select 1 from pg_attribute
    where attrelid = to_regclass('tycoon.wallets') and attname='coins' and not attisdropped and atttypid='integer'::regtype
  ) then
    return jsonb_build_object('enabled',false,'error','server_wallet_schema_unsupported');
  end if;

  execute 'select coins::bigint from tycoon.wallets where player = $1' into balance_now using actor;
  if balance_now is null then
    return jsonb_build_object('enabled',true,'balance',0,'rank_index',0,'rank_cap',1,'source','server_wallet');
  end if;
  for candidate_rank in 0..10 loop
    if balance_now >= thresholds[candidate_rank + 1] then
      rank_index := candidate_rank;
    end if;
  end loop;
  return jsonb_build_object('enabled',true,'balance',balance_now,'rank_index',rank_index,
    'rank_cap',rank_index + 1,'source','server_wallet');
end $$;

create function public.game_purchase_specialist_v1(p_request uuid, p_specialist integer, p_upgrade boolean)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare actor uuid := (select auth.uid()); enabled_now boolean;
  balance_now bigint; current_level integer; purchased_count integer; candidate_rank integer;
  next_level integer; rank_cap integer := 1; rank_index integer := 0;
  thresholds bigint[] := array[0,5000,25000,100000,1000000,2000000,10000000,50000000,100000000,1000000000,18000000000];
  delta bigint; price bigint; base_price bigint; curve_weight numeric;
  existing game_economy.personal_wallet_operations%rowtype;
  result jsonb;
  purchase_source text;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean, false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider' = 'google', false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google', false)) then
    raise exception 'Google authentication required' using errcode = '28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_request is null or p_specialist is null or p_specialist not between 0 and 39 then
    raise exception 'Invalid purchase request' using errcode = '22023';
  end if;
  select enabled into enabled_now from game_economy.personal_wallet_rollout where singleton;
  if not coalesce(enabled_now, false) then
    return jsonb_build_object('enabled',false,'error','server_wallet_not_enabled');
  end if;

  purchase_source := 'specialist:' || case when p_upgrade then 'upgrade:' else 'hire:' end || p_specialist::text;
  perform pg_advisory_xact_lock(hashtextextended(actor::text, 741));
  select * into existing from game_economy.personal_wallet_operations
    where player=actor and operation_key=p_request;
  if found then
    if existing.source <> purchase_source then
      raise exception 'Request id already used for another action' using errcode = '22023';
    end if;
    select coins into balance_now from tycoon.wallets where player=actor;
    select level into current_level from tycoon.private_build_specialists where player=actor and specialist=p_specialist;
    return jsonb_build_object('enabled',true,'replayed',true,'balance',coalesce(balance_now,0),'level',current_level);
  end if;

  if to_regclass('tycoon.wallets') is null or to_regclass('tycoon.private_build_specialists') is null then
    return jsonb_build_object('enabled',false,'error','server_economy_schema_unavailable');
  end if;
  select coins into balance_now from tycoon.wallets where player=actor for update;
  if not found then balance_now := 0; end if;
  for current_level in 0..10 loop
    if balance_now >= thresholds[current_level+1] then rank_index := current_level; end if;
  end loop;
  rank_cap := rank_index + 1;

  select level into current_level from tycoon.private_build_specialists
    where player=actor and specialist=p_specialist for update;
  if not found then current_level := 0; end if;
  if p_upgrade <> (current_level > 0) then
    raise exception 'Specialist action does not match current ownership' using errcode='22023';
  end if;
  if exists(select 1 from tycoon.private_build_orders where worker=actor and specialist=p_specialist and status='active') then
    raise exception 'Specialist is busy';
  end if;
  select count(*) into purchased_count from tycoon.private_build_specialists where player=actor;
  next_level := current_level + 1;
  if next_level > rank_cap then raise exception 'Current wallet rank does not allow this level'; end if;

  if current_level = 0 then
    if purchased_count = 0 then price := 0;
    else
      base_price := 3600 * (5 * 1);
      price := round(base_price * (1 + 0.12 * purchased_count + 0.008 * purchased_count * (purchased_count - 1)));
    end if;
  else
    delta := (5 * next_level + ((next_level - 1) / 10) * ((next_level - 1) / 10 + 1) * 5 / 2 + ((next_level - 1) % 10) * (((next_level - 1) / 10) + 1) - (next_level - 1))
      - (5 * current_level + ((current_level - 1) / 10) * ((current_level - 1) / 10 + 1) * 5 / 2 + ((current_level - 1) % 10) * (((current_level - 1) / 10) + 1) - (current_level - 1));
    base_price := round(3600 * delta * (1 + 0.12 * (current_level - 1) + 0.008 * (current_level - 1) * (current_level - 2)));
    curve_weight := case mod(p_specialist + p_specialist / 4,4)
      when 0 then 0.83 + current_level * 0.029
      when 1 then 0.93 + current_level * 0.010
      when 2 then 1.16 - least(current_level,22) * 0.014
      else 1.04 + current_level * 0.005 end;
    price := greatest(1,round(base_price * curve_weight));
  end if;
  if balance_now < price then raise exception 'Insufficient server wallet balance'; end if;
  if price > 0 then
    update tycoon.wallets set coins=coins-price::integer where player=actor and coins>=price;
    if not found then raise exception 'Insufficient server wallet balance'; end if;
  end if;
  insert into tycoon.private_build_specialists(player,specialist,level)
    values(actor,p_specialist,next_level)
    on conflict(player,specialist) do update set level=excluded.level;
  select coins into balance_now from tycoon.wallets where player=actor;
  insert into game_economy.personal_wallet_operations(player,operation_key,operation_kind,amount,balance_after,source)
    values(actor,p_request,'debit',
      greatest(price,1),balance_now,purchase_source);
  result := jsonb_build_object('enabled',true,'replayed',false,'balance',balance_now,'level',next_level,'price',price,'rank_cap',rank_cap);
  return result;
end $$;

revoke all on function public.game_personal_wallet_v1() from public, anon;
grant execute on function public.game_personal_wallet_v1() to authenticated;
revoke all on function public.game_purchase_specialist_v1(uuid,integer,boolean) from public, anon;
grant execute on function public.game_purchase_specialist_v1(uuid,integer,boolean) to authenticated;

commit;
