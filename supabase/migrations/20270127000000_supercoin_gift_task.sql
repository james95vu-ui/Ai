begin;

-- A one-time personal achievement, based solely on settled outgoing transfers.
create function game_economy.super_gift_task_key_v1(p_actor uuid)
returns uuid language sql immutable strict set search_path='' as $$
  select md5('super-gift-achievement-v1:'||p_actor::text)::uuid
$$;
create function game_economy.super_gift_task_progress_v1(p_actor uuid)
returns bigint language sql stable strict set search_path='' as $$
  select least(1000,coalesce(sum(amount),0)) from game_economy.super_gift_receipts_v1
    where sender=p_actor and recipient<>p_actor
$$;
create function game_economy.claim_super_gift_task_v1()
returns jsonb language plpgsql security invoker set search_path='' as $$
declare
  actor uuid:=tycoon.private_build_actor();
  operation uuid:=game_economy.super_gift_task_key_v1(actor);
  paid bigint;
  balance_now bigint;
  result jsonb;
begin
  perform public.game_assert_gameplay_allowed();
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  if not exists(select 1 from game_economy.personal_wallet_bigint_rollout where singleton and enabled) then
    return jsonb_build_object('enabled',false,'error','wallet_unavailable');
  end if;
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor;
  if not found then return jsonb_build_object('enabled',false,'error','wallet_unavailable'); end if;
  select amount into paid from game_economy.personal_wallet_bigint_operations where player=actor and operation_key=operation;
  if paid is not null then
    return jsonb_build_object('enabled',true,'claimed',true,'replayed',true,
      'task_id','gift_supercoins_1000','balance',balance_now::text,'reward_coins',paid);
  end if;
  if game_economy.super_gift_task_progress_v1(actor)<1000 then
    return jsonb_build_object('enabled',true,'claimed',false,'error','goal_not_reached');
  end if;
  result:=game_economy.credit_personal_reward_v1(actor,operation,3000,'achievement');
  return jsonb_build_object('enabled',true,'claimed',true,'replayed',false,
    'task_id','gift_supercoins_1000','balance',result->>'balance','reward_coins',result->'amount');
end $$;

revoke all on function game_economy.super_gift_task_key_v1(uuid),game_economy.super_gift_task_progress_v1(uuid),
  game_economy.claim_super_gift_task_v1() from public,anon,authenticated,service_role;

CREATE OR REPLACE FUNCTION public.game_super_gift_verify_v1(p_nickname text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  actor uuid:=tycoon.private_build_actor();
  target record;
  balance_now bigint;
  sent numeric;
  earned numeric;
  rank_index integer;
  city_name text;
  confirmation uuid;
  clean_name text:=lower(btrim(p_nickname));
  state jsonb;
begin
  perform public.game_assert_gameplay_allowed();
  if not exists(select 1 from game_economy.personal_wallet_bigint where player=actor) then
    return jsonb_build_object('ok',false,'error','wallet_unavailable');
  end if;
  select balance into balance_now from game_economy.server_super_coin_wallet_v1 where player=actor;
  select coalesce(sum(amount),0) into sent from game_economy.super_gift_receipts_v1
    where sender=actor and utc_day=(statement_timestamp() at time zone 'UTC')::date;
  state:=jsonb_build_object('ok',true,'super_balance',coalesce(balance_now,0)::text,'remaining',greatest(0,1000-sent));
  if p_nickname is null then return state; end if;
  if clean_name='' or char_length(clean_name)>32 then return jsonb_build_object('ok',false,'error','invalid_nickname'); end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select p.player,p.nickname,p.avatar_id into target from public.game_player_profiles p
    where lower(btrim(p.nickname))=clean_name
      and exists(select 1 from game_economy.personal_wallet_bigint w where w.player=p.player);
  if not found then return jsonb_build_object('ok',false,'error','not_found'); end if;
  select coalesce(sum(amount),0) into earned from game_economy.personal_wallet_bigint_operations
    where player=target.player and operation_kind='credit';
  select attained_rank_index into rank_index from game_economy.personal_wallet_reward_rank where player=target.player;
  select city into city_name from public.city_members where user_id=target.player limit 1;
  if target.player<>actor then
    confirmation:=gen_random_uuid();
  insert into game_economy.super_gift_verified_v1 as v(sender,recipient,ticket,nickname,expires_at)
    values(actor,target.player,confirmation,target.nickname,clock_timestamp()+interval '10 minutes')
    on conflict(sender) do update set recipient=excluded.recipient,ticket=excluded.ticket,
      nickname=excluded.nickname,expires_at=excluded.expires_at;
  end if;
  return state||jsonb_build_object('ticket',confirmation,'recipient',jsonb_build_object(
    'is_self',target.player=actor,'nickname',target.nickname,'avatar_id',target.avatar_id,'city',coalesce(city_name,''),
    'rank_index',coalesce(rank_index,0),'level',least(20,1+floor(sqrt(greatest(0,earned)/10000)))::integer));
end $function$;

CREATE OR REPLACE FUNCTION public.game_personal_periodic_tap_tasks_status_v1()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare who uuid:=auth.uid();result jsonb;balance_now bigint;rank_now smallint;mult smallint;gift_paid bigint;
begin
  result:=public.game_personal_periodic_tap_tasks_status_unranked_v1();
  if coalesce((result->>'enabled')::boolean,false)=false then return result; end if;
  balance_now:=(result->>'balance')::bigint;
  select attained_rank_index into rank_now from game_economy.personal_wallet_reward_rank where player=who;
  rank_now:=coalesce(rank_now,0);mult:=rank_now+1;
  select amount into gift_paid from game_economy.personal_wallet_bigint_operations
    where player=who and operation_key=game_economy.super_gift_task_key_v1(who);
  return result||jsonb_build_object('current_rank_index',game_economy.personal_reward_rank_for_balance_v1(balance_now),
    'attained_rank_index',rank_now,'reward_multiplier',mult,'reward_source','highest_server_attained_rank',
    'daily_login_base_reward',500,'daily_login_reward',500*mult,
    'daily_taps_base_reward',3000,'daily_taps_reward',3000*mult,
    'daily_boost_base_reward',750,'daily_boost_reward',750*mult,
    'weekly_taps_base_reward',12000,'weekly_taps_reward',12000*mult,
    'gift_supercoins_progress',case when gift_paid is not null then 1000 else game_economy.super_gift_task_progress_v1(who) end,
    'gift_supercoins_claimed',gift_paid is not null,'gift_supercoins_reward',coalesce(gift_paid,3000*mult));
end $function$;

CREATE OR REPLACE FUNCTION public.game_personal_claim_periodic_tap_task_v1(p_task_id text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare who uuid:=auth.uid();result jsonb;period date;op uuid;
begin
  if p_task_id='gift_supercoins_1000' then return game_economy.claim_super_gift_task_v1(); end if;
  result:=public.game_personal_claim_periodic_tap_task_unranked_v1(p_task_id);
  period:=(result->>'period_start')::date;
  op:=md5('personal-periodic-task-v1:'||who::text||':'||p_task_id||':'||period::text)::uuid;
  return game_economy.personal_reward_response_v1(result,who,op,case when p_task_id like 'weekly_%' then 'weekly_task' else 'daily_task' end);
end $function$;

commit;
