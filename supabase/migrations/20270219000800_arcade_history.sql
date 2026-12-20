-- Private scores from closed UTC arcade weeks, including weeks without play.
begin;

create function public.game_arcade_history_v1(p_weeks integer default 4)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare
  actor uuid:=tycoon.private_build_actor();
  current_week timestamptz:=date_trunc('week',now(),'UTC');
  week_count integer:=greatest(1,least(8,coalesce(p_weeks,4)));
  history jsonb;
begin
  with weeks as (
    select current_week - (w.n * interval '168 hours') as starts_at
    from generate_series(1,week_count) as w(n)
  ), results as (
    select w.starts_at,
      coalesce(sum(b.score),0) as total_score,
      count(b.score) as played_count,
      coalesce(max(b.score) filter (where b.game='snow_pairs'),0) as snow_pairs,
      coalesce(max(b.score) filter (where b.game='mountain_route'),0) as mountain_route,
      coalesce(max(b.score) filter (where b.game='ice_lights'),0) as ice_lights
    from weeks w
    left join game_economy.arcade_weekly_best_v1 b
      on b.week_start=w.starts_at and b.player=actor
    group by w.starts_at
  )
  select jsonb_build_object('weeks',jsonb_agg(jsonb_build_object(
    'week_start',starts_at,
    'week_ends_at',starts_at+interval '168 hours',
    'total_score',total_score,
    'played_count',played_count,
    'scores',jsonb_build_object(
      'snow_pairs',snow_pairs,'mountain_route',mountain_route,'ice_lights',ice_lights)
  ) order by starts_at desc)) into history from results;
  return history;
end $$;

revoke all on function public.game_arcade_history_v1(integer) from public,anon,authenticated,service_role;
grant execute on function public.game_arcade_history_v1(integer) to authenticated;

commit;
