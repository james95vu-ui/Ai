-- Fast signup may leave the portrait undecided. An explicit selection still
-- uses the existing authenticated setter and its full validation.
create or replace function public.game_finish_registration(p_nickname text,p_avatar_id text,p_city_id text)
returns text language plpgsql security definer set search_path = '' as $$
begin
  perform public.game_assert_gameplay_allowed();
  perform public.game_set_nickname(p_nickname);
  if p_avatar_id is not null then
    perform public.game_set_avatar(p_avatar_id);
  end if;
  return public.city_join(p_city_id);
end $$;

revoke execute on function public.game_finish_registration(text,text,text) from public,anon;
grant execute on function public.game_finish_registration(text,text,text) to authenticated;
