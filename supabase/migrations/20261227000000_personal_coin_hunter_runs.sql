-- Server-observed Coin Hunter runs. Proposal defaults are deliberately disabled.
begin;

create table game_economy.personal_coin_hunter_rules_v1 (
  singleton boolean primary key default true check(singleton),
  enabled boolean not null default false,
  rules_version integer not null default 1 check(rules_version=1),
  run_expiry_seconds integer not null default 180 check(run_expiry_seconds between 30 and 600),
  minimum_run_seconds integer not null default 15 check(minimum_run_seconds between 10 and 120),
  minimum_jump_actions integer not null default 3 check(minimum_jump_actions between 3 and 30),
  minimum_action_gap_ms integer not null default 100 check(minimum_action_gap_ms between 50 and 1000),
  maximum_actions integer not null default 600 check(maximum_actions between 30 and 2000),
  base_daily_reward bigint not null default 200 check(base_daily_reward between 1 and 100000)
);
insert into game_economy.personal_coin_hunter_rules_v1(singleton) values(true);
create function game_economy.guard_personal_coin_hunter_rules_v1()
returns trigger language plpgsql set search_path='' as $$
begin
  if new.rules_version<>old.rules_version or new.run_expiry_seconds<>old.run_expiry_seconds
    or new.minimum_run_seconds<>old.minimum_run_seconds or new.minimum_jump_actions<>old.minimum_jump_actions
    or new.minimum_action_gap_ms<>old.minimum_action_gap_ms or new.maximum_actions<>old.maximum_actions
    or new.base_daily_reward<>old.base_daily_reward then
    raise exception 'Coin Hunter rules are immutable within a version; add a new migration/version' using errcode='22023';
  end if;
  return new;
end $$;
revoke all on function game_economy.guard_personal_coin_hunter_rules_v1() from public,anon,authenticated,service_role;
create trigger personal_coin_hunter_rules_immutable_v1 before update on game_economy.personal_coin_hunter_rules_v1
  for each row execute function game_economy.guard_personal_coin_hunter_rules_v1();
alter table game_economy.personal_coin_hunter_rules_v1 enable row level security;
revoke all on game_economy.personal_coin_hunter_rules_v1 from public,anon,authenticated,service_role;

create table game_economy.personal_coin_hunter_runs_v1 (
  player uuid not null references auth.users(id) on delete cascade,
  run_id uuid not null,
  request_id uuid not null,
  rules_version integer not null,
  status text not null default 'active' check(status in ('active','qualified','unqualified','expired')),
  started_at timestamptz not null default clock_timestamp(),
  expires_at timestamptz not null,
  finished_at timestamptz,
  completion_day date,
  action_count integer not null default 0 check(action_count between 0 and 2000),
  last_action_at timestamptz,
  primary key(player,run_id),
  unique(player,request_id),
  check((status='active' and finished_at is null and completion_day is null)
     or (status<>'active' and finished_at is not null)),
  check((status='qualified')=(completion_day is not null))
);
create unique index personal_coin_hunter_one_active_run_v1
  on game_economy.personal_coin_hunter_runs_v1(player) where status='active';
alter table game_economy.personal_coin_hunter_runs_v1 enable row level security;
revoke all on game_economy.personal_coin_hunter_runs_v1 from public,anon,authenticated,service_role;

create table game_economy.personal_coin_hunter_actions_v1 (
  player uuid not null,
  run_id uuid not null,
  sequence integer not null check(sequence between 1 and 2000),
  action_kind text not null check(action_kind='jump'),
  received_at timestamptz not null default clock_timestamp(),
  primary key(player,run_id,sequence),
  foreign key(player,run_id) references game_economy.personal_coin_hunter_runs_v1(player,run_id) on delete cascade
);
alter table game_economy.personal_coin_hunter_actions_v1 enable row level security;
revoke all on game_economy.personal_coin_hunter_actions_v1 from public,anon,authenticated,service_role;

