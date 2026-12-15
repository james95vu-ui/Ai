-- Deterministic, server-observed Tower Guard wave validator.
-- It intentionally has no task claim or wallet credit. The live game remains random and this wave is not wired to it yet.
begin;

create table game_economy.personal_tower_guard_rules_v1 (
  singleton boolean primary key default true check(singleton),
  enabled boolean not null default false,
  rules_version integer not null default 1 check(rules_version=1),
  expiry_seconds integer not null default 45 check(expiry_seconds between 20 and 180),
  maximum_actions integer not null default 100 check(maximum_actions between 10 and 300),
  shield_cooldown_ms integer not null default 850 check(shield_cooldown_ms between 100 and 3000),
  hit_radius_bonus double precision not null default 6 check(hit_radius_bonus between 0 and 20),
  wave jsonb not null default '[
    {"id":1,"spawn_ms":0,"start_x":58,"start_y":158,"control_x":167,"control_y":230,"target_x":195,"target_y":342,"duration_ms":2800,"radius":17},
    {"id":2,"spawn_ms":2000,"start_x":332,"start_y":174,"control_x":260,"control_y":277,"target_x":267,"target_y":420,"duration_ms":3000,"radius":17},
    {"id":3,"spawn_ms":4000,"start_x":106,"start_y":292,"control_x":191,"control_y":375,"target_x":195,"target_y":498,"duration_ms":2700,"radius":17},
    {"id":4,"spawn_ms":6000,"start_x":292,"start_y":310,"control_x":168,"control_y":345,"target_x":123,"target_y":420,"duration_ms":2500,"radius":17}
  ]'::jsonb
);
insert into game_economy.personal_tower_guard_rules_v1(singleton) values(true);
alter table game_economy.personal_tower_guard_rules_v1 enable row level security;
revoke all on game_economy.personal_tower_guard_rules_v1 from public,anon,authenticated,service_role;

create function game_economy.guard_personal_tower_guard_rules_v1()
returns trigger language plpgsql set search_path='' as $$
begin
  if new.rules_version<>old.rules_version or new.expiry_seconds<>old.expiry_seconds
    or new.maximum_actions<>old.maximum_actions or new.shield_cooldown_ms<>old.shield_cooldown_ms
    or new.hit_radius_bonus<>old.hit_radius_bonus or new.wave<>old.wave then
    raise exception 'Tower Guard wave rules are immutable within a version' using errcode='22023';
  end if;
  return new;
end $$;
revoke all on function game_economy.guard_personal_tower_guard_rules_v1() from public,anon,authenticated,service_role;
create trigger personal_tower_guard_rules_immutable_v1 before update on game_economy.personal_tower_guard_rules_v1
  for each row execute function game_economy.guard_personal_tower_guard_rules_v1();

create table game_economy.personal_tower_guard_runs_v1 (
  player uuid not null references auth.users(id) on delete cascade,
  challenge_id uuid not null,
  request_id uuid not null,
  rules_version integer not null,
  status text not null default 'active' check(status in ('active','qualified','unqualified','expired')),
  started_at timestamptz not null default clock_timestamp(),
  expires_at timestamptz not null,
  finished_at timestamptz,
  lives_remaining smallint not null default 3 check(lives_remaining between 0 and 3),
  action_count integer not null default 0 check(action_count between 0 and 300),
  shards_destroyed integer not null default 0 check(shards_destroyed between 0 and 100),
  shield_ready_at timestamptz,
  primary key(player,challenge_id),
  unique(player,request_id),
  check((status='active' and finished_at is null) or (status<>'active' and finished_at is not null))
);
create unique index personal_tower_guard_one_active_v1 on game_economy.personal_tower_guard_runs_v1(player) where status='active';
alter table game_economy.personal_tower_guard_runs_v1 enable row level security;
revoke all on game_economy.personal_tower_guard_runs_v1 from public,anon,authenticated,service_role;

