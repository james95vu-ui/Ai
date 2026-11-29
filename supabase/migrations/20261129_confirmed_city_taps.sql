
create or replace function public.city_record_confirmed_tap(p_city_id text)
returns table(taps bigint,earned bigint)
language plpgsql security definer set search_path = '' as $$
declare actor uuid := (select auth.uid());
begin
 perform public.game_assert_gameplay_allowed();
 if coalesce((auth.jwt()->>'is_anonymous')::boolean,false) then raise exception 'Требуется вход'; end if;
 perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
 perform 1 from public.city_members m join public.cities c on c.display_name=m.city
 where m.user_id=actor and c.id=p_city_id for update of m;
 if not found then raise exception 'Город аккаунта изменился. Обновите профиль'; end if;
 return query select t.taps,t.earned from public.tycoon_record_tap() t;
end $$;
revoke execute on function public.city_record_confirmed_tap(text) from public,anon;
grant execute on function public.city_record_confirmed_tap(text) to authenticated;
