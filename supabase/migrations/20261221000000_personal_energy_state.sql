-- Server-owned energy for bigint-wallet players. Local save data is never imported.
begin;

create table game_economy.personal_energy_state (
  player uuid primary key references auth.users(id) on delete cascade,
  energy numeric(12,4) not null check (energy >= 0),
  refill_count integer not null default 0 check (refill_count >= 0),
  updated_at timestamptz not null default clock_timestamp()
);
alter table game_economy.personal_energy_state enable row level security;
revoke all on game_economy.personal_energy_state from public, anon, authenticated, service_role;

create table game_economy.personal_energy_refill_requests (
  player uuid not null references auth.users(id) on delete cascade,
  request_id uuid not null,
  price bigint not null check (price > 0),
  created_at timestamptz not null default clock_timestamp(),
  primary key (player, request_id)
);
alter table game_economy.personal_energy_refill_requests enable row level security;
revoke all on game_economy.personal_energy_refill_requests from public, anon, authenticated, service_role;

create function game_economy.personal_energy_capacity_v1(p_player uuid)
returns integer language sql stable security definer set search_path = '' as $$
  select 400 + 50 * (lvl - 1) + (lvl - 1) * (lvl - 2)
  from (select coalesce((select level::integer from game_economy.personal_energy_upgrades
    where player=p_player and upgrade_kind='energy'),1) as lvl) as q
$$;
revoke all on function game_economy.personal_energy_capacity_v1(uuid) from public, anon, authenticated, service_role;

create function game_economy.personal_energy_rate_v1(p_player uuid)
returns numeric language sql stable security definer set search_path = '' as $$
  select 1.5 + 0.25 * n + 0.005 * n * (n - 1)
  from (select coalesce((select level::integer from game_economy.personal_energy_upgrades
    where player=p_player and upgrade_kind='regen'),1) - 1 as n) as q
$$;
revoke all on function game_economy.personal_energy_rate_v1(uuid) from public, anon, authenticated, service_role;

create function game_economy.personal_energy_view_v1(p_player uuid)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare cap integer; rate numeric; state game_economy.personal_energy_state%rowtype; now_at timestamptz;
  refill_price bigint; missing numeric;
begin
  cap:=game_economy.personal_energy_capacity_v1(p_player);
  rate:=game_economy.personal_energy_rate_v1(p_player);
  now_at:=clock_timestamp();
  insert into game_economy.personal_energy_state(player,energy,refill_count,updated_at)
    values(p_player,400,0,now_at) on conflict(player) do nothing;
  select * into state from game_economy.personal_energy_state where player=p_player for update;
  state.energy:=least(cap,state.energy + greatest(0,least(28800,extract(epoch from (now_at-state.updated_at))) * rate));
  update game_economy.personal_energy_state set energy=state.energy,updated_at=now_at where player=p_player;
  missing:=greatest(0,ceil(cap-state.energy));
  -- New server profiles have no trusted local power level. Preserve the existing formula
  -- with its level-1 tap value (1) until power is also moved to server ownership.
  refill_price:=ceil(missing * 1 * 0.4 * (1 + least(state.refill_count,25) * 0.01));
  return jsonb_build_object('energy',state.energy,'capacity',cap,'rate',rate,'server_time',now_at,
    'refill_count',state.refill_count,'refill_price',refill_price);
end $$;
revoke all on function game_economy.personal_energy_view_v1(uuid) from public, anon, authenticated, service_role;

-- A bigint-wallet player cannot use the previous confirmed-tap RPC to bypass energy.
create function game_economy.fence_v2_tap_after_energy_activation_v1()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if coalesce(current_setting('game.personal_energy_v3',true),'off')<>'on'
    and exists(select 1 from game_economy.personal_wallet_bigint where player=new.player) then
    raise exception 'Server energy is active; use city_record_confirmed_tap_v3' using errcode='55000';
  end if;
  return new;
end $$;
revoke all on function game_economy.fence_v2_tap_after_energy_activation_v1() from public, anon, authenticated, service_role;
create trigger personal_tap_requires_energy_v3
before insert on game_economy.personal_tap_request_receipts
for each row execute function game_economy.fence_v2_tap_after_energy_activation_v1();

create function public.game_personal_energy_status_v1()
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare actor uuid:=(select auth.uid()); balance_now bigint; state jsonb;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated'); end if;
  state:=game_economy.personal_energy_view_v1(actor);
  return state || jsonb_build_object('enabled',true,'balance',balance_now,'source','server_energy');
end $$;
revoke all on function public.game_personal_energy_status_v1() from public, anon;
grant execute on function public.game_personal_energy_status_v1() to authenticated;