create table game_economy.personal_tower_guard_shards_v1 (
  player uuid not null,
  challenge_id uuid not null,
  shard_id smallint not null check(shard_id between 1 and 100),
  spawn_after_ms integer not null check(spawn_after_ms>=0),
  start_x double precision not null,
  start_y double precision not null,
  control_x double precision not null,
  control_y double precision not null,
  target_x double precision not null,
  target_y double precision not null,
  duration_ms integer not null check(duration_ms>=500),
  radius double precision not null check(radius between 5 and 40),
  status text not null default 'flying' check(status in ('flying','destroyed','impacted')),
  primary key(player,challenge_id,shard_id),
  foreign key(player,challenge_id) references game_economy.personal_tower_guard_runs_v1(player,challenge_id) on delete cascade
);
alter table game_economy.personal_tower_guard_shards_v1 enable row level security;
revoke all on game_economy.personal_tower_guard_shards_v1 from public,anon,authenticated,service_role;

create table game_economy.personal_tower_guard_actions_v1 (
  player uuid not null,
  challenge_id uuid not null,
  sequence integer not null check(sequence between 1 and 300),
  x double precision not null check(x between 0 and 390),
  y double precision not null check(y between 0 and 740),
  received_at timestamptz not null default clock_timestamp(),
  hit_shard_id smallint,
  primary key(player,challenge_id,sequence),
  foreign key(player,challenge_id) references game_economy.personal_tower_guard_runs_v1(player,challenge_id) on delete cascade
);
alter table game_economy.personal_tower_guard_actions_v1 enable row level security;
revoke all on game_economy.personal_tower_guard_actions_v1 from public,anon,authenticated,service_role;

create function game_economy.advance_personal_tower_guard_impacts_v1(p_player uuid,p_challenge uuid,p_at timestamptz)
returns void language plpgsql security definer set search_path='' as $$
declare run_row game_economy.personal_tower_guard_runs_v1%rowtype;shard record;impact_at timestamptz;
  elapsed_ms bigint;next_lives smallint;shield_at timestamptz;
begin
  select * into strict run_row from game_economy.personal_tower_guard_runs_v1
    where player=p_player and challenge_id=p_challenge for update;
  elapsed_ms:=floor(extract(epoch from (p_at-run_row.started_at))*1000)::bigint;
  next_lives:=run_row.lives_remaining;shield_at:=run_row.shield_ready_at;
  for shard in select * from game_economy.personal_tower_guard_shards_v1
    where player=p_player and challenge_id=p_challenge and status='flying'
      and spawn_after_ms+duration_ms<=elapsed_ms order by spawn_after_ms+duration_ms,shard_id for update
  loop
    impact_at:=run_row.started_at+(shard.spawn_after_ms+shard.duration_ms)*interval '1 millisecond';
    if shield_at is null or impact_at>=shield_at then
      next_lives:=greatest(0,next_lives-1);
      shield_at:=impact_at+(select shield_cooldown_ms from game_economy.personal_tower_guard_rules_v1 where singleton)*interval '1 millisecond';
    end if;
    update game_economy.personal_tower_guard_shards_v1 set status='impacted'
      where player=p_player and challenge_id=p_challenge and shard_id=shard.shard_id;
  end loop;
  update game_economy.personal_tower_guard_runs_v1 set lives_remaining=next_lives,shield_ready_at=shield_at
    where player=p_player and challenge_id=p_challenge;
end $$;
revoke all on function game_economy.advance_personal_tower_guard_impacts_v1(uuid,uuid,timestamptz) from public,anon,authenticated,service_role;

