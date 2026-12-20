-- Local proposal only: one server-verified Tower Guard wave per UTC day.
-- Both activity and reward switches remain disabled unless explicitly enabled.
begin;

alter table game_economy.personal_tower_guard_rules_v1
  add column reward_enabled boolean not null default false,
  add column base_daily_reward bigint not null default 200
    check(base_daily_reward between 1 and 100000);

create or replace function game_economy.guard_personal_tower_guard_rules_v1()
returns trigger language plpgsql set search_path='' as $$
begin
  if new.rules_version<>old.rules_version or new.expiry_seconds<>old.expiry_seconds
    or new.maximum_actions<>old.maximum_actions or new.shield_cooldown_ms<>old.shield_cooldown_ms
    or new.hit_radius_bonus<>old.hit_radius_bonus or new.wave<>old.wave
    or new.base_daily_reward<>old.base_daily_reward then
    raise exception 'Tower Guard rules are immutable within a version; add a new migration/version' using errcode='22023';
  end if;
  return new;
end $$;

create table game_economy.personal_tower_guard_daily_claims_v1 (
  player uuid not null references auth.users(id) on delete cascade,
  period_start date not null,
  challenge_id uuid not null,
  base_reward_coins bigint not null check(base_reward_coins between 1 and 100000),
  reward_coins bigint not null check(reward_coins>=base_reward_coins),
  reward_rank_index smallint not null check(reward_rank_index between 0 and 10),
  reward_multiplier smallint not null check(reward_multiplier=reward_rank_index+1),
  balance_after bigint not null check(balance_after>=0),
  created_at timestamptz not null default clock_timestamp(),
  primary key(player,period_start),
  unique(player,challenge_id),
  foreign key(player,challenge_id)
    references game_economy.personal_tower_guard_runs_v1(player,challenge_id) on delete cascade,
  check(reward_coins=base_reward_coins*reward_multiplier)
);
alter table game_economy.personal_tower_guard_daily_claims_v1 enable row level security;
revoke all on game_economy.personal_tower_guard_daily_claims_v1 from public,anon,authenticated,service_role;

create function public.game_personal_tower_guard_task_status_v2()
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());cfg game_economy.personal_tower_guard_rules_v1%rowtype;
  now_at timestamptz:=clock_timestamp();period_day date;balance_now bigint;current_rank smallint;
  attained_rank smallint;qualified_count integer;prior game_economy.personal_tower_guard_daily_claims_v1%rowtype;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  select * into strict cfg from game_economy.personal_tower_guard_rules_v1 where singleton;
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated'); end if;
  period_day:=game_economy.personal_daily_period_v1(now_at);
  current_rank:=game_economy.personal_reward_rank_for_balance_v1(balance_now);
  select coalesce(attained_rank_index,current_rank) into attained_rank
    from game_economy.personal_wallet_reward_rank where player=actor;
  attained_rank:=coalesce(attained_rank,current_rank);
  select count(*) into qualified_count from game_economy.personal_tower_guard_runs_v1
    where player=actor and status='qualified'
      and finished_at>=(period_day::timestamp at time zone 'UTC')
      and finished_at<((period_day+1)::timestamp at time zone 'UTC');
  select * into prior from game_economy.personal_tower_guard_daily_claims_v1
    where player=actor and period_start=period_day;
  return jsonb_build_object('enabled',cfg.enabled and cfg.reward_enabled,
    'error',case when not cfg.enabled then 'feature_not_enabled'
      when not cfg.reward_enabled then 'reward_not_enabled' else null end,
    'balance',balance_now,'period_start',period_day,'server_time',now_at,
    'qualified_waves_today',qualified_count,'claimed',found,
    'base_reward',cfg.base_daily_reward,'current_rank_index',current_rank,
    'attained_rank_index',attained_rank,'reward_multiplier',attained_rank+1,
    'reward',cfg.base_daily_reward*(attained_rank+1),'reward_source','highest_server_attained_rank',
    'rules_version',cfg.rules_version);
end $$;
revoke all on function public.game_personal_tower_guard_task_status_v2() from public,anon;
grant execute on function public.game_personal_tower_guard_task_status_v2() to authenticated;