create table game_economy.personal_coin_hunter_task_claims_v1 (
  player uuid not null references auth.users(id) on delete cascade,
  period_start date not null,
  reward_coins bigint not null,
  base_reward_coins bigint not null,
  reward_rank_index smallint not null check(reward_rank_index between 0 and 10),
  reward_multiplier smallint not null check(reward_multiplier=reward_rank_index+1),
  balance_after bigint not null check(balance_after>=0),
  created_at timestamptz not null default clock_timestamp(),
  primary key(player,period_start),
  check(reward_coins=base_reward_coins*reward_multiplier)
);
alter table game_economy.personal_coin_hunter_task_claims_v1 enable row level security;
revoke all on game_economy.personal_coin_hunter_task_claims_v1 from public,anon,authenticated,service_role;

create function public.game_personal_coin_hunter_run_start_v1(p_request uuid)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());cfg game_economy.personal_coin_hunter_rules_v1%rowtype;
  prior game_economy.personal_coin_hunter_runs_v1%rowtype;active_run game_economy.personal_coin_hunter_runs_v1%rowtype;
  run_key uuid;now_at timestamptz:=clock_timestamp();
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
  select * into strict cfg from game_economy.personal_coin_hunter_rules_v1 where singleton;
  if not cfg.enabled then return jsonb_build_object('enabled',false,'error','feature_not_enabled'); end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  now_at:=clock_timestamp();
  if not exists(select 1 from game_economy.personal_wallet_bigint where player=actor) then
    return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated');
  end if;
  select * into prior from game_economy.personal_coin_hunter_runs_v1 where player=actor and request_id=p_request;
  if found then
    return jsonb_build_object('enabled',true,'run_id',prior.run_id,'rules_version',prior.rules_version,
      'status',prior.status,'started_at',prior.started_at,'expires_at',prior.expires_at,
      'action_count',prior.action_count,'replayed',true);
  end if;
  update game_economy.personal_coin_hunter_runs_v1 set status='expired',finished_at=now_at
    where player=actor and status='active' and expires_at<=now_at;
  select * into active_run from game_economy.personal_coin_hunter_runs_v1
    where player=actor and status='active' and expires_at>now_at;
  if found then return jsonb_build_object('enabled',false,'error','active_run_exists'); end if;
  run_key:=gen_random_uuid();
  insert into game_economy.personal_coin_hunter_runs_v1(player,run_id,request_id,rules_version,expires_at)
    values(actor,run_key,p_request,cfg.rules_version,now_at+make_interval(secs=>cfg.run_expiry_seconds));
  return jsonb_build_object('enabled',true,'run_id',run_key,'rules_version',cfg.rules_version,
    'status','active','started_at',now_at,'expires_at',now_at+make_interval(secs=>cfg.run_expiry_seconds),
    'minimum_run_seconds',cfg.minimum_run_seconds,'minimum_jump_actions',cfg.minimum_jump_actions,
    'replayed',false,'evidence','server_received_action_journal');
end $$;
revoke all on function public.game_personal_coin_hunter_run_start_v1(uuid) from public,anon;
grant execute on function public.game_personal_coin_hunter_run_start_v1(uuid) to authenticated;

