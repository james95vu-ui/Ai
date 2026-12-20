-- Server-owned personal-coin cosmetics. No local-save ownership is imported.
begin;

alter table game_economy.personal_wallet_bigint_operations
  drop constraint personal_wallet_bigint_operations_source_check;
alter table game_economy.personal_wallet_bigint_operations
  add constraint personal_wallet_bigint_operations_source_check
  check (source in ('legacy_server_wallet','confirmed_tap','manager','gameplay','personal_transfer','cosmetic_purchase') or source like 'specialist:%');

create table game_economy.personal_coin_cosmetic_ownership_v1 (
  player uuid not null references auth.users(id) on delete cascade,
  cosmetic_id text not null check(cosmetic_id in ('night_grozny','dawn_argun','world_alpine_valley')),
  purchased_at timestamptz not null default clock_timestamp(),
  primary key(player,cosmetic_id)
);
alter table game_economy.personal_coin_cosmetic_ownership_v1 enable row level security;
revoke all on game_economy.personal_coin_cosmetic_ownership_v1 from public,anon,authenticated,service_role;

create table game_economy.personal_coin_cosmetic_equipment_v1 (
  player uuid not null references auth.users(id) on delete cascade,
  cosmetic_group text not null check(cosmetic_group='world'),
  cosmetic_id text not null check(cosmetic_id in ('daylight','night_grozny','dawn_argun','world_alpine_valley')),
  updated_at timestamptz not null default clock_timestamp(),
  primary key(player,cosmetic_group)
);
alter table game_economy.personal_coin_cosmetic_equipment_v1 enable row level security;
revoke all on game_economy.personal_coin_cosmetic_equipment_v1 from public,anon,authenticated,service_role;

create table game_economy.personal_coin_cosmetic_requests_v1 (
  player uuid not null references auth.users(id) on delete cascade,
  request_id uuid not null,
  action text not null check(action in ('purchase','equip')),
  cosmetic_id text not null check(cosmetic_id in ('daylight','night_grozny','dawn_argun','world_alpine_valley')),
  charged bigint not null default 0 check(charged>=0),
  created_at timestamptz not null default clock_timestamp(),
  primary key(player,request_id)
);
alter table game_economy.personal_coin_cosmetic_requests_v1 enable row level security;
revoke all on game_economy.personal_coin_cosmetic_requests_v1 from public,anon,authenticated,service_role;

create function game_economy.personal_coin_cosmetic_price_v1(p_item text)
returns integer language sql immutable strict set search_path='' as $$
  select case p_item
    when 'night_grozny' then 1000000
    when 'dawn_argun' then 850000
    when 'world_alpine_valley' then 700000
    else null end
$$;
revoke all on function game_economy.personal_coin_cosmetic_price_v1(text) from public,anon,authenticated,service_role;

create function game_economy.personal_coin_cosmetic_catalog_v1()
returns jsonb language sql immutable set search_path='' as $$
  select jsonb_build_array(
    jsonb_build_object('id','night_grozny','group','world','price',1000000),
    jsonb_build_object('id','dawn_argun','group','world','price',850000),
    jsonb_build_object('id','world_alpine_valley','group','world','price',700000)
  )
$$;
revoke all on function game_economy.personal_coin_cosmetic_catalog_v1() from public,anon,authenticated,service_role;

create function game_economy.personal_coin_cosmetic_state_v1(p_player uuid,p_balance bigint,p_request uuid,p_action text,p_item text,p_charged bigint,p_replayed boolean)
returns jsonb language sql stable security definer set search_path='' as $$
  select jsonb_build_object(
    'enabled',true,
    'balance',p_balance,
    'catalog',game_economy.personal_coin_cosmetic_catalog_v1(),
    'owned',coalesce((select jsonb_agg(cosmetic_id order by cosmetic_id) from game_economy.personal_coin_cosmetic_ownership_v1 where player=p_player),'[]'::jsonb),
    'equipped',jsonb_build_object('world',coalesce((select cosmetic_id from game_economy.personal_coin_cosmetic_equipment_v1 where player=p_player and cosmetic_group='world'),'daylight')),
    'request',p_request,'action',p_action,'item',p_item,'charged',p_charged,'replayed',p_replayed
  )
$$;
revoke all on function game_economy.personal_coin_cosmetic_state_v1(uuid,bigint,uuid,text,text,bigint,boolean) from public,anon,authenticated,service_role;

create function public.game_personal_coin_cosmetics_status_v1()
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare actor uuid:=(select auth.uid()); enabled_now boolean; balance_now bigint;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  select enabled into enabled_now from game_economy.personal_wallet_bigint_rollout where singleton;
  if not coalesce(enabled_now,false)
    or not exists(select 1 from game_economy.personal_wallet_bigint_ready_players where player=actor) then
    return jsonb_build_object('enabled',false,'error','server_wallet_not_enabled');
  end if;
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor;
  if balance_now is null then return jsonb_build_object('enabled',false,'error','server_wallet_not_enabled'); end if;
  return jsonb_build_object('enabled',true,'balance',balance_now,
    'catalog',game_economy.personal_coin_cosmetic_catalog_v1(),
    'owned',coalesce((select jsonb_agg(cosmetic_id order by cosmetic_id) from game_economy.personal_coin_cosmetic_ownership_v1 where player=actor),'[]'::jsonb),
    'equipped',jsonb_build_object('world',coalesce((select cosmetic_id from game_economy.personal_coin_cosmetic_equipment_v1 where player=actor and cosmetic_group='world'),'daylight')));
