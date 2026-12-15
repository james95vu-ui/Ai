-- Server validates one deterministic Coin Hunter pickup. Test/proposal flag is off by default.
begin;

create table game_economy.personal_coin_hunter_catch_rules_v2 (
  singleton boolean primary key default true check(singleton),
  enabled boolean not null default false,
  rules_version integer not null default 2 check(rules_version=2),
  coin_elapsed_ms integer not null default 4000 check(coin_elapsed_ms between 3500 and 4500),
  coin_target_x double precision not null default 674 check(coin_target_x between 600 and 750),
  coin_target_y double precision not null default 356 check(coin_target_y between 300 and 420),
  pickup_radius double precision not null default 30 check(pickup_radius between 20 and 40),
  jump_velocity double precision not null default 345 check(jump_velocity between 300 and 400),
  gravity double precision not null default 1050 check(gravity between 900 and 1200)
);
insert into game_economy.personal_coin_hunter_catch_rules_v2(singleton) values(true);
create function game_economy.guard_personal_coin_hunter_catch_rules_v2()
returns trigger language plpgsql set search_path='' as $$
begin
  if new.rules_version<>old.rules_version or new.coin_elapsed_ms<>old.coin_elapsed_ms
    or new.coin_target_x<>old.coin_target_x or new.coin_target_y<>old.coin_target_y
    or new.pickup_radius<>old.pickup_radius or new.jump_velocity<>old.jump_velocity or new.gravity<>old.gravity then
    raise exception 'Coin Hunter catch rules are immutable within a version' using errcode='22023';
  end if;
  return new;
end $$;
revoke all on function game_economy.guard_personal_coin_hunter_catch_rules_v2() from public,anon,authenticated,service_role;
create trigger personal_coin_hunter_catch_rules_immutable_v2 before update on game_economy.personal_coin_hunter_catch_rules_v2
  for each row execute function game_economy.guard_personal_coin_hunter_catch_rules_v2();
alter table game_economy.personal_coin_hunter_catch_rules_v2 enable row level security;
revoke all on game_economy.personal_coin_hunter_catch_rules_v2 from public,anon,authenticated,service_role;

alter table game_economy.personal_coin_hunter_runs_v1
  add column coin_caught boolean not null default false,
  add column coin_hit_sequence integer,
  add column coin_caught_at timestamptz,
  add constraint personal_coin_hunter_coin_receipt_consistent_v2
    check((coin_caught and coin_hit_sequence is not null and coin_caught_at is not null)
       or (not coin_caught and coin_hit_sequence is null and coin_caught_at is null));

create function public.game_personal_coin_hunter_run_start_v2(p_request uuid)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare cfg game_economy.personal_coin_hunter_catch_rules_v2%rowtype;result jsonb;
begin
  select * into strict cfg from game_economy.personal_coin_hunter_catch_rules_v2 where singleton;
  if not cfg.enabled then return jsonb_build_object('enabled',false,'error','coin_catch_not_enabled'); end if;
  result:=public.game_personal_coin_hunter_run_start_v1(p_request);
  if not coalesce((result->>'enabled')::boolean,false) then return result; end if;
  return result||jsonb_build_object('task_id','coin_hunter_daily_catch_v2','coin_challenge',
    jsonb_build_object('elapsed_ms',cfg.coin_elapsed_ms,'target_x',cfg.coin_target_x,'target_y',cfg.coin_target_y,
      'pickup_radius',cfg.pickup_radius,'runner_start_x',42,'runner_floor_y',430,
      'run_speed',155,'jump_velocity',cfg.jump_velocity,'gravity',cfg.gravity));
end $$;
revoke all on function public.game_personal_coin_hunter_run_start_v2(uuid) from public,anon;
grant execute on function public.game_personal_coin_hunter_run_start_v2(uuid) to authenticated;

create function public.game_personal_coin_hunter_run_action_v2(p_run_id uuid,p_sequence integer,p_action text)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());result jsonb;run_row game_economy.personal_coin_hunter_runs_v1%rowtype;
  action_at timestamptz;cfg game_economy.personal_coin_hunter_catch_rules_v2%rowtype;
  flight_seconds double precision;landing_seconds double precision;runner_y double precision;
  runner_x double precision;distance_squared double precision;caught_now boolean:=false;
begin
  result:=public.game_personal_coin_hunter_run_action_v1(p_run_id,p_sequence,p_action);
  if not coalesce((result->>'accepted')::boolean,false) then return result; end if;
  select * into strict cfg from game_economy.personal_coin_hunter_catch_rules_v2 where singleton;
  if not cfg.enabled then return result||jsonb_build_object('coin_caught',false); end if;
  select * into strict run_row from game_economy.personal_coin_hunter_runs_v1
    where player=actor and run_id=p_run_id for update;
  select received_at into strict action_at from game_economy.personal_coin_hunter_actions_v1
    where player=actor and run_id=p_run_id and sequence=p_sequence;
  if not run_row.coin_caught then
    flight_seconds:=extract(epoch from ((run_row.started_at+cfg.coin_elapsed_ms*interval '1 millisecond')-action_at));
    if flight_seconds>=0 then
      landing_seconds:=2.0*cfg.jump_velocity/cfg.gravity;
      if flight_seconds>=landing_seconds then runner_y:=409.0;
      else runner_y:=409.0-cfg.jump_velocity*flight_seconds+0.5*cfg.gravity*flight_seconds*flight_seconds; end if;
      runner_x:=42.0+155.0*(cfg.coin_elapsed_ms::double precision/1000.0)+12.0;
      distance_squared:=power(runner_x-cfg.coin_target_x,2)+power(runner_y-cfg.coin_target_y,2);
      caught_now:=distance_squared<power(cfg.pickup_radius,2);
      if caught_now then
        update game_economy.personal_coin_hunter_runs_v1 set coin_caught=true,coin_hit_sequence=p_sequence,coin_caught_at=action_at
          where player=actor and run_id=p_run_id returning * into run_row;
      end if;
    end if;
  end if;
  return result||jsonb_build_object('coin_caught',run_row.coin_caught,
    'coin_caught_now',caught_now,'coin_hit_sequence',run_row.coin_hit_sequence,
    'coin_elapsed_ms',cfg.coin_elapsed_ms,'coin_target_x',cfg.coin_target_x,'coin_target_y',cfg.coin_target_y);
