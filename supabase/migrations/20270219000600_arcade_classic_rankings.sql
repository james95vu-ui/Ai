-- Legacy minigames use separate read-only rankings, not the new puzzle scores.
begin;

create function public.game_arcade_classic_ranking_v1(p_game text,p_limit integer default 20)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare
  actor uuid:=tycoon.private_build_actor();
  current_week timestamptz:=date_trunc('week',now(),'UTC');
  period_end timestamptz:=current_week+interval '168 hours';
  row_limit integer:=greatest(1,least(50,coalesce(p_limit,20)));
  board jsonb;
begin
  if p_game is null or p_game not in ('coin_hunter','tower_guard') then
    raise exception 'arcade_invalid_game' using errcode='22023';
  end if;
  with catch_days as (
    select r.player,(r.finished_at at time zone 'UTC')::date as utc_day,min(r.finished_at) as first_catch
    from game_economy.personal_coin_hunter_runs_v1 r
    where p_game='coin_hunter' and r.status='qualified' and r.coin_caught and r.completion_day is not null
      and r.finished_at>=current_week and r.finished_at<period_end
    group by r.player,(r.finished_at at time zone 'UTC')::date
  ), guard_bests as (
    select distinct on (r.player) r.player,r.shards_destroyed as score,r.finished_at as achieved_at
    from game_economy.personal_tower_guard_runs_v1 r
    where p_game='tower_guard' and r.status='qualified'
      and r.finished_at>=current_week and r.finished_at<period_end
    order by r.player,r.shards_destroyed desc,r.finished_at
  ), scores as (
    select player,count(*)::integer as score,max(first_catch) as achieved_at
    from catch_days group by player
    union all
    select player,score,achieved_at from guard_bests
  ), ranked as (
    select player,score,achieved_at,rank() over (order by score desc) as place
    from scores
  ), named as (
    select r.*,jsonb_build_object('rank',r.place,
      'nickname',coalesce(nullif(btrim(p.nickname),''),'Игрок'),'score',r.score) as entry
    from ranked r left join public.game_player_profiles p on p.player=r.player
  )
  select jsonb_build_object(
    'rows',coalesce((select jsonb_agg(entry order by place,achieved_at,player)
      from (select entry,place,achieved_at,player from named order by place,achieved_at,player limit row_limit) first_rows),'[]'::jsonb),
    'me',(select entry from named where player=actor),
    'week_ends_at',period_end
  ) into board;
  return board;
end $$;

revoke all on function public.game_arcade_classic_ranking_v1(text,integer)
  from public,anon,authenticated,service_role;
grant execute on function public.game_arcade_classic_ranking_v1(text,integer) to authenticated;

commit;
