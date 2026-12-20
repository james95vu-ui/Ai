begin;

-- Keep the login RPC used by shipped clients. Create only the signed-in player's
-- own wallet, and never turn client-authored cloud-save balances into money.
create or replace function public.game_bootstrap_clean_owner_wallet_v1()
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare
  actor uuid := tycoon.private_build_actor();
  enrolled jsonb;
  rollout_ready boolean;
begin
  perform public.game_assert_gameplay_allowed();
  if not exists (
    select 1 from auth.users u
     where u.id = actor and u.email_confirmed_at is not null
       and not u.is_anonymous and u.deleted_at is null
       and (u.raw_app_meta_data->>'provider' = 'google' or (u.raw_app_meta_data->'providers') ? 'google')
  ) then
    return jsonb_build_object('enabled',false,'error','verified_google_required');
  end if;
  select enabled and legacy_writers_fenced into rollout_ready
    from game_economy.personal_wallet_bigint_rollout where singleton for share;
  if rollout_ready is distinct from true then
    return jsonb_build_object('enabled',false,'error','wallet_rollout_disabled');
  end if;

  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  -- Snapshot existing server coins once; a player with no server coins starts at zero.
  if not exists (select 1 from game_economy.personal_wallet_bigint where player = actor) then
    insert into tycoon.wallets(player,coins,materials) values(actor,0,0) on conflict(player) do nothing;
  end if;
  insert into game_economy.personal_wallet_bigint_ready_players(player) values(actor) on conflict(player) do nothing;
  enrolled := game_economy.migrate_personal_wallet_bigint_v1(actor);
  insert into game_economy.server_super_coin_wallet_v1(player,balance) values(actor,0) on conflict(player) do nothing;
  return jsonb_build_object('enabled',true,'balance',enrolled->'balance','source','server_wallet_bigint');
end $$;

revoke all on function public.game_bootstrap_clean_owner_wallet_v1() from public, anon, authenticated;
grant execute on function public.game_bootstrap_clean_owner_wallet_v1() to authenticated;
commit;
