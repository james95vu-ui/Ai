-- Periodic task progress from accepted server tap and boost receipts only.
begin;

create table game_economy.personal_tap_task_rollout_v1 (
  singleton boolean primary key default true check (singleton),
  enabled_at timestamptz not null
);
insert into game_economy.personal_tap_task_rollout_v1(singleton,enabled_at)
  values(true,clock_timestamp());
alter table game_economy.personal_tap_task_rollout_v1 enable row level security;
revoke all on game_economy.personal_tap_task_rollout_v1 from public,anon,authenticated,service_role;

alter table game_economy.personal_daily_task_claims
  drop constraint personal_daily_task_claims_task_id_check,
  drop constraint personal_daily_task_claims_reward_coins_check;
alter table game_economy.personal_daily_task_claims
  add constraint personal_daily_task_claims_task_id_check
    check(task_id in ('daily_login','daily_confirmed_taps_1000','daily_boost')),
  add constraint personal_daily_task_claims_reward_coins_check
    check((task_id='daily_login' and reward_coins=500)
       or (task_id='daily_confirmed_taps_1000' and reward_coins=3000)
       or (task_id='daily_boost' and reward_coins=750));

create table game_economy.personal_weekly_task_claims (
  player uuid not null references auth.users(id) on delete cascade,
  task_id text not null check(task_id='weekly_confirmed_taps_15000'),
  period_start date not null,
  reward_coins bigint not null check(reward_coins=12000),
  balance_after bigint not null check(balance_after>=0),
  created_at timestamptz not null default clock_timestamp(),
  primary key(player,task_id,period_start)
);
alter table game_economy.personal_weekly_task_claims enable row level security;
revoke all on game_economy.personal_weekly_task_claims from public,anon,authenticated,service_role;

create function game_economy.personal_week_period_v1(p_at timestamptz)
returns date language sql immutable strict set search_path='' as $$
  select ((p_at at time zone 'UTC')::date - (extract(isodow from p_at at time zone 'UTC')::integer-1))
$$;
revoke all on function game_economy.personal_week_period_v1(timestamptz) from public,anon,authenticated,service_role;

create function public.game_personal_periodic_tap_tasks_status_v1()
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare
  actor uuid:=(select auth.uid()); balance_now bigint; now_at timestamptz:=clock_timestamp();
  day_start date; week_start date; enabled_at timestamptz; taps_today bigint; taps_week bigint;
  boosts_today bigint; login_claimed boolean; daily_taps_claimed boolean;
  daily_boost_claimed boolean; weekly_taps_claimed boolean;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated'); end if;
  select r.enabled_at into enabled_at from game_economy.personal_tap_task_rollout_v1 r where r.singleton;
  day_start:=game_economy.personal_daily_period_v1(now_at);
  week_start:=game_economy.personal_week_period_v1(now_at);
  select count(*) into taps_today from game_economy.personal_tap_request_receipts r
    where r.player=actor and r.created_at>=enabled_at
      and r.created_at>=(day_start::timestamp at time zone 'UTC')
      and r.created_at<((day_start+1)::timestamp at time zone 'UTC');
  select count(*) into taps_week from game_economy.personal_tap_request_receipts r
    where r.player=actor and r.created_at>=enabled_at
      and r.created_at>=(week_start::timestamp at time zone 'UTC')
      and r.created_at<((week_start+7)::timestamp at time zone 'UTC');
  select count(*) into boosts_today from game_economy.personal_tap_boost_requests r
    where r.player=actor and r.created_at>=enabled_at
      and r.created_at>=(day_start::timestamp at time zone 'UTC')
      and r.created_at<((day_start+1)::timestamp at time zone 'UTC');
  select exists(select 1 from game_economy.personal_daily_task_claims c where c.player=actor and c.task_id='daily_login' and c.period_start=day_start),
         exists(select 1 from game_economy.personal_daily_task_claims c where c.player=actor and c.task_id='daily_confirmed_taps_1000' and c.period_start=day_start),
         exists(select 1 from game_economy.personal_daily_task_claims c where c.player=actor and c.task_id='daily_boost' and c.period_start=day_start),
         exists(select 1 from game_economy.personal_weekly_task_claims c where c.player=actor and c.task_id='weekly_confirmed_taps_15000' and c.period_start=week_start)
    into login_claimed,daily_taps_claimed,daily_boost_claimed,weekly_taps_claimed;
  return jsonb_build_object('enabled',true,'balance',balance_now,'server_time',now_at,
    'day_start',day_start,'day_ends_at',((day_start+1)::timestamp at time zone 'UTC'),
    'week_start',week_start,'week_ends_at',((week_start+7)::timestamp at time zone 'UTC'),
    'confirmed_taps_today',taps_today,'confirmed_taps_week',taps_week,'boosts_today',boosts_today,
    'daily_login_claimed',login_claimed,'daily_taps_claimed',daily_taps_claimed,
    'daily_boost_claimed',daily_boost_claimed,'weekly_taps_claimed',weekly_taps_claimed,
    'source','server_confirmed_receipts','reward_power_level',1);
