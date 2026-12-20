-- Resolve a lost workshop response without replaying a purchase or collection.
-- Reserve any unresolved request under the same locks as the workshop purchase path.
begin;
create function public.game_personal_workshop_resolve_v1(p_request uuid)
returns text language plpgsql volatile security definer set search_path='' as $$
declare who uuid := (select auth.uid()); recorded_action text;
begin
  if who is null or coalesce(auth.jwt()->>'is_anonymous','false')='true'
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_request is null or p_request::text !~ '^........-....-4...-[89ab]...-............$' then
    raise exception 'Invalid workshop request' using errcode='22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(who::text,741));
  perform pg_advisory_xact_lock(hashtextextended(who::text,239857));
  select action into recorded_action from game_economy.personal_workshop_receipts_v1
    where player=who and request=p_request;
  if found then
    return case when recorded_action='cancelled' then 'cancelled' else 'confirmed' end;
  end if;
  -- The existing purchase and collection entry points reject receipts for another action.
  insert into game_economy.personal_workshop_receipts_v1(player,request,action,slot,expected,amount,quoted_price)
    values(who,p_request,'cancelled',0,0,0,0);
  return 'cancelled';
end $$;
revoke all on function public.game_personal_workshop_resolve_v1(uuid) from public,anon,authenticated,service_role;
grant execute on function public.game_personal_workshop_resolve_v1(uuid) to authenticated;
commit;