create function public.game_personal_tower_guard_wave_start_v1(p_request uuid)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());cfg game_economy.personal_tower_guard_rules_v1%rowtype;
  run_row game_economy.personal_tower_guard_runs_v1%rowtype;challenge uuid;now_at timestamptz;
  schedule jsonb;shard jsonb;existing game_economy.personal_tower_guard_runs_v1%rowtype;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_request is null or substring(p_request::text from 15 for 1)<>'4'
    or substring(p_request::text from 20 for 1) not in ('8','9','a','b') then
    raise exception 'A UUIDv4 request is required' using errcode='22023';
  end if;
  select * into strict cfg from game_economy.personal_tower_guard_rules_v1 where singleton;
  if not cfg.enabled then return jsonb_build_object('enabled',false,'error','feature_not_enabled'); end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text,743));
  now_at:=clock_timestamp();
  if not exists(select 1 from game_economy.personal_wallet_bigint where player=actor) then
    return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated');
  end if;
  select * into existing from game_economy.personal_tower_guard_runs_v1 where player=actor and request_id=p_request;
  if found then
    select coalesce(jsonb_agg(to_jsonb(s)-'player'-'challenge_id' order by shard_id),'[]'::jsonb) into schedule
      from game_economy.personal_tower_guard_shards_v1 s where player=actor and challenge_id=existing.challenge_id;
    return jsonb_build_object('enabled',true,'challenge_id',existing.challenge_id,'rules_version',existing.rules_version,
      'status',existing.status,'started_at',existing.started_at,'expires_at',existing.expires_at,'wave',schedule,'replayed',true);
  end if;
  update game_economy.personal_tower_guard_runs_v1 set status='expired',finished_at=now_at
    where player=actor and status='active' and expires_at<=now_at;
  if exists(select 1 from game_economy.personal_tower_guard_runs_v1 where player=actor and status='active') then
    return jsonb_build_object('enabled',false,'error','active_challenge_exists');
  end if;
  challenge:=gen_random_uuid();
  insert into game_economy.personal_tower_guard_runs_v1(player,challenge_id,request_id,rules_version,expires_at)
    values(actor,challenge,p_request,cfg.rules_version,now_at+make_interval(secs=>cfg.expiry_seconds)) returning * into run_row;
  for shard in select value from jsonb_array_elements(cfg.wave) loop
    insert into game_economy.personal_tower_guard_shards_v1(player,challenge_id,shard_id,spawn_after_ms,start_x,start_y,
      control_x,control_y,target_x,target_y,duration_ms,radius)
    values(actor,challenge,(shard->>'id')::smallint,(shard->>'spawn_ms')::integer,(shard->>'start_x')::double precision,
      (shard->>'start_y')::double precision,(shard->>'control_x')::double precision,(shard->>'control_y')::double precision,
      (shard->>'target_x')::double precision,(shard->>'target_y')::double precision,(shard->>'duration_ms')::integer,(shard->>'radius')::double precision);
  end loop;
  select coalesce(jsonb_agg(to_jsonb(s)-'player'-'challenge_id'-'status' order by shard_id),'[]'::jsonb) into schedule
    from game_economy.personal_tower_guard_shards_v1 s where player=actor and challenge_id=challenge;
  return jsonb_build_object('enabled',true,'challenge_id',challenge,'rules_version',cfg.rules_version,'status','active',
    'started_at',run_row.started_at,'expires_at',run_row.expires_at,'lives',3,'field_width',390,'field_height',740,
    'shield_cooldown_ms',cfg.shield_cooldown_ms,'hit_radius_bonus',cfg.hit_radius_bonus,'wave',schedule,'replayed',false,
    'evidence','server_timed_bezier_tap_journal');
end $$;
revoke all on function public.game_personal_tower_guard_wave_start_v1(uuid) from public,anon;
grant execute on function public.game_personal_tower_guard_wave_start_v1(uuid) to authenticated;

