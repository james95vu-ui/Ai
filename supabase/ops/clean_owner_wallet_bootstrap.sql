begin;
create function public.game_bootstrap_clean_owner_wallet_v1()
returns jsonb language plpgsql security definer set search_path='' as $$
declare a uuid:=tycoon.private_build_actor(); enrolled jsonb;
begin
  perform public.game_assert_gameplay_allowed();
  if not exists(
    select 1 from auth.users u join game_reset_vault.owner_google_identities role on role.verified_email=lower(u.email)
     where u.id=a and u.email_confirmed_at is not null and not u.is_anonymous and u.deleted_at is null
       and (u.raw_app_meta_data->>'provider'='google' or (u.raw_app_meta_data->'providers')?'google')
  ) then
    return jsonb_build_object('enabled',false,'source','existing_non_pilot');
  end if;
  if not exists(select 1 from game_economy.personal_wallet_bigint_rollout where singleton and enabled and legacy_writers_fenced) then
    return jsonb_build_object('enabled',false,'error','pilot_disabled');
  end if;
  perform pg_advisory_xact_lock(hashtextextended(a::text,239857));
  insert into tycoon.wallets(player,coins,materials)
    select a,0,0 where not exists(select 1 from game_economy.personal_wallet_bigint where player=a)
    on conflict(player) do nothing;
  insert into game_economy.personal_wallet_bigint_ready_players(player) values(a) on conflict do nothing;
  enrolled:=game_economy.migrate_personal_wallet_bigint_v1(a);
  return jsonb_build_object('enabled',true,'balance',enrolled->'balance','source','server_wallet_bigint');
end $$;
revoke all on function public.game_bootstrap_clean_owner_wallet_v1() from public,anon,authenticated;
grant execute on function public.game_bootstrap_clean_owner_wallet_v1() to authenticated;
commit;