end $$;
revoke all on function public.game_personal_coin_hunter_run_action_v2(uuid,integer,text) from public,anon;
grant execute on function public.game_personal_coin_hunter_run_action_v2(uuid,integer,text) to authenticated;

create function public.game_personal_coin_hunter_run_finish_v2(p_run_id uuid)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());run_row game_economy.personal_coin_hunter_runs_v1%rowtype;
  cfg game_economy.personal_coin_hunter_rules_v1%rowtype;catch_cfg game_economy.personal_coin_hunter_catch_rules_v2%rowtype;
  now_at timestamptz:=clock_timestamp();qualified_now boolean:=false;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  select * into strict run_row from game_economy.personal_coin_hunter_runs_v1
    where player=actor and run_id=p_run_id for update;
  now_at:=clock_timestamp();
  if run_row.status<>'active' then
    return jsonb_build_object('enabled',true,'finished',true,'replayed',true,
      'qualified',run_row.status='qualified','coin_caught',run_row.coin_caught,
      'status',run_row.status,'action_count',run_row.action_count,'completion_day',run_row.completion_day,
      'rules_version',run_row.rules_version);
  end if;
  select * into strict cfg from game_economy.personal_coin_hunter_rules_v1 where singleton;
  select * into strict catch_cfg from game_economy.personal_coin_hunter_catch_rules_v2 where singleton;
  if not cfg.enabled or not catch_cfg.enabled then return jsonb_build_object('enabled',false,'error','feature_not_enabled'); end if;
  if now_at>=run_row.expires_at then run_row.status:='expired';
  else
    qualified_now:=now_at>=run_row.started_at+make_interval(secs=>cfg.minimum_run_seconds)
      and run_row.action_count>=cfg.minimum_jump_actions and run_row.coin_caught;
    run_row.status:=case when qualified_now then 'qualified' else 'unqualified' end;
    if qualified_now then run_row.completion_day:=game_economy.personal_daily_period_v1(now_at); end if;
  end if;
  update game_economy.personal_coin_hunter_runs_v1 set status=run_row.status,finished_at=now_at,
      completion_day=run_row.completion_day
    where player=actor and run_id=p_run_id returning * into run_row;
  return jsonb_build_object('enabled',true,'finished',true,'replayed',false,
    'qualified',run_row.status='qualified','coin_caught',run_row.coin_caught,
    'status',run_row.status,'action_count',run_row.action_count,'completion_day',run_row.completion_day,
    'rules_version',run_row.rules_version,'server_time',now_at);
end $$;
revoke all on function public.game_personal_coin_hunter_run_finish_v2(uuid) from public,anon;
grant execute on function public.game_personal_coin_hunter_run_finish_v2(uuid) to authenticated;

create function public.game_personal_coin_hunter_tasks_status_v2()
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());result jsonb;day_now date:=game_economy.personal_daily_period_v1(clock_timestamp());
  caught_count integer;cfg game_economy.personal_coin_hunter_catch_rules_v2%rowtype;
begin
  result:=public.game_personal_coin_hunter_tasks_status_v1();
  select * into strict cfg from game_economy.personal_coin_hunter_catch_rules_v2 where singleton;
  select count(*) into caught_count from game_economy.personal_coin_hunter_runs_v1
    where player=actor and status='qualified' and completion_day=day_now and coin_caught;
  return result||jsonb_build_object('enabled',coalesce((result->>'enabled')::boolean,false) and cfg.enabled,
    'error',case when not cfg.enabled then 'coin_catch_not_enabled' else result->>'error' end,
    'task_id','coin_hunter_daily_catch_v2','qualified_runs_today',caught_count,
    'coin_catch_required',true,'coin_rules_version',cfg.rules_version);
end $$;
revoke all on function public.game_personal_coin_hunter_tasks_status_v2() from public,anon;
grant execute on function public.game_personal_coin_hunter_tasks_status_v2() to authenticated;

-- While v2 is enabled, the shared v1 claim can only pay if a server-verified catch was completed.
create function game_economy.guard_coin_hunter_claim_requires_catch_v2()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  if exists(select 1 from game_economy.personal_coin_hunter_catch_rules_v2 where singleton and enabled)
    and not exists(select 1 from game_economy.personal_coin_hunter_runs_v1 r
      where r.player=new.player and r.status='qualified' and r.completion_day=new.period_start and r.coin_caught) then
    raise exception 'A server-verified caught coin is required' using errcode='22023';
  end if;
  return new;
end $$;
revoke all on function game_economy.guard_coin_hunter_claim_requires_catch_v2() from public,anon,authenticated,service_role;
create trigger coin_hunter_claim_requires_catch_v2 before insert on game_economy.personal_coin_hunter_task_claims_v1
  for each row execute function game_economy.guard_coin_hunter_claim_requires_catch_v2();

commit;
