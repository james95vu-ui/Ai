-- Per-account bigint wallet bridge. The legacy integer wallet remains untouched.
-- No account is moved automatically; legacy writers are fenced per migrated player.
begin;

create table game_economy.personal_wallet_bigint (
  player uuid primary key references auth.users(id) on delete cascade,
  balance bigint not null check (balance >= 0),
  imported_legacy_coins integer not null,
  imported_at timestamptz not null default clock_timestamp()
);
alter table game_economy.personal_wallet_bigint enable row level security;
revoke all on game_economy.personal_wallet_bigint from public, anon, authenticated;

create table game_economy.personal_wallet_bigint_operations (
  id bigint generated always as identity primary key,
  player uuid not null references auth.users(id) on delete cascade,
  operation_key uuid not null,
  operation_kind text not null check (operation_kind in ('opening_snapshot','credit','debit')),
  amount bigint not null check (amount >= 0),
  balance_after bigint not null check (balance_after >= 0),
  source text not null check (source in ('legacy_server_wallet','confirmed_tap','manager','gameplay') or source like 'specialist:%'),
  created_at timestamptz not null default clock_timestamp(),
  unique (player, operation_key)
);
alter table game_economy.personal_wallet_bigint_operations enable row level security;
revoke all on game_economy.personal_wallet_bigint_operations from public, anon, authenticated;

create table game_economy.personal_wallet_bigint_rollout (
  singleton boolean primary key default true check (singleton),
  enabled boolean not null default false,
  legacy_writers_fenced boolean not null default false,
  check (not enabled or legacy_writers_fenced)
);
insert into game_economy.personal_wallet_bigint_rollout(singleton, enabled, legacy_writers_fenced) values (true, false, false);
alter table game_economy.personal_wallet_bigint_rollout enable row level security;
revoke all on game_economy.personal_wallet_bigint_rollout from public, anon, authenticated;

-- An operator-only allowlist records that this player's sources/sinks and
-- client path have been prepared for the per-account cutover.
create table game_economy.personal_wallet_bigint_ready_players (
  player uuid primary key references auth.users(id) on delete cascade,
  approved_at timestamptz not null default clock_timestamp()
);
alter table game_economy.personal_wallet_bigint_ready_players enable row level security;
revoke all on game_economy.personal_wallet_bigint_ready_players from public, anon, authenticated, service_role;

do $$
begin
  if to_regclass('tycoon.wallets') is null
     or not exists (select 1 from pg_attribute where attrelid=to_regclass('tycoon.wallets') and attname='player' and not attisdropped and atttypid='uuid'::regtype)
     or not exists (select 1 from pg_attribute where attrelid=to_regclass('tycoon.wallets') and attname='coins' and not attisdropped and atttypid='integer'::regtype) then
    raise exception 'Unsupported legacy wallet schema; bigint bridge was not imported' using errcode='55000';
  end if;
end $$;

create function game_economy.fence_migrated_legacy_wallet_v1()
returns trigger language plpgsql security definer set search_path = '' as $$
declare wallet_player uuid;
begin
  -- Lock all affected player keys in a stable order. The migration RPC takes
  -- the same advisory lock before reading the legacy balance. Old updates that
  -- win first commit before the snapshot; later writes observe the marker and fail.
  for wallet_player in
    select distinct player_id
    from unnest(array[case when tg_op <> 'INSERT' then old.player end,
                      case when tg_op <> 'DELETE' then new.player end]) as affected(player_id)
    where player_id is not null
    order by player_id
  loop
    perform pg_advisory_xact_lock(hashtextextended(wallet_player::text, 239857));
  end loop;

  if exists (
    select 1 from game_economy.personal_wallet_bigint
    where player in (case when tg_op <> 'INSERT' then old.player end,
                     case when tg_op <> 'DELETE' then new.player end)
  ) then
    raise exception 'Legacy wallet is fenced for this player; use the bigint wallet ledger'
      using errcode = '55000';
  end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end $$;

create trigger fence_migrated_legacy_wallet_v1
before insert or update or delete on tycoon.wallets
for each row execute function game_economy.fence_migrated_legacy_wallet_v1();

grant usage on schema game_economy to service_role;