create function public.game_personal_energy_refill_v1(p_request uuid)
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare actor uuid:=(select auth.uid()); prior game_economy.personal_energy_refill_requests%rowtype;
  balance_now bigint; state jsonb; wallet_result jsonb; price bigint;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_request is null or substring(p_request::text from 15 for 1)<>'4'
    or substring(p_request::text from 20 for 1) not in ('8','9','a','b') then
    raise exception 'A random UUIDv4 request id is required' using errcode='22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select * into prior from game_economy.personal_energy_refill_requests where player=actor and request_id=p_request;
  if found then
    select balance into balance_now from game_economy.personal_wallet_bigint where player=actor;
    state:=game_economy.personal_energy_view_v1(actor);
    return state || jsonb_build_object('enabled',true,'replayed',true,'balance',balance_now,'price',prior.price);
  end if;
  if exists(select 1 from game_economy.personal_wallet_bigint_operations where player=actor and operation_key=p_request) then
    raise exception 'Request id already used for another action' using errcode='22023';
  end if;
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor for update;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated'); end if;
  state:=game_economy.personal_energy_view_v1(actor);
  price:=(state->>'refill_price')::bigint;
  if (state->>'energy')::numeric >= (state->>'capacity')::numeric or price<=0 then
    raise exception 'Energy is already full' using errcode='23514';
  end if;
  if balance_now<price then raise exception 'Insufficient server wallet balance' using errcode='23514'; end if;
  wallet_result:=game_economy.apply_personal_wallet_bigint_v1(actor,p_request,'debit',price,'gameplay');
  balance_now:=(wallet_result->>'balance')::bigint;
  update game_economy.personal_energy_state set energy=game_economy.personal_energy_capacity_v1(actor),
    refill_count=refill_count+1,updated_at=clock_timestamp() where player=actor;
  insert into game_economy.personal_energy_refill_requests(player,request_id,price) values(actor,p_request,price);
  state:=game_economy.personal_energy_view_v1(actor);
  return state || jsonb_build_object('enabled',true,'replayed',false,'balance',balance_now,'price',price,'source','server_energy');
end $$;
revoke all on function public.game_personal_energy_refill_v1(uuid) from public, anon;
grant execute on function public.game_personal_energy_refill_v1(uuid) to authenticated;

create function public.city_record_confirmed_tap_v3(p_city_id text,p_request uuid)
returns table(taps bigint,earned bigint,replayed boolean,wallet_path text,wallet_balance bigint,
  energy numeric,capacity integer,energy_rate numeric,server_time timestamptz,refill_count integer,refill_price bigint)
language plpgsql volatile security definer set search_path = '' as $$
declare actor uuid:=(select auth.uid()); tap_row record; energy_state game_economy.personal_energy_state%rowtype;
  cap integer; rate numeric; now_at timestamptz; current_balance bigint;
begin
  if actor is null then raise exception 'Sign-in required' using errcode='28000'; end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  perform set_config('game.personal_energy_v3','on',true);
  select * into tap_row from public.city_record_confirmed_tap_v2(p_city_id,p_request);
  perform set_config('game.personal_energy_v3','off',true);
  if tap_row.wallet_path<>'bigint' then raise exception 'Server energy requires bigint wallet mode' using errcode='55000'; end if;
  select balance into current_balance from game_economy.personal_wallet_bigint where player=actor;
  tap_row.wallet_balance:=current_balance;
  cap:=game_economy.personal_energy_capacity_v1(actor);
  rate:=game_economy.personal_energy_rate_v1(actor);
  now_at:=clock_timestamp();
  insert into game_economy.personal_energy_state(player,energy,refill_count,updated_at)
    values(actor,400,0,now_at) on conflict(player) do nothing;
  select * into energy_state from game_economy.personal_energy_state where player=actor for update;
  energy_state.energy:=least(cap,energy_state.energy + greatest(0,least(28800,extract(epoch from (now_at-energy_state.updated_at))) * rate));
  if not tap_row.replayed then
    if energy_state.energy<1 then raise exception 'Insufficient server energy' using errcode='23514'; end if;
    energy_state.energy:=energy_state.energy-1;
  end if;
  update game_economy.personal_energy_state set energy=energy_state.energy,updated_at=now_at where player=actor;
  taps:=tap_row.taps; earned:=tap_row.earned; replayed:=tap_row.replayed;
  wallet_path:=tap_row.wallet_path; wallet_balance:=tap_row.wallet_balance;
  energy:=energy_state.energy; capacity:=cap; energy_rate:=rate; server_time:=now_at;
  refill_count:=energy_state.refill_count;
  refill_price:=ceil(greatest(0,ceil(cap-energy_state.energy))*0.4*(1+least(energy_state.refill_count,25)*0.01));
  return next;
end $$;
revoke all on function public.city_record_confirmed_tap_v3(text,uuid) from public, anon;
grant execute on function public.city_record_confirmed_tap_v3(text,uuid) to authenticated;

commit;