end $$;
revoke all on function public.game_personal_periodic_tap_tasks_status_v1() from public,anon;
grant execute on function public.game_personal_periodic_tap_tasks_status_v1() to authenticated;

create function public.game_personal_claim_periodic_tap_task_v1(p_task_id text)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare
  actor uuid:=(select auth.uid()); balance_now bigint; now_at timestamptz:=clock_timestamp();
  day_start date; week_start date; enabled_at timestamptz; progress bigint; goal bigint; reward bigint;
  reward_period date; wallet_result jsonb; operation_key uuid; prior_balance bigint;
  daily_prior game_economy.personal_daily_task_claims%rowtype;
  weekly_prior game_economy.personal_weekly_task_claims%rowtype; replayed boolean:=false;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_task_id is null or p_task_id not in ('daily_confirmed_taps_1000','daily_boost','weekly_confirmed_taps_15000') then
    raise exception 'Unknown server task' using errcode='22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor for update;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated'); end if;
  select r.enabled_at into enabled_at from game_economy.personal_tap_task_rollout_v1 r where r.singleton;
  day_start:=game_economy.personal_daily_period_v1(now_at);
  week_start:=game_economy.personal_week_period_v1(now_at);
  if p_task_id='daily_confirmed_taps_1000' then
    goal:=1000; reward:=3000; reward_period:=day_start;
    select count(*) into progress from game_economy.personal_tap_request_receipts r
      where r.player=actor and r.created_at>=enabled_at
        and r.created_at>=(day_start::timestamp at time zone 'UTC')
        and r.created_at<((day_start+1)::timestamp at time zone 'UTC');
    select * into daily_prior from game_economy.personal_daily_task_claims c
      where c.player=actor and c.task_id=p_task_id and c.period_start=day_start;
    replayed:=found;
  elsif p_task_id='daily_boost' then
    goal:=1; reward:=750; reward_period:=day_start;
    select count(*) into progress from game_economy.personal_tap_boost_requests r
      where r.player=actor and r.created_at>=enabled_at
        and r.created_at>=(day_start::timestamp at time zone 'UTC')
        and r.created_at<((day_start+1)::timestamp at time zone 'UTC');
    select * into daily_prior from game_economy.personal_daily_task_claims c
      where c.player=actor and c.task_id=p_task_id and c.period_start=day_start;
    replayed:=found;
  else
    goal:=15000; reward:=12000; reward_period:=week_start;
    select count(*) into progress from game_economy.personal_tap_request_receipts r
      where r.player=actor and r.created_at>=enabled_at
        and r.created_at>=(week_start::timestamp at time zone 'UTC')
        and r.created_at<((week_start+7)::timestamp at time zone 'UTC');
    select * into weekly_prior from game_economy.personal_weekly_task_claims c
      where c.player=actor and c.task_id=p_task_id and c.period_start=week_start;
    replayed:=found;
  end if;
  if replayed then
    if p_task_id='weekly_confirmed_taps_15000' then prior_balance:=weekly_prior.balance_after;
    else prior_balance:=daily_prior.balance_after; end if;
    return jsonb_build_object('enabled',true,'claimed',true,'replayed',true,'task_id',p_task_id,
      'period_start',reward_period,'progress',progress,'goal',goal,'reward_coins',reward,
      'balance',balance_now,'receipt_balance',prior_balance,'server_time',now_at);
  end if;
  if progress<goal then raise exception 'Server task threshold is not reached' using errcode='22023'; end if;
  operation_key:=md5('personal-periodic-task-v1:'||actor::text||':'||p_task_id||':'||reward_period::text)::uuid;
  wallet_result:=game_economy.apply_personal_wallet_bigint_v1(actor,operation_key,'credit',reward,'gameplay');
  if coalesce((wallet_result->>'replayed')::boolean,false) then
    raise exception 'Task wallet operation exists without a receipt' using errcode='55000';
  end if;
  balance_now:=(wallet_result->>'balance')::bigint;
  if p_task_id='weekly_confirmed_taps_15000' then
    insert into game_economy.personal_weekly_task_claims(player,task_id,period_start,reward_coins,balance_after)
      values(actor,p_task_id,week_start,reward,balance_now);
  else
    insert into game_economy.personal_daily_task_claims(player,task_id,period_start,reward_coins,balance_after)
      values(actor,p_task_id,day_start,reward,balance_now);
  end if;
  return jsonb_build_object('enabled',true,'claimed',true,'replayed',false,'task_id',p_task_id,
    'period_start',reward_period,'progress',progress,'goal',goal,'reward_coins',reward,
    'balance',balance_now,'server_time',now_at,'reward_power_level',1);
end $$;
revoke all on function public.game_personal_claim_periodic_tap_task_v1(text) from public,anon;
grant execute on function public.game_personal_claim_periodic_tap_task_v1(text) to authenticated;

commit;