-- Atomically snapshots one operator-approved account. This is deliberately
-- not called in the migration itself, so no live account switches by default.
create function game_economy.migrate_personal_wallet_bigint_v1(p_player uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare balance_now bigint; existing_balance bigint; operation_key uuid;
begin
  if p_player is null then raise exception 'Player is required' using errcode='22023'; end if;
  perform pg_advisory_xact_lock(hashtextextended(p_player::text, 239857));
  select balance into existing_balance from game_economy.personal_wallet_bigint where player=p_player;
  if found then
    return jsonb_build_object('migrated',false,'already_migrated',true,'balance',existing_balance);
  end if;
  if not exists (select 1 from game_economy.personal_wallet_bigint_ready_players where player=p_player) then
    raise exception 'Bigint sources and client path are not approved for this player' using errcode='55000';
  end if;
  select coins::bigint into balance_now from tycoon.wallets where player=p_player;
  if not found then raise exception 'Legacy wallet not found' using errcode='P0002'; end if;

  operation_key := md5('personal-wallet-bigint-opening:' || p_player::text)::uuid;
  insert into game_economy.personal_wallet_bigint(player,balance,imported_legacy_coins)
    values(p_player,balance_now,balance_now::integer);
  insert into game_economy.personal_wallet_bigint_operations(player,operation_key,operation_kind,amount,balance_after,source)
    values(p_player,operation_key,'opening_snapshot',balance_now,balance_now,'legacy_server_wallet');
  return jsonb_build_object('migrated',true,'already_migrated',false,'balance',balance_now);
end $$;

-- Sole write path for migrated balances. Idempotency and ledger/balance mutation
-- share a transaction and the same per-player lock as migration and legacy fence.
create function game_economy.apply_personal_wallet_bigint_v1(
  p_player uuid, p_request uuid, p_kind text, p_amount bigint, p_source text
) returns jsonb language plpgsql security definer set search_path = '' as $$
declare balance_now bigint; next_balance bigint; prior game_economy.personal_wallet_bigint_operations%rowtype;
begin
  if p_player is null or p_request is null or p_kind not in ('credit','debit') or p_amount is null or p_amount <= 0 or p_source is null
     or p_source not in ('confirmed_tap','manager','gameplay') and p_source not like 'specialist:%' then
    raise exception 'Invalid bigint wallet operation' using errcode='22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(p_player::text, 239857));
  select * into prior from game_economy.personal_wallet_bigint_operations
    where player=p_player and operation_key=p_request;
  if found then
    if prior.operation_kind <> p_kind or prior.amount <> p_amount or prior.source <> p_source then
      raise exception 'Request id already used for another wallet operation' using errcode='22023';
    end if;
    return jsonb_build_object('applied',false,'replayed',true,'balance',prior.balance_after);
  end if;
  select balance into balance_now from game_economy.personal_wallet_bigint where player=p_player for update;
  if not found then raise exception 'Bigint wallet not migrated' using errcode='55000'; end if;
  next_balance := case when p_kind='credit' then balance_now+p_amount else balance_now-p_amount end;
  if next_balance < 0 then raise exception 'Insufficient bigint wallet balance' using errcode='23514'; end if;
  update game_economy.personal_wallet_bigint set balance=next_balance where player=p_player;
  insert into game_economy.personal_wallet_bigint_operations(player,operation_key,operation_kind,amount,balance_after,source)
    values(p_player,p_request,p_kind,p_amount,next_balance,p_source);
  return jsonb_build_object('applied',true,'replayed',false,'balance',next_balance);
end $$;

revoke all on function game_economy.migrate_personal_wallet_bigint_v1(uuid) from public, anon, authenticated;
revoke all on function game_economy.apply_personal_wallet_bigint_v1(uuid,uuid,text,bigint,text) from public, anon, authenticated;
grant execute on function game_economy.migrate_personal_wallet_bigint_v1(uuid) to service_role;
grant execute on function game_economy.apply_personal_wallet_bigint_v1(uuid,uuid,text,bigint,text) to service_role;

create function public.game_personal_wallet_bigint_v1()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare actor uuid := (select auth.uid()); enabled_now boolean; balance_now bigint;
  thresholds bigint[] := array[0,5000,25000,100000,1000000,2000000,10000000,50000000,100000000,1000000000,18000000000];
  rank_index integer := 0; candidate_rank integer;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean, false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider' = 'google', false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google', false)) then
    raise exception 'Google authentication required' using errcode = '28000';
  end if;
  select enabled into enabled_now from game_economy.personal_wallet_bigint_rollout where singleton;
  if not coalesce(enabled_now, false) then
    return jsonb_build_object('enabled',false,'error','bigint_wallet_not_enabled');
  end if;
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor;
  if balance_now is null then balance_now := 0; end if;
  for candidate_rank in 0..10 loop
    if balance_now >= thresholds[candidate_rank+1] then rank_index := candidate_rank; end if;
  end loop;
  return jsonb_build_object('enabled',true,'balance',balance_now,'rank_index',rank_index,
    'rank_cap',rank_index+1,'source','server_wallet_bigint');
end $$;

revoke all on function public.game_personal_wallet_bigint_v1() from public, anon;
grant execute on function public.game_personal_wallet_bigint_v1() to authenticated;

commit;