create function public.game_personal_tower_guard_wave_action_v1(p_challenge_id uuid,p_sequence integer,p_x double precision,p_y double precision)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());run_row game_economy.personal_tower_guard_runs_v1%rowtype;
  cfg game_economy.personal_tower_guard_rules_v1%rowtype;prior game_economy.personal_tower_guard_actions_v1%rowtype;
  shard record;now_at timestamptz;elapsed_ms bigint;progress double precision;inverse double precision;
  px double precision;py double precision;distance_squared double precision;best_distance double precision:=1e30;
  hit_id smallint;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_challenge_id is null or p_sequence is null or p_sequence<1 or p_x is null or p_y is null
    or p_x<0 or p_x>390 or p_y<0 or p_y>740 then
    raise exception 'Invalid Tower Guard action' using errcode='22023';
  end if;
  select * into strict cfg from game_economy.personal_tower_guard_rules_v1 where singleton;
  if not cfg.enabled then return jsonb_build_object('enabled',false,'error','feature_not_enabled'); end if;
  select * into run_row from game_economy.personal_tower_guard_runs_v1
    where player=actor and challenge_id=p_challenge_id for update;
  if not found then raise exception 'Tower Guard challenge not found' using errcode='22023'; end if;
  now_at:=clock_timestamp();
  select * into prior from game_economy.personal_tower_guard_actions_v1
    where player=actor and challenge_id=p_challenge_id and sequence=p_sequence;
  if found then
    if prior.x<>p_x or prior.y<>p_y then raise exception 'Action sequence was reused with different coordinates' using errcode='22023'; end if;
    return jsonb_build_object('enabled',true,'accepted',true,'replayed',true,'hit',prior.hit_shard_id is not null,
      'hit_shard_id',prior.hit_shard_id,'action_count',run_row.action_count,'shards_destroyed',run_row.shards_destroyed,'lives',run_row.lives_remaining);
  end if;
  if run_row.status<>'active' then
    raise exception 'Tower Guard challenge is closed or expired' using errcode='22023';
  end if;
  if run_row.expires_at<=now_at then
    update game_economy.personal_tower_guard_runs_v1 set status='expired',finished_at=now_at
      where player=actor and challenge_id=p_challenge_id returning * into run_row;
    return jsonb_build_object('enabled',true,'accepted',false,'replayed',false,'expired',true,
      'status','expired','lives',run_row.lives_remaining,'rules_version',run_row.rules_version);
  end if;
  if p_sequence<>run_row.action_count+1 or run_row.action_count>=cfg.maximum_actions then
    raise exception 'Tower Guard action sequence is out of range' using errcode='22023';
  end if;
  perform game_economy.advance_personal_tower_guard_impacts_v1(actor,p_challenge_id,now_at);
  select * into strict run_row from game_economy.personal_tower_guard_runs_v1 where player=actor and challenge_id=p_challenge_id;
  if run_row.lives_remaining<=0 then
    update game_economy.personal_tower_guard_runs_v1 set status='unqualified',finished_at=now_at where player=actor and challenge_id=p_challenge_id;
    return jsonb_build_object('enabled',true,'accepted',false,'replayed',false,'finished',true,'qualified',false,'lives',0);
  end if;
  elapsed_ms:=floor(extract(epoch from (now_at-run_row.started_at))*1000)::bigint;
  for shard in select * from game_economy.personal_tower_guard_shards_v1
    where player=actor and challenge_id=p_challenge_id and status='flying'
      and spawn_after_ms<=elapsed_ms and spawn_after_ms+duration_ms>elapsed_ms order by shard_id for update
  loop
    progress:=greatest(0.0,least(1.0,(elapsed_ms-shard.spawn_after_ms)::double precision/shard.duration_ms));
    inverse:=1.0-progress;
    px:=shard.start_x*inverse*inverse+2.0*shard.control_x*inverse*progress+shard.target_x*progress*progress;
    py:=shard.start_y*inverse*inverse+2.0*shard.control_y*inverse*progress+shard.target_y*progress*progress;
    distance_squared:=power(p_x-px,2)+power(p_y-py,2);
    if distance_squared<=power(shard.radius+cfg.hit_radius_bonus,2) and distance_squared<best_distance then
      best_distance:=distance_squared;hit_id:=shard.shard_id;
    end if;
  end loop;
  if hit_id is not null then
    update game_economy.personal_tower_guard_shards_v1 set status='destroyed'
      where player=actor and challenge_id=p_challenge_id and shard_id=hit_id;
  end if;
  insert into game_economy.personal_tower_guard_actions_v1(player,challenge_id,sequence,x,y,received_at,hit_shard_id)
    values(actor,p_challenge_id,p_sequence,p_x,p_y,now_at,hit_id);
  update game_economy.personal_tower_guard_runs_v1 as r set action_count=r.action_count+1,
    shards_destroyed=r.shards_destroyed+case when hit_id is null then 0 else 1 end
    where r.player=actor and r.challenge_id=p_challenge_id returning r.* into run_row;
  return jsonb_build_object('enabled',true,'accepted',true,'replayed',false,'hit',hit_id is not null,
    'hit_shard_id',hit_id,'action_count',run_row.action_count,'shards_destroyed',run_row.shards_destroyed,
    'lives',run_row.lives_remaining,'server_time',now_at,'rules_version',run_row.rules_version);
