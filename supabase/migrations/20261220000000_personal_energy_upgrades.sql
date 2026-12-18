-- Server-owned energy capacity and regeneration upgrades for bigint-wallet players.
-- Levels and prices follow godot/economy.gd; no local balance or level is imported.
begin;

create table game_economy.personal_energy_upgrades (
  player uuid not null references auth.users(id) on delete cascade,
  upgrade_kind text not null check (upgrade_kind in ('energy','regen')),
  level smallint not null check (level between 1 and 30),
  updated_at timestamptz not null default clock_timestamp(),
  primary key (player, upgrade_kind)
);
alter table game_economy.personal_energy_upgrades enable row level security;
revoke all on game_economy.personal_energy_upgrades from public, anon, authenticated, service_role;

create table game_economy.personal_energy_upgrade_requests (
  player uuid not null references auth.users(id) on delete cascade,
  request_id uuid not null,
  upgrade_kind text not null check (upgrade_kind in ('energy','regen')),
  price bigint not null check (price > 0),
  level_after smallint not null check (level_after between 2 and 30),
  balance_after bigint not null check (balance_after >= 0),
  created_at timestamptz not null default clock_timestamp(),
  primary key (player, request_id)
);
alter table game_economy.personal_energy_upgrade_requests enable row level security;
revoke all on game_economy.personal_energy_upgrade_requests from public, anon, authenticated, service_role;

create function game_economy.personal_energy_upgrade_levels_v1(p_player uuid)
returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'energy', coalesce((select level from game_economy.personal_energy_upgrades where player=p_player and upgrade_kind='energy'),1),
    'regen', coalesce((select level from game_economy.personal_energy_upgrades where player=p_player and upgrade_kind='regen'),1)
  )
$$;
revoke all on function game_economy.personal_energy_upgrade_levels_v1(uuid) from public, anon, authenticated, service_role;

create function public.game_personal_energy_upgrade_status_v1()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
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
  return jsonb_build_object('enabled',true,'balance',balance_now,
    'levels',game_economy.personal_energy_upgrade_levels_v1(actor),'source','server_wallet_bigint');
end $$;
revoke all on function public.game_personal_energy_upgrade_status_v1() from public, anon;
grant execute on function public.game_personal_energy_upgrade_status_v1() to authenticated;

create function public.game_purchase_personal_energy_upgrade_v1(p_request uuid,p_upgrade text)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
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
    or p_upgrade not in ('energy','regen') then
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
    return jsonb_build_object('enabled',true,'replayed',true,'balance',balance_now,
      'upgrade',p_upgrade,'level',(levels->>p_upgrade)::integer,'price',prior.price,'levels',levels);
  end if;
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor for update;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated'); end if;
  current_level:=coalesce((select level from game_economy.personal_energy_upgrades where player=actor and upgrade_kind=p_upgrade),1);
  next_level:=current_level+1;
  if next_level>30 then raise exception 'Personal upgrade is already at its maximum level' using errcode='22023'; end if;
  base_price:=case p_upgrade when 'energy' then 1200 else 900 end;
  price:=round(base_price::numeric*(1+0.12*(current_level-1)+0.008*(current_level-1)*(current_level-2)))::bigint;
  if balance_now<price then raise exception 'Insufficient server wallet balance' using errcode='23514'; end if;
  wallet_result:=game_economy.apply_personal_wallet_bigint_v1(actor,p_request,'debit',price,'gameplay');
  balance_now:=(wallet_result->>'balance')::bigint;
  insert into game_economy.personal_energy_upgrades(player,upgrade_kind,level,updated_at)
    values(actor,p_upgrade,next_level,clock_timestamp())
    on conflict(player,upgrade_kind) do update set level=excluded.level,updated_at=excluded.updated_at;
  insert into game_economy.personal_energy_upgrade_requests(player,request_id,upgrade_kind,price,level_after,balance_after)
    values(actor,p_request,p_upgrade,price,next_level,balance_now);
  levels:=game_economy.personal_energy_upgrade_levels_v1(actor);
  return jsonb_build_object('enabled',true,'replayed',false,'balance',balance_now,
    'upgrade',p_upgrade,'level',next_level,'price',price,'levels',levels,'source','server_wallet_bigint');
end $$;
revoke all on function public.game_purchase_personal_energy_upgrade_v1(uuid,text) from public, anon;
grant execute on function public.game_purchase_personal_energy_upgrade_v1(uuid,text) to authenticated;

commit;
