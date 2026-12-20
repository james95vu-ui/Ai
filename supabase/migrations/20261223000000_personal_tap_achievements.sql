-- Claim tap milestones only from the server's confirmed lifetime tap score.
begin;

create table game_economy.personal_tap_achievement_claims (
  player uuid not null references auth.users(id) on delete cascade,
  goal integer not null check (goal in (100,1000,10000,50000,100000)),
  reward_coins bigint not null check (reward_coins = goal::bigint * 2),
  balance_after bigint not null check (balance_after >= 0),
  created_at timestamptz not null default clock_timestamp(),
  primary key (player,goal)
);
alter table game_economy.personal_tap_achievement_claims enable row level security;
revoke all on game_economy.personal_tap_achievement_claims from public,anon,authenticated,service_role;

create function public.game_personal_tap_achievements_status_v1()
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());balance_now bigint;confirmed_taps bigint:=0;claimed jsonb;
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
  select coalesce((select taps from tycoon.tap_scores where player=actor),0) into confirmed_taps;
  select coalesce(jsonb_agg(goal order by goal),'[]'::jsonb) into claimed
    from game_economy.personal_tap_achievement_claims where player=actor;
  return jsonb_build_object('enabled',true,'balance',balance_now,
    'confirmed_taps',confirmed_taps,'claimed_goals',claimed,'source','server_confirmed_taps');
end $$;
revoke all on function public.game_personal_tap_achievements_status_v1() from public,anon;
grant execute on function public.game_personal_tap_achievements_status_v1() to authenticated;

create function public.game_personal_tap_achievement_claim_v1(p_goal integer)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());balance_now bigint;confirmed_taps bigint:=0;
  prior game_economy.personal_tap_achievement_claims%rowtype;reward bigint;operation_key uuid;wallet_result jsonb;claimed jsonb;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_goal is null or p_goal not in (100,1000,10000,50000,100000) then
    raise exception 'Unknown tap achievement' using errcode='22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor for update;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated'); end if;
  select coalesce((select taps from tycoon.tap_scores where player=actor),0) into confirmed_taps;
  select * into prior from game_economy.personal_tap_achievement_claims
    where player=actor and goal=p_goal;
  if found then
    select coalesce(jsonb_agg(goal order by goal),'[]'::jsonb) into claimed
      from game_economy.personal_tap_achievement_claims where player=actor;
    return jsonb_build_object('enabled',true,'claimed',true,'replayed',true,'goal',p_goal,
      'reward_coins',prior.reward_coins,'balance',balance_now,'confirmed_taps',confirmed_taps,'claimed_goals',claimed);
  end if;
  if confirmed_taps<p_goal then
    raise exception 'Tap achievement is not reached' using errcode='22023';
  end if;
  reward:=p_goal::bigint*2;
  operation_key:=md5('personal-tap-achievement-v1:'||actor::text||':'||p_goal::text)::uuid;
  wallet_result:=game_economy.apply_personal_wallet_bigint_v1(actor,operation_key,'credit',reward,'gameplay');
  if coalesce((wallet_result->>'replayed')::boolean,false) then
    raise exception 'Achievement wallet operation exists without a claim receipt' using errcode='55000';
  end if;
  balance_now:=(wallet_result->>'balance')::bigint;
  insert into game_economy.personal_tap_achievement_claims(player,goal,reward_coins,balance_after)
    values(actor,p_goal,reward,balance_now);
  select coalesce(jsonb_agg(goal order by goal),'[]'::jsonb) into claimed
    from game_economy.personal_tap_achievement_claims where player=actor;
  return jsonb_build_object('enabled',true,'claimed',true,'replayed',false,'goal',p_goal,
    'reward_coins',reward,'balance',balance_now,'confirmed_taps',confirmed_taps,'claimed_goals',claimed);
end $$;
revoke all on function public.game_personal_tap_achievement_claim_v1(integer) from public,anon;
grant execute on function public.game_personal_tap_achievement_claim_v1(integer) to authenticated;

commit;