end $$;
revoke all on function public.game_personal_tower_guard_wave_action_v1(uuid,integer,double precision,double precision) from public,anon;
grant execute on function public.game_personal_tower_guard_wave_action_v1(uuid,integer,double precision,double precision) to authenticated;

create function public.game_personal_tower_guard_wave_finish_v1(p_challenge_id uuid)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());run_row game_economy.personal_tower_guard_runs_v1%rowtype;
  now_at timestamptz;wave_end_ms integer;finished_status text;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  select * into strict run_row from game_economy.personal_tower_guard_runs_v1
    where player=actor and challenge_id=p_challenge_id for update;
  now_at:=clock_timestamp();
  if run_row.status<>'active' then
    return jsonb_build_object('enabled',true,'finished',true,'replayed',true,'qualified',run_row.status='qualified',
      'status',run_row.status,'lives',run_row.lives_remaining,'shards_destroyed',run_row.shards_destroyed,'rules_version',run_row.rules_version);
  end if;
  if now_at>=run_row.expires_at then
    update game_economy.personal_tower_guard_runs_v1 set status='expired',finished_at=now_at
      where player=actor and challenge_id=p_challenge_id returning * into run_row;
    return jsonb_build_object('enabled',true,'finished',true,'replayed',false,'qualified',false,'status','expired','lives',run_row.lives_remaining);
  end if;
  select max(spawn_after_ms+duration_ms) into wave_end_ms from game_economy.personal_tower_guard_shards_v1
    where player=actor and challenge_id=p_challenge_id;
  if now_at<run_row.started_at+wave_end_ms*interval '1 millisecond' then
    return jsonb_build_object('enabled',true,'finished',false,'replayed',false,'qualified',false,'status','incomplete',
      'wave_ends_at',run_row.started_at+wave_end_ms*interval '1 millisecond','lives',run_row.lives_remaining);
  end if;
  perform game_economy.advance_personal_tower_guard_impacts_v1(actor,p_challenge_id,now_at);
  select * into strict run_row from game_economy.personal_tower_guard_runs_v1 where player=actor and challenge_id=p_challenge_id;
  finished_status:='unqualified';
  if run_row.lives_remaining>0 then finished_status:='qualified'; end if;
  update game_economy.personal_tower_guard_runs_v1 set status=finished_status,finished_at=now_at
    where player=actor and challenge_id=p_challenge_id returning * into run_row;
  return jsonb_build_object('enabled',true,'finished',true,'replayed',false,'qualified',finished_status='qualified',
    'status',finished_status,'lives',run_row.lives_remaining,'shards_destroyed',run_row.shards_destroyed,
    'action_count',run_row.action_count,'rules_version',run_row.rules_version,'server_time',now_at,
    'reward_enabled',false,'reward',0);
end $$;
revoke all on function public.game_personal_tower_guard_wave_finish_v1(uuid) from public,anon;
grant execute on function public.game_personal_tower_guard_wave_finish_v1(uuid) to authenticated;

commit;