create function public.game_personal_coin_hunter_run_action_v1(p_run_id uuid,p_sequence integer,p_action text)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());run_row game_economy.personal_coin_hunter_runs_v1%rowtype;
  cfg game_economy.personal_coin_hunter_rules_v1%rowtype;prior game_economy.personal_coin_hunter_actions_v1%rowtype;
  now_at timestamptz:=clock_timestamp();
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_run_id is null or p_sequence is null or p_sequence<1 or p_action is distinct from 'jump' then
    raise exception 'Invalid action journal event' using errcode='22023';
  end if;
  select * into strict cfg from game_economy.personal_coin_hunter_rules_v1 where singleton;
  if not cfg.enabled then return jsonb_build_object('enabled',false,'error','feature_not_enabled'); end if;
  select * into run_row from game_economy.personal_coin_hunter_runs_v1
    where player=actor and run_id=p_run_id for update;
  if not found then raise exception 'Coin Hunter run not found' using errcode='22023'; end if;
  now_at:=clock_timestamp();
  select * into prior from game_economy.personal_coin_hunter_actions_v1
    where player=actor and run_id=p_run_id and sequence=p_sequence;
  if found then
    if prior.action_kind<>p_action then raise exception 'Action sequence was reused' using errcode='22023'; end if;
    return jsonb_build_object('enabled',true,'accepted',true,'replayed',true,'action_count',run_row.action_count);
  end if;
  if run_row.status<>'active' or run_row.expires_at<=now_at then
    raise exception 'Coin Hunter run is closed or expired' using errcode='22023';
  end if;
  if p_sequence<>run_row.action_count+1 or run_row.action_count>=cfg.maximum_actions then
    raise exception 'Action sequence is out of range' using errcode='22023';
  end if;
  if run_row.last_action_at is not null
    and now_at-run_row.last_action_at<cfg.minimum_action_gap_ms*interval '1 millisecond' then
    raise exception 'Action journal events are too close together' using errcode='22023';
  end if;
  insert into game_economy.personal_coin_hunter_actions_v1(player,run_id,sequence,action_kind,received_at)
    values(actor,p_run_id,p_sequence,p_action,now_at);
  update game_economy.personal_coin_hunter_runs_v1 set action_count=action_count+1,last_action_at=now_at
    where player=actor and run_id=p_run_id returning * into run_row;
  return jsonb_build_object('enabled',true,'accepted',true,'replayed',false,
    'action_count',run_row.action_count,'server_time',now_at,'rules_version',run_row.rules_version);
end $$;
revoke all on function public.game_personal_coin_hunter_run_action_v1(uuid,integer,text) from public,anon;
grant execute on function public.game_personal_coin_hunter_run_action_v1(uuid,integer,text) to authenticated;

create function public.game_personal_coin_hunter_run_finish_v1(p_run_id uuid)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());run_row game_economy.personal_coin_hunter_runs_v1%rowtype;
  cfg game_economy.personal_coin_hunter_rules_v1%rowtype;now_at timestamptz:=clock_timestamp();qualified_now boolean:=false;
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
      'qualified',run_row.status='qualified','status',run_row.status,'action_count',run_row.action_count,
      'completion_day',run_row.completion_day,'rules_version',run_row.rules_version);
  end if;
  select * into strict cfg from game_economy.personal_coin_hunter_rules_v1 where singleton;
  if not cfg.enabled then return jsonb_build_object('enabled',false,'error','feature_not_enabled'); end if;
  if now_at>=run_row.expires_at then
    run_row.status:='expired';
  else
    qualified_now:=now_at>=run_row.started_at+make_interval(secs=>cfg.minimum_run_seconds)
      and run_row.action_count>=cfg.minimum_jump_actions;
    run_row.status:='unqualified';
    if qualified_now then run_row.status:='qualified'; run_row.completion_day:=game_economy.personal_daily_period_v1(now_at); end if;
  end if;
  update game_economy.personal_coin_hunter_runs_v1 set status=run_row.status,finished_at=now_at,
      completion_day=run_row.completion_day
    where player=actor and run_id=p_run_id returning * into run_row;
  return jsonb_build_object('enabled',true,'finished',true,'replayed',false,
    'qualified',run_row.status='qualified','status',run_row.status,'action_count',run_row.action_count,
    'completion_day',run_row.completion_day,'rules_version',run_row.rules_version,'server_time',now_at);
end $$;
revoke all on function public.game_personal_coin_hunter_run_finish_v1(uuid) from public,anon;
grant execute on function public.game_personal_coin_hunter_run_finish_v1(uuid) to authenticated;

