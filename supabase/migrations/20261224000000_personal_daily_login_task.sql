-- UTC daily login reward for migrated personal bigint wallets.
begin;

create table game_economy.personal_daily_task_claims (
  player uuid not null references auth.users(id) on delete cascade,
  task_id text not null check (task_id='daily_login'),
  period_start date not null,
  reward_coins bigint not null check (reward_coins=500),
  balance_after bigint not null check (balance_after>=0),
  created_at timestamptz not null default clock_timestamp(),
  primary key(player,task_id,period_start)
);
alter table game_economy.personal_daily_task_claims enable row level security;
revoke all on game_economy.personal_daily_task_claims from public,anon,authenticated,service_role;

-- Internal helper enables exact UTC boundary tests and is never an RPC or client-supplied clock.
create function game_economy.personal_daily_period_v1(p_at timestamptz)
returns date language sql immutable strict set search_path='' as $$
  select (p_at at time zone 'UTC')::date
$$;
revoke all on function game_economy.personal_daily_period_v1(timestamptz) from public,anon,authenticated,service_role;

create function public.game_personal_daily_tasks_status_v1()
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());balance_now bigint;now_at timestamptz:=clock_timestamp();period_day date;claimed_now boolean;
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
  period_day:=game_economy.personal_daily_period_v1(now_at);
  select exists(select 1 from game_economy.personal_daily_task_claims c
    where c.player=actor and c.task_id='daily_login' and c.period_start=period_day) into claimed_now;
  return jsonb_build_object('enabled',true,'balance',balance_now,'period_start',period_day,
    'period_ends_at',((period_day+1)::timestamp at time zone 'UTC'),'server_time',now_at,
    'daily_login_claimed',claimed_now,'source','server_utc_day');
end $$;
revoke all on function public.game_personal_daily_tasks_status_v1() from public,anon;
grant execute on function public.game_personal_daily_tasks_status_v1() to authenticated;

create function public.game_personal_claim_daily_login_v1()
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());balance_now bigint;now_at timestamptz:=clock_timestamp();period_day date;
  prior game_economy.personal_daily_task_claims%rowtype;wallet_result jsonb;operation_key uuid;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor for update;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated'); end if;
  period_day:=game_economy.personal_daily_period_v1(now_at);
  select * into prior from game_economy.personal_daily_task_claims c
    where c.player=actor and c.task_id='daily_login' and c.period_start=period_day;
  if found then
    return jsonb_build_object('enabled',true,'claimed',true,'replayed',true,'task_id','daily_login',
      'period_start',period_day,'period_ends_at',((period_day+1)::timestamp at time zone 'UTC'),
      'reward_coins',prior.reward_coins,'balance',balance_now,'server_time',now_at);
  end if;
  operation_key:=md5('personal-daily-login-v1:'||actor::text||':'||period_day::text)::uuid;
  wallet_result:=game_economy.apply_personal_wallet_bigint_v1(actor,operation_key,'credit',500,'gameplay');
  if coalesce((wallet_result->>'replayed')::boolean,false) then
    raise exception 'Daily wallet operation exists without a task receipt' using errcode='55000';
  end if;
  balance_now:=(wallet_result->>'balance')::bigint;
  insert into game_economy.personal_daily_task_claims(player,task_id,period_start,reward_coins,balance_after)
    values(actor,'daily_login',period_day,500,balance_now);
  return jsonb_build_object('enabled',true,'claimed',true,'replayed',false,'task_id','daily_login',
    'period_start',period_day,'period_ends_at',((period_day+1)::timestamp at time zone 'UTC'),
    'reward_coins',500,'balance',balance_now,'server_time',now_at);
end $$;
revoke all on function public.game_personal_claim_daily_login_v1() from public,anon;
grant execute on function public.game_personal_claim_daily_login_v1() to authenticated;

commit;
