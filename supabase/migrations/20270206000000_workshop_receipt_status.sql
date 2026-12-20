-- Inspect a workshop receipt without paying for or replaying anything.
begin;
create function public.game_personal_workshop_receipt_status_v1(p_request uuid)
returns boolean language plpgsql stable security definer set search_path='' as $$
declare who uuid := (select auth.uid());
begin
  if who is null or coalesce(auth.jwt()->>'is_anonymous','false')='true'
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  return exists(
    select 1 from game_economy.personal_workshop_receipts_v1 where player=who and request=p_request
  );
end $$;
revoke all on function public.game_personal_workshop_receipt_status_v1(uuid) from public,anon,authenticated,service_role;
grant execute on function public.game_personal_workshop_receipt_status_v1(uuid) to authenticated;
commit;
