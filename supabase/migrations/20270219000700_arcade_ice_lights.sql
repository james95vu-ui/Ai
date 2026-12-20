-- Add Ice Lights and private weekly checklist scores; preserve existing puzzle results.
begin;

alter table game_economy.arcade_runs_v1
  drop constraint arcade_runs_v1_game_check,
  drop constraint arcade_runs_v1_check,
  add constraint arcade_runs_v1_game_check check (game in ('snow_pairs','mountain_route','ice_lights')),
  add constraint arcade_runs_v1_board_size_check check (
    cardinality(board) = case game when 'snow_pairs' then 12 when 'mountain_route' then 25 else 16 end);
alter table game_economy.arcade_weekly_best_v1
  drop constraint arcade_weekly_best_v1_game_check,
  add constraint arcade_weekly_best_v1_game_check check (game in ('snow_pairs','mountain_route','ice_lights'));

create or replace function public.game_arcade_start_v1(p_game text)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare
  actor uuid := tycoon.private_build_actor();
  started timestamptz;
  deck integer[];
  template integer[];
  par integer := 0;
  new_run uuid;
  transform integer;
  cell integer;
  col integer;
  row_index integer;
  old_col integer;
  width integer;
begin
  if p_game is null or p_game not in ('snow_pairs','mountain_route','ice_lights') then
    raise exception 'arcade_invalid_game' using errcode='22023';
  end if;
  perform public.game_assert_gameplay_allowed();
  perform pg_advisory_xact_lock(hashtextextended(actor::text,1475938616));
  started:=clock_timestamp();
  if exists(select 1 from game_economy.arcade_runs_v1 r where r.player=actor
    and r.created_at > started - interval '2 seconds') then
    raise exception 'arcade_start_rate_limited' using errcode='P0001';
  end if;

  -- Retain finished receipts for a bounded retry window; renew only the chosen game.
  delete from game_economy.arcade_runs_v1 r where r.player=actor and (
    r.created_at < started - interval '1 hour' or
    (r.game=p_game and r.result is null)
  );
  if p_game='snow_pairs' then
    select array_agg(value order by random()) into deck
    from generate_series(0,5) as cards(value) cross join generate_series(1,2);
  else
    if p_game='ice_lights' then
      select layout,pace into template,par from (values
        (array[0,1,0,1,1,1,0,0,1,0,0,0,0,1,0,0],4),
        (array[0,1,1,1,1,0,0,1,0,1,0,1,1,0,1,0],5),
        (array[1,0,0,1,0,0,1,1,1,1,1,0,0,0,0,1],6),
        (array[1,0,0,1,0,0,0,1,0,1,1,0,0,1,0,1],7)
      ) as layouts(layout,pace) order by random() limit 1;
      width:=4;
    else
      width:=5;
      select layout,pace into template,par from (values
      (array[2,0,0,1,0,0,1,0,0,4,0,4,0,1,0,0,0,0,0,0,4,1,0,0,3],14),
      (array[0,2,0,0,0,0,1,0,1,4,0,4,0,0,0,1,0,1,0,0,4,0,0,3,0],14),
      (array[0,0,4,0,0,0,0,1,1,0,2,4,0,0,4,1,0,1,0,0,0,0,0,0,3],10),
      (array[4,0,1,0,0,0,0,1,4,0,0,2,0,0,1,1,0,0,0,4,0,0,0,0,3],13)
    ) as layouts(layout,pace) order by random() limit 1;
    end if;

    -- Rotate/reflect the curated, solvable templates. The minimum route length is invariant.
    deck:=array_fill(0,array[width*width]);
    transform:=floor(random()*8)::integer;
    for cell in 0..(width*width-1) loop
      col:=cell%width;
      row_index:=cell/width;
      if transform>=4 then col:=width-1-col; end if;
      for turn_index in 1..(transform%4) loop
        old_col:=col;
        col:=width-1-row_index;
        row_index:=old_col;
      end loop;
      deck[row_index*width+col+1]:=template[cell+1];
    end loop;
  end if;

  insert into game_economy.arcade_runs_v1(player,game,created_at,board,par)
    values(actor,p_game,started,deck,par) returning run_id into new_run;
  return jsonb_build_object('run_id',new_run,'game',p_game,'board',deck);
end $$;

create or replace function public.game_arcade_finish_v1(p_run uuid,p_moves integer[])
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare
  actor uuid:=tycoon.private_build_actor();
  run_row game_economy.arcade_runs_v1%rowtype;
  n integer:=coalesce(cardinality(p_moves),0);
  finished timestamptz;
  finished_week timestamptz;
  i integer;
  left_card integer;
  right_card integer;
  matched integer[]:=array[]::integer[];
  wrong integer:=0;
  at_cell integer;
  next_cell integer;
  beacons integer[]:=array[]::integer[];
  beacon_count integer;
  score_now integer;
  frozen integer := 0;
  tile integer;
  toggle_masks constant integer[] := array[19,39,78,140,305,626,1252,2248,4880,10016,20032,35968,12544,29184,58368,51200];
  previous_best integer;
  answer jsonb;
