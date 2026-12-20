-- Legacy compatibility for APK 0.9.1 before the authoritative wallet rolls out.
-- No balance or save is read or changed. Never use this path once the ledger exists.
begin;

create function public.game_personal_manager_income_status_v1()
returns jsonb language plpgsql stable security invoker set search_path = '' as $$
declare claims jsonb := (select auth.jwt());
begin
  if (select auth.uid()) is null
    or coalesce(claims->>'is_anonymous', 'false') <> 'false'
    or not (coalesce(claims->'app_metadata'->>'provider' = 'google', false)
      or coalesce((claims->'app_metadata'->'providers') ? 'google', false)) then
    raise exception 'Google authentication required' using errcode = '28000';
  end if;
  if exists (
    select 1 from pg_catalog.pg_class c
    join pg_catalog.pg_namespace n on n.oid = c.relnamespace
    where n.nspname = 'game_economy' and c.relname = 'personal_wallet_bigint'
  ) then
    raise exception 'Authoritative wallet status not installed' using errcode = '55000';
  end if;
  return jsonb_build_object('enabled', false, 'source', 'legacy_save');
end $$;

revoke all on function public.game_personal_manager_income_status_v1() from public, anon, authenticated;
grant execute on function public.game_personal_manager_income_status_v1() to authenticated;
notify pgrst, 'reload schema';

commit;