create function public.game_personal_tower_guard_wave_start_v2(p_request uuid)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());cfg game_economy.personal_tower_guard_rules_v1%rowtype;
  period_day date;start_result jsonb;run_row game_economy.personal_tower_guard_runs_v1%rowtype;elapsed_ms integer;
  shard_state jsonb;action_state jsonb;shield_remaining_ms integer;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_request is null or substring(p_request::text from 15 for 1)<>'4'
    or substring(p_request::text from 20 for 1) not in ('8','9','a','b') then
    raise exception 'A UUIDv4 start request is required' using errcode='22023';
  end if;
  select * into strict cfg from game_economy.personal_tower_guard_rules_v1 where singleton;
  if not cfg.enabled or not cfg.reward_enabled then
    return jsonb_build_object('enabled',false,'error',case when not cfg.enabled then 'feature_not_enabled' else 'reward_not_enabled' end);
  end if;
  if not exists(select 1 from game_economy.personal_wallet_bigint where player=actor) then
    return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated');
  end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text,743));
  period_day:=game_economy.personal_daily_period_v1(clock_timestamp());
  if exists(select 1 from game_economy.personal_tower_guard_daily_claims_v1
      where player=actor and period_start=period_day) then
    return jsonb_build_object('enabled',false,'error','daily_task_already_claimed');
  end if;
  select * into run_row from game_economy.personal_tower_guard_runs_v1
    where player=actor and status='active' and expires_at>clock_timestamp();
  if found then
    start_result:=public.game_personal_tower_guard_wave_start_v1(run_row.request_id);
  else
    start_result:=public.game_personal_tower_guard_wave_start_v1(p_request);
  end if;
  if start_result ? 'challenge_id' then
    select * into strict run_row from game_economy.personal_tower_guard_runs_v1
      where player=actor and challenge_id=(start_result->>'challenge_id')::uuid;
    elapsed_ms:=floor(extract(epoch from (clock_timestamp()-run_row.started_at))*1000)::integer;
    shield_remaining_ms:=greatest(0,floor(extract(epoch from (run_row.shield_ready_at-clock_timestamp()))*1000)::integer);
    select coalesce(jsonb_agg(jsonb_build_object('shard_id',shard_id,'status',status) order by shard_id),'[]'::jsonb)
      into shard_state from game_economy.personal_tower_guard_shards_v1
      where player=actor and challenge_id=run_row.challenge_id;
    select coalesce(jsonb_agg(jsonb_build_object('sequence',sequence,'hit_shard_id',hit_shard_id) order by sequence),'[]'::jsonb)
      into action_state from game_economy.personal_tower_guard_actions_v1
      where player=actor and challenge_id=run_row.challenge_id;
    return start_result||jsonb_build_object('reward_enabled',true,'base_daily_reward',cfg.base_daily_reward,
      'task_id','tower_guard_daily_wave','elapsed_ms',greatest(0,coalesce(elapsed_ms,0)),
      'lives',run_row.lives_remaining,'action_count',run_row.action_count,
      'shards_destroyed',run_row.shards_destroyed,'shield_cooldown_remaining_ms',shield_remaining_ms,
      'shard_state',shard_state,'action_state',action_state);
  end if;
  return start_result||jsonb_build_object('reward_enabled',true,'base_daily_reward',cfg.base_daily_reward,
    'task_id','tower_guard_daily_wave','elapsed_ms',greatest(0,coalesce(elapsed_ms,0)));
end $$;
revoke all on function public.game_personal_tower_guard_wave_start_v2(uuid) from public,anon;
grant execute on function public.game_personal_tower_guard_wave_start_v2(uuid) to authenticated;

create function public.game_personal_tower_guard_wave_action_v2(
  p_challenge_id uuid,p_sequence integer,p_x double precision,p_y double precision
) returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());result jsonb;elapsed integer;
begin
  result:=public.game_personal_tower_guard_wave_action_v1(p_challenge_id,p_sequence,p_x,p_y);
  select floor(extract(epoch from (clock_timestamp()-started_at))*1000)::integer into elapsed
    from game_economy.personal_tower_guard_runs_v1
    where player=actor and challenge_id=p_challenge_id;
  return result||jsonb_build_object('elapsed_ms',greatest(0,coalesce(elapsed,0)));
end $$;
revoke all on function public.game_personal_tower_guard_wave_action_v2(uuid,integer,double precision,double precision) from public,anon;
grant execute on function public.game_personal_tower_guard_wave_action_v2(uuid,integer,double precision,double precision) to authenticated;