begin
  if p_run is null or n not between 1 and 200 or array_ndims(p_moves)<>1 or array_lower(p_moves,1)<>1 then
    raise exception 'arcade_invalid_moves' using errcode='22023';
  end if;
  perform public.game_assert_gameplay_allowed();
  perform pg_advisory_xact_lock(hashtextextended(actor::text,1475938616));
  finished:=clock_timestamp();
  select * into run_row from game_economy.arcade_runs_v1 r where r.run_id=p_run and r.player=actor;
  if not found then raise exception 'arcade_run_unavailable' using errcode='22023'; end if;
  if run_row.result is not null then
    if run_row.moves is distinct from p_moves then
      raise exception 'arcade_run_already_finished' using errcode='22023';
    end if;
    return run_row.result;
  end if;
  if finished >= run_row.created_at + interval '10 minutes' then
    raise exception 'arcade_run_expired' using errcode='22023';
  end if;

  if run_row.game='snow_pairs' then
    if n<12 or n%2<>0 then raise exception 'arcade_invalid_moves' using errcode='22023'; end if;
    for i in 1..n by 2 loop
      left_card:=p_moves[i];
      right_card:=p_moves[i+1];
      if cardinality(matched)=12 or left_card is null or right_card is null
        or left_card not between 0 and 11 or right_card not between 0 and 11
        or left_card=right_card or left_card=any(matched) or right_card=any(matched) then
        raise exception 'arcade_invalid_moves' using errcode='22023';
      end if;
      if run_row.board[left_card+1]=run_row.board[right_card+1] then
        matched:=matched||array[left_card,right_card];
      else
        wrong:=wrong+1;
      end if;
    end loop;
    if cardinality(matched)<>12 then raise exception 'arcade_incomplete' using errcode='22023'; end if;
    score_now:=greatest(1,100-8*wrong);
  elsif run_row.game='ice_lights' then
    -- Row-major 16-bit state; masks flip each pressed cell and its in-bounds cardinal neighbors.
    for tile in 0..15 loop
      frozen:=frozen | (run_row.board[tile+1] << tile);
    end loop;
    for i in 1..n loop
      next_cell:=p_moves[i];
      if next_cell is null or next_cell not between 0 and 15 or frozen=0 then
        raise exception 'arcade_invalid_moves' using errcode='22023';
      end if;
      frozen:=frozen # toggle_masks[next_cell+1];
    end loop;
    if frozen<>0 then raise exception 'arcade_incomplete' using errcode='22023'; end if;
    score_now:=greatest(1,100-4*greatest(0,n-run_row.par));
  else
    at_cell:=array_position(run_row.board,2)-1;
    select count(*) into beacon_count from unnest(run_row.board) as tiles(value) where value=4;
    for i in 1..n loop
      next_cell:=p_moves[i];
      if next_cell is null or next_cell not between 0 and 24
        or (abs(next_cell/5-at_cell/5)+abs(next_cell%5-at_cell%5))<>1
        or run_row.board[next_cell+1]=1 then
        raise exception 'arcade_invalid_moves' using errcode='22023';
      end if;
      at_cell:=next_cell;
      if run_row.board[at_cell+1]=4 and not at_cell=any(beacons) then
        beacons:=array_append(beacons,at_cell);
      end if;
      if run_row.board[at_cell+1]=3 and (i<>n or cardinality(beacons)<>beacon_count) then
        raise exception 'arcade_incomplete' using errcode='22023';
      end if;
    end loop;
    if run_row.board[at_cell+1]<>3 or cardinality(beacons)<>beacon_count then
      raise exception 'arcade_incomplete' using errcode='22023';
    end if;
    score_now:=greatest(1,100-4*greatest(0,n-run_row.par));
  end if;

  finished_week:=date_trunc('week',finished,'UTC');
  select b.score into previous_best from game_economy.arcade_weekly_best_v1 b
    where b.week_start=finished_week and b.game=run_row.game and b.player=actor;
  previous_best:=coalesce(previous_best,0);
  if score_now>previous_best then
    insert into game_economy.arcade_weekly_best_v1(week_start,game,player,score,achieved_at)
      values(finished_week,run_row.game,actor,score_now,finished)
      on conflict on constraint arcade_weekly_best_v1_pkey do update
      set score=excluded.score,achieved_at=excluded.achieved_at;
  end if;
  answer:=jsonb_build_object('score',score_now,'best',greatest(previous_best,score_now),'improved',score_now>previous_best);
  update game_economy.arcade_runs_v1 r set moves=p_moves,result=answer where r.run_id=p_run;
  return answer;
end $$;

create or replace function public.game_arcade_ranking_v1(p_game text,p_limit integer default 20)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare
  actor uuid:=tycoon.private_build_actor();
  current_week timestamptz:=date_trunc('week',now(),'UTC');
  row_limit integer:=greatest(1,least(50,coalesce(p_limit,20)));
  board jsonb;
begin
  if p_game is null or p_game not in ('snow_pairs','mountain_route','ice_lights','all') then
    raise exception 'arcade_invalid_game' using errcode='22023';
  end if;
  with scores as (
    select b.player,sum(b.score)::integer as score,max(b.achieved_at) as achieved_at
    from game_economy.arcade_weekly_best_v1 b
    where b.week_start=current_week and (p_game='all' or b.game=p_game)
    group by b.player
  ), ranked as (
    select player,score,achieved_at,rank() over (order by score desc) as place
    from scores
  ), named as (
    select r.*,jsonb_build_object('rank',r.place,
      'nickname',coalesce(nullif(btrim(p.nickname),''),U&'\0418\0433\0440\043E\043A'),'score',r.score) as entry
    from ranked r left join public.game_player_profiles p on p.player=r.player
  )
  select jsonb_build_object(
    'rows',coalesce((select jsonb_agg(entry order by place, achieved_at, player)
      from (select entry,place,achieved_at,player from named order by place,achieved_at,player limit row_limit) first_rows),'[]'::jsonb),
    'me',(select entry from named where player=actor),
    'my_bests',(select jsonb_object_agg(g.game,coalesce(b.score,0))
      from (values ('snow_pairs'),('mountain_route'),('ice_lights')) as g(game)
      left join game_economy.arcade_weekly_best_v1 b
        on b.week_start=current_week and b.game=g.game and b.player=actor),
    'week_ends_at',current_week+interval '168 hours'
  ) into board;
  return board;
end $$;

commit;
