begin;

-- Personal positions use server-confirmed lifetime taps, not spendable balances.
create function public.game_player_city_ranking_v1(p_city text default null, p_limit integer default 20)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  actor uuid := (select auth.uid());
  city_filter text := nullif(btrim(p_city),'');
  row_limit integer := least(greatest(coalesce(p_limit,20),1),50);
begin
  if actor is null or not exists (
    select 1 from auth.users u where u.id=actor
      and u.email_confirmed_at is not null and not coalesce(u.is_anonymous,true)
  ) then raise exception 'Sign in required' using errcode='28000'; end if;

  if city_filter is not null and not exists (
    select 1 from public.cities c where c.display_name=city_filter
  ) then raise exception 'Unknown city' using errcode='22023'; end if;

  return (
    with ranked as (
      select s.player, p.nickname, m.city, s.taps,
        rank() over (order by s.taps desc) as rank
      from tycoon.tap_scores s
      join auth.users u on u.id=s.player
      join public.game_player_profiles p on p.player=s.player
      join public.city_members m on m.user_id=s.player
      join public.cities c on c.display_name=m.city
      where s.taps>0 and u.email_confirmed_at is not null and not coalesce(u.is_anonymous,true)
        and nullif(btrim(p.nickname),'') is not null
        and (city_filter is null or m.city=city_filter)
    ), top_rows as (
      select rank,nickname,city,taps from ranked
      order by rank,lower(nickname),player limit row_limit
    )
    select jsonb_build_object(
      'rows',coalesce((select jsonb_agg(to_jsonb(t) order by t.rank,lower(t.nickname)) from top_rows t),'[]'::jsonb),
      'me',(select jsonb_build_object('rank',r.rank,'taps',r.taps) from ranked r where r.player=actor)
    )
  );
end;
$$;

revoke all on function public.game_player_city_ranking_v1(text,integer) from public,anon,authenticated,service_role;
grant execute on function public.game_player_city_ranking_v1(text,integer) to authenticated;

commit;