end $$;

create function public.game_personal_coin_cosmetic_action_v1(p_action text,p_item text,p_request uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=(select auth.uid()); enabled_now boolean; balance_now bigint; next_balance bigint;
  price_now integer; charged_now bigint:=0; prior game_economy.personal_coin_cosmetic_requests_v1%rowtype; operation_id uuid;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_action is null or p_action not in ('purchase','equip') or p_item is null or p_request is null then
    raise exception 'Invalid cosmetic action' using errcode='22023';
  end if;
  price_now:=game_economy.personal_coin_cosmetic_price_v1(p_item);
  if p_item<>'daylight' and price_now is null then raise exception 'Cosmetic unavailable' using errcode='22023'; end if;
  if p_action='purchase' and (p_item='daylight' or price_now is null) then
    raise exception 'Cosmetic cannot be purchased with personal coins' using errcode='22023';
  end if;
  select enabled into enabled_now from game_economy.personal_wallet_bigint_rollout where singleton;
  if not coalesce(enabled_now,false)
    or not exists(select 1 from game_economy.personal_wallet_bigint_ready_players where player=actor) then
    return jsonb_build_object('enabled',false,'error','server_wallet_not_enabled');
  end if;

  -- Use the same per-account lock as migration, transfers and every bigint wallet writer.
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor for update;
  if balance_now is null then return jsonb_build_object('enabled',false,'error','server_wallet_not_enabled'); end if;
  select * into prior from game_economy.personal_coin_cosmetic_requests_v1 where player=actor and request_id=p_request;
  if found then
    if prior.action<>p_action or prior.cosmetic_id<>p_item then
      raise exception 'Request id already used for another cosmetic action' using errcode='22023';
    end if;
    return game_economy.personal_coin_cosmetic_state_v1(actor,balance_now,p_request,p_action,p_item,prior.charged,true);
  end if;

  if p_action='purchase' then
    if not exists(select 1 from game_economy.personal_coin_cosmetic_ownership_v1 where player=actor and cosmetic_id=p_item) then
      if balance_now<price_now then raise exception 'Insufficient server wallet balance' using errcode='23514'; end if;
      next_balance:=balance_now-price_now;
      update game_economy.personal_wallet_bigint set balance=next_balance where player=actor;
      insert into game_economy.personal_coin_cosmetic_ownership_v1(player,cosmetic_id) values(actor,p_item);
      operation_id:=md5('personal-cosmetic-purchase:'||actor::text||':'||p_request::text)::uuid;
      insert into game_economy.personal_wallet_bigint_operations(player,operation_key,operation_kind,amount,balance_after,source,
        base_amount,reward_rank_index,reward_multiplier,reward_category)
        values(actor,operation_id,'debit',price_now,next_balance,'cosmetic_purchase',price_now,null,null,null);
      balance_now:=next_balance;
      charged_now:=price_now;
    end if;
    insert into game_economy.personal_coin_cosmetic_equipment_v1(player,cosmetic_group,cosmetic_id)
      values(actor,'world',p_item) on conflict(player,cosmetic_group) do update set cosmetic_id=excluded.cosmetic_id,updated_at=clock_timestamp();
  else
    if p_item<>'daylight' and not exists(select 1 from game_economy.personal_coin_cosmetic_ownership_v1 where player=actor and cosmetic_id=p_item) then
      raise exception 'Cosmetic not owned by this account' using errcode='42501';
    end if;
    insert into game_economy.personal_coin_cosmetic_equipment_v1(player,cosmetic_group,cosmetic_id)
      values(actor,'world',p_item) on conflict(player,cosmetic_group) do update set cosmetic_id=excluded.cosmetic_id,updated_at=clock_timestamp();
  end if;
  insert into game_economy.personal_coin_cosmetic_requests_v1(player,request_id,action,cosmetic_id,charged)
    values(actor,p_request,p_action,p_item,charged_now);
  return game_economy.personal_coin_cosmetic_state_v1(actor,balance_now,p_request,p_action,p_item,charged_now,false);
end $$;

revoke all on function public.game_personal_coin_cosmetics_status_v1() from public,anon;
revoke all on function public.game_personal_coin_cosmetic_action_v1(text,text,uuid) from public,anon;
grant execute on function public.game_personal_coin_cosmetics_status_v1() to authenticated;
grant execute on function public.game_personal_coin_cosmetic_action_v1(text,text,uuid) to authenticated;
commit;