create function public.game_personal_tower_guard_wave_finish_v2(p_challenge_id uuid)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());cfg game_economy.personal_tower_guard_rules_v1%rowtype;
  finish_result jsonb;period_day date;run_row game_economy.personal_tower_guard_runs_v1%rowtype;
  prior game_economy.personal_tower_guard_daily_claims_v1%rowtype;balance_now bigint;
  wallet_result jsonb;operation_key uuid;reward_rank smallint;result jsonb;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  select * into strict cfg from game_economy.personal_tower_guard_rules_v1 where singleton;
  if not cfg.enabled or not cfg.reward_enabled then
    return jsonb_build_object('enabled',false,'error',case when not cfg.enabled then 'feature_not_enabled' else 'reward_not_enabled' end);
  end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text,743));
  select * into run_row from game_economy.personal_tower_guard_runs_v1
    where player=actor and challenge_id=p_challenge_id for update;
  if not found then raise exception 'Tower Guard challenge not found' using errcode='22023'; end if;
  finish_result:=public.game_personal_tower_guard_wave_finish_v1(p_challenge_id);
  if not coalesce((finish_result->>'qualified')::boolean,false) then
    return finish_result||jsonb_build_object('enabled',true,'task_id','tower_guard_daily_wave',
      'claimed',false,'reward_enabled',true,'reward_coins',0);
  end if;
  period_day:=game_economy.personal_daily_period_v1(clock_timestamp());
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor for update;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated'); end if;
  select * into prior from game_economy.personal_tower_guard_daily_claims_v1
    where player=actor and period_start=period_day;
  if found then
    if prior.challenge_id=p_challenge_id then
      return finish_result||jsonb_build_object('enabled',true,'task_id','tower_guard_daily_wave',
        'claimed',true,'replayed',true,'period_start',period_day,'balance',balance_now,
        'receipt_balance',prior.balance_after,'base_reward_coins',prior.base_reward_coins,
        'reward_coins',prior.reward_coins,'reward_rank_index',prior.reward_rank_index,
        'reward_multiplier',prior.reward_multiplier,'reward_source','highest_server_attained_rank');
    end if;
    return finish_result||jsonb_build_object('enabled',true,'task_id','tower_guard_daily_wave',
      'claimed',false,'already_claimed',true,'period_start',period_day,'balance',balance_now,'reward_coins',0);
  end if;
  select attained_rank_index into reward_rank from game_economy.personal_wallet_reward_rank
    where player=actor for update;
  reward_rank:=coalesce(reward_rank,game_economy.personal_reward_rank_for_balance_v1(balance_now));
  operation_key:=md5('personal-tower-guard-daily-v1:'||actor::text||':'||period_day::text)::uuid;
  wallet_result:=game_economy.credit_personal_reward_v1(actor,operation_key,cfg.base_daily_reward,'minigame');
  if coalesce((wallet_result->>'replayed')::boolean,false) then
    raise exception 'Tower Guard wallet operation exists without a task receipt' using errcode='55000';
  end if;
  balance_now:=(wallet_result->>'balance')::bigint;
  insert into game_economy.personal_tower_guard_daily_claims_v1(player,period_start,challenge_id,
      base_reward_coins,reward_coins,reward_rank_index,reward_multiplier,balance_after)
    values(actor,period_day,p_challenge_id,cfg.base_daily_reward,(wallet_result->>'amount')::bigint,
      (wallet_result->>'reward_rank_index')::smallint,(wallet_result->>'reward_multiplier')::smallint,balance_now);
  result:=finish_result||jsonb_build_object('enabled',true,'task_id','tower_guard_daily_wave',
    'claimed',true,'replayed',false,'period_start',period_day,'balance',balance_now,
    'receipt_balance',balance_now,'base_reward_coins',cfg.base_daily_reward,
    'reward_coins',(wallet_result->>'amount')::bigint,
    'reward_rank_index',(wallet_result->>'reward_rank_index')::smallint,
    'reward_multiplier',(wallet_result->>'reward_multiplier')::smallint,'reward_source','highest_server_attained_rank');
  return result;
end $$;
revoke all on function public.game_personal_tower_guard_wave_finish_v2(uuid) from public,anon;
grant execute on function public.game_personal_tower_guard_wave_finish_v2(uuid) to authenticated;

commit;