create function public.game_personal_coin_hunter_tasks_status_v1()
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());balance_now bigint;rank_now smallint;current_rank smallint;
  period_day date:=game_economy.personal_daily_period_v1(clock_timestamp());cfg game_economy.personal_coin_hunter_rules_v1%rowtype;
  run_count integer;claimed game_economy.personal_coin_hunter_task_claims_v1%rowtype;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated'); end if;
  select * into strict cfg from game_economy.personal_coin_hunter_rules_v1 where singleton;
  select attained_rank_index into rank_now from game_economy.personal_wallet_reward_rank where player=actor;
  rank_now:=coalesce(rank_now,0);
  current_rank:=game_economy.personal_reward_rank_for_balance_v1(balance_now);
  select count(*) into run_count from game_economy.personal_coin_hunter_runs_v1
    where player=actor and status='qualified' and completion_day=period_day;
  select * into claimed from game_economy.personal_coin_hunter_task_claims_v1
    where player=actor and period_start=period_day;
  return jsonb_build_object('enabled',cfg.enabled,'error',case when cfg.enabled then null else 'feature_not_enabled' end,
    'balance',balance_now,'period_start',period_day,'server_time',clock_timestamp(),
    'qualified_runs_today',run_count,'claimed',found,'base_reward',cfg.base_daily_reward,
    'current_rank_index',current_rank,'attained_rank_index',rank_now,'reward_multiplier',rank_now+1,
    'reward',cfg.base_daily_reward*(rank_now+1),'reward_source','highest_server_attained_rank',
    'rules_version',cfg.rules_version,'minimum_run_seconds',cfg.minimum_run_seconds,
    'minimum_jump_actions',cfg.minimum_jump_actions);
end $$;
revoke all on function public.game_personal_coin_hunter_tasks_status_v1() from public,anon;
grant execute on function public.game_personal_coin_hunter_tasks_status_v1() to authenticated;

create function public.game_personal_claim_coin_hunter_task_v1()
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());now_at timestamptz:=clock_timestamp();period_day date;
  balance_now bigint;cfg game_economy.personal_coin_hunter_rules_v1%rowtype;
  prior game_economy.personal_coin_hunter_task_claims_v1%rowtype;wallet_result jsonb;operation_key uuid;
  rank_now smallint;multiplier_now smallint;run_count integer;result jsonb;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  period_day:=game_economy.personal_daily_period_v1(now_at);
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor for update;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated'); end if;
  select * into strict cfg from game_economy.personal_coin_hunter_rules_v1 where singleton;
  if not cfg.enabled then return jsonb_build_object('enabled',false,'error','feature_not_enabled'); end if;
  select * into prior from game_economy.personal_coin_hunter_task_claims_v1 where player=actor and period_start=period_day;
  if found then
    return jsonb_build_object('enabled',true,'claimed',true,'replayed',true,'task_id','coin_hunter_daily_run',
      'period_start',period_day,'reward_coins',prior.reward_coins,'base_reward_coins',prior.base_reward_coins,
      'reward_rank_index',prior.reward_rank_index,'reward_multiplier',prior.reward_multiplier,
      'balance',balance_now,'receipt_balance',prior.balance_after);
  end if;
  select count(*) into run_count from game_economy.personal_coin_hunter_runs_v1
    where player=actor and status='qualified' and completion_day=period_day;
  if run_count<1 then raise exception 'A qualified Coin Hunter run is required' using errcode='22023'; end if;
  select attained_rank_index into rank_now from game_economy.personal_wallet_reward_rank where player=actor for update;
  rank_now:=coalesce(rank_now,0);multiplier_now:=rank_now+1;
  operation_key:=md5('personal-coin-hunter-daily-v1:'||actor::text||':'||period_day::text)::uuid;
  wallet_result:=game_economy.credit_personal_reward_v1(actor,operation_key,cfg.base_daily_reward,'minigame');
  if coalesce((wallet_result->>'replayed')::boolean,false) then
    raise exception 'Minigame wallet operation exists without a task receipt' using errcode='55000';
  end if;
  balance_now:=(wallet_result->>'balance')::bigint;
  insert into game_economy.personal_coin_hunter_task_claims_v1(player,period_start,reward_coins,base_reward_coins,
      reward_rank_index,reward_multiplier,balance_after)
    values(actor,period_day,(wallet_result->>'amount')::bigint,cfg.base_daily_reward,rank_now,multiplier_now,balance_now);
  result:=jsonb_build_object('enabled',true,'claimed',true,'replayed',false,'task_id','coin_hunter_daily_run',
    'period_start',period_day,'balance',balance_now,'progress',run_count,'goal',1);
  return game_economy.personal_reward_response_v1(result,actor,operation_key,'minigame');
end $$;
revoke all on function public.game_personal_claim_coin_hunter_task_v1() from public,anon;
grant execute on function public.game_personal_claim_coin_hunter_task_v1() to authenticated;

commit;
