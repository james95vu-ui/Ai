-- Trusted attained-rank reward multiplier for personal event rewards.
-- Additive and opt-in: wallet rollout remains disabled; no existing wallet is reset.
begin;

create table game_economy.personal_wallet_reward_rank (
  player uuid primary key references auth.users(id) on delete cascade,
  attained_rank_index smallint not null check(attained_rank_index between 0 and 10),
  updated_at timestamptz not null default clock_timestamp()
);
alter table game_economy.personal_wallet_reward_rank enable row level security;
revoke all on game_economy.personal_wallet_reward_rank from public,anon,authenticated,service_role;

create function game_economy.personal_reward_rank_for_balance_v1(p_balance bigint)
returns smallint language sql immutable strict set search_path='' as $$
  select case
    when p_balance>=18000000000 then 10
    when p_balance>=1000000000 then 9
    when p_balance>=100000000 then 8
    when p_balance>=50000000 then 7
    when p_balance>=10000000 then 6
    when p_balance>=2000000 then 5
    when p_balance>=1000000 then 4
    when p_balance>=100000 then 3
    when p_balance>=25000 then 2
    when p_balance>=5000 then 1 else 0 end::smallint
$$;
revoke all on function game_economy.personal_reward_rank_for_balance_v1(bigint) from public,anon,authenticated,service_role;

-- Seed only from trusted server balances; this is not a claim about historical local progress.
insert into game_economy.personal_wallet_reward_rank(player,attained_rank_index)
select player,game_economy.personal_reward_rank_for_balance_v1(balance)
from game_economy.personal_wallet_bigint
on conflict(player) do nothing;

create function game_economy.personal_wallet_reward_rank_sync_v1()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  insert into game_economy.personal_wallet_reward_rank(player,attained_rank_index,updated_at)
    values(new.player,game_economy.personal_reward_rank_for_balance_v1(new.balance),clock_timestamp())
  on conflict(player) do update set
    attained_rank_index=greatest(game_economy.personal_wallet_reward_rank.attained_rank_index,excluded.attained_rank_index),
    updated_at=case when excluded.attained_rank_index>game_economy.personal_wallet_reward_rank.attained_rank_index
      then clock_timestamp() else game_economy.personal_wallet_reward_rank.updated_at end;
  return new;
end $$;
revoke all on function game_economy.personal_wallet_reward_rank_sync_v1() from public,anon,authenticated,service_role;
create trigger personal_wallet_reward_rank_sync_v1
  after insert or update of balance on game_economy.personal_wallet_bigint
  for each row execute function game_economy.personal_wallet_reward_rank_sync_v1();

alter table game_economy.personal_wallet_bigint_operations
  add column base_amount bigint,
  add column reward_rank_index smallint,
  add column reward_multiplier smallint,
  add column reward_category text;
update game_economy.personal_wallet_bigint_operations
set base_amount=amount,reward_rank_index=0,reward_multiplier=1
where base_amount is null;
alter table game_economy.personal_wallet_bigint_operations
  add constraint personal_wallet_reward_rank_valid check(reward_rank_index is null or reward_rank_index between 0 and 10),
  add constraint personal_wallet_reward_multiplier_valid check(reward_multiplier is null or reward_multiplier between 1 and 11),
  add constraint personal_wallet_reward_amount_valid check(base_amount is null or amount=base_amount*coalesce(reward_multiplier,1));

-- Keep the existing service-only API. Only gameplay credits are rank-scaled;
-- confirmed taps, manager income, purchases, and contract wages retain their contracts.
create or replace function game_economy.apply_personal_wallet_bigint_v1(
  p_player uuid,p_request uuid,p_kind text,p_amount bigint,p_source text
) returns jsonb language plpgsql security definer set search_path='' as $$
declare balance_now bigint;next_balance bigint;prior game_economy.personal_wallet_bigint_operations%rowtype;
  rank_now smallint:=0;multiplier_now smallint:=1;actual_amount bigint;
begin
  if p_player is null or p_request is null or p_kind not in ('credit','debit') or p_amount is null or p_amount<=0 or p_source is null
    or p_source not in ('confirmed_tap','manager','gameplay','personal_transfer') and p_source not like 'specialist:%' then
    raise exception 'Invalid bigint wallet operation' using errcode='22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(p_player::text,239857));
  select * into prior from game_economy.personal_wallet_bigint_operations where player=p_player and operation_key=p_request;
  if found then
    if prior.operation_kind<>p_kind or coalesce(prior.base_amount,prior.amount)<>p_amount or prior.source<>p_source then
      raise exception 'Request id already used for another wallet operation' using errcode='22023';
    end if;
    return jsonb_build_object('applied',false,'replayed',true,'balance',prior.balance_after,
      'amount',prior.amount,'base_amount',coalesce(prior.base_amount,prior.amount),
      'reward_rank_index',coalesce(prior.reward_rank_index,0),
      'reward_multiplier',coalesce(prior.reward_multiplier,1),'reward_category',prior.reward_category);
  end if;
  select balance into balance_now from game_economy.personal_wallet_bigint where player=p_player for update;
  if not found then raise exception 'Bigint wallet is not enabled for this account' using errcode='55000'; end if;
  actual_amount:=p_amount;
  if p_kind='credit' and p_source='gameplay' then
    select attained_rank_index into rank_now from game_economy.personal_wallet_reward_rank where player=p_player for update;
    rank_now:=coalesce(rank_now,game_economy.personal_reward_rank_for_balance_v1(balance_now));
    multiplier_now:=rank_now+1;
    actual_amount:=p_amount*multiplier_now;
  end if;
  next_balance:=case when p_kind='credit' then balance_now+actual_amount else balance_now-actual_amount end;
  if next_balance<0 then raise exception 'Insufficient server wallet balance' using errcode='23514'; end if;
  if next_balance>9223372036854775807 then raise exception 'Server wallet limit reached' using errcode='22003'; end if;
  update game_economy.personal_wallet_bigint set balance=next_balance where player=p_player;
  insert into game_economy.personal_wallet_bigint_operations(player,operation_key,operation_kind,amount,balance_after,source,
      base_amount,reward_rank_index,reward_multiplier,reward_category)
    values(p_player,p_request,p_kind,actual_amount,next_balance,p_source,p_amount,
      case when p_kind='credit' and p_source='gameplay' then rank_now else null end,
      case when p_kind='credit' and p_source='gameplay' then multiplier_now else null end,
      case when p_kind='credit' and p_source='gameplay' then 'gameplay_event' else null end);
  return jsonb_build_object('applied',true,'replayed',false,'balance',next_balance,'amount',actual_amount,
    'base_amount',p_amount,'reward_rank_index',rank_now,'reward_multiplier',multiplier_now,
    'reward_category',case when p_kind='credit' and p_source='gameplay' then 'gameplay_event' else null end);
end $$;
revoke all on function game_economy.apply_personal_wallet_bigint_v1(uuid,uuid,text,bigint,text) from public,anon,authenticated;
grant execute on function game_economy.apply_personal_wallet_bigint_v1(uuid,uuid,text,bigint,text) to service_role;

-- Shared private entry point for all server-verified reward families, including future minigames.
create function game_economy.credit_personal_reward_v1(p_player uuid,p_request uuid,p_base bigint,p_category text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare result jsonb;
begin
  if p_category is null or p_category not in ('daily_task','weekly_task','achievement','chest','minigame') then
    raise exception 'Unsupported personal reward category' using errcode='22023';
  end if;
  result:=game_economy.apply_personal_wallet_bigint_v1(p_player,p_request,'credit',p_base,'gameplay');
  update game_economy.personal_wallet_bigint_operations
    set reward_category=p_category
    where player=p_player and operation_key=p_request and reward_category='gameplay_event';
  return result||jsonb_build_object('reward_category',p_category);
end $$;
revoke all on function game_economy.credit_personal_reward_v1(uuid,uuid,bigint,text) from public,anon,authenticated,service_role;

-- Preserve every prior receipt exactly; new scaled receipts are allowed their authoritative amount.
do $$
declare t text; c record;
begin
  foreach t in array array['personal_daily_task_claims','personal_weekly_task_claims','personal_tap_achievement_claims','personal_chest_requests'] loop
    for c in select conname from pg_constraint
      where conrelid=format('game_economy.%I',t)::regclass and contype='c'
        and pg_get_constraintdef(oid) ilike '%reward_coins%'
    loop
      execute format('alter table game_economy.%I drop constraint %I',t,c.conname);
    end loop;
  end loop;
end $$;
alter table game_economy.personal_daily_task_claims
  add column base_reward_coins bigint, add column reward_rank_index smallint, add column reward_multiplier smallint;
alter table game_economy.personal_weekly_task_claims
  add column base_reward_coins bigint, add column reward_rank_index smallint, add column reward_multiplier smallint;
alter table game_economy.personal_tap_achievement_claims
  add column base_reward_coins bigint, add column reward_rank_index smallint, add column reward_multiplier smallint;
alter table game_economy.personal_chest_requests
  add column base_reward_coins integer, add column reward_rank_index smallint, add column reward_multiplier smallint;
update game_economy.personal_daily_task_claims set base_reward_coins=reward_coins,reward_rank_index=0,reward_multiplier=1;
update game_economy.personal_weekly_task_claims set base_reward_coins=reward_coins,reward_rank_index=0,reward_multiplier=1;
update game_economy.personal_tap_achievement_claims set base_reward_coins=reward_coins,reward_rank_index=0,reward_multiplier=1;
update game_economy.personal_chest_requests set base_reward_coins=reward_coins,reward_rank_index=0,reward_multiplier=1;
alter table game_economy.personal_daily_task_claims add constraint personal_daily_reward_rank_receipt_check
  check(base_reward_coins>0 and reward_rank_index between 0 and 10 and reward_multiplier=reward_rank_index+1 and reward_coins=base_reward_coins*reward_multiplier);
alter table game_economy.personal_weekly_task_claims add constraint personal_weekly_reward_rank_receipt_check
  check(base_reward_coins>0 and reward_rank_index between 0 and 10 and reward_multiplier=reward_rank_index+1 and reward_coins=base_reward_coins*reward_multiplier);
alter table game_economy.personal_tap_achievement_claims add constraint personal_achievement_reward_rank_receipt_check
  check(base_reward_coins>0 and reward_rank_index between 0 and 10 and reward_multiplier=reward_rank_index+1 and reward_coins=base_reward_coins*reward_multiplier);
alter table game_economy.personal_chest_requests add constraint personal_chest_reward_rank_receipt_check
  check(base_reward_coins>0 and reward_rank_index between 0 and 10 and reward_multiplier=reward_rank_index+1 and reward_coins=base_reward_coins*reward_multiplier);

create function game_economy.personal_reward_receipt_rank_v1()
returns trigger language plpgsql security definer set search_path='' as $$
declare op_key uuid; op game_economy.personal_wallet_bigint_operations%rowtype;
begin
  if tg_table_name='personal_daily_task_claims' then
    if new.task_id='daily_login' then
      op_key:=md5('personal-daily-login-v1:'||new.player::text||':'||new.period_start::text)::uuid;
    else
      op_key:=md5('personal-periodic-task-v1:'||new.player::text||':'||new.task_id||':'||new.period_start::text)::uuid;
    end if;
  elsif tg_table_name='personal_weekly_task_claims' then
    op_key:=md5('personal-periodic-task-v1:'||new.player::text||':'||new.task_id||':'||new.period_start::text)::uuid;
  elsif tg_table_name='personal_tap_achievement_claims' then
    op_key:=md5('personal-tap-achievement-v1:'||new.player::text||':'||new.goal::text)::uuid;
  else
    op_key:=md5('personal-wallet-chest-v1:'||new.player::text||':'||new.request_id::text)::uuid;
  end if;
  select * into op from game_economy.personal_wallet_bigint_operations where player=new.player and operation_key=op_key;
  if not found or op.operation_kind<>'credit' or op.source<>'gameplay' then
    raise exception 'Ranked reward operation receipt is missing' using errcode='55000';
  end if;
  new.reward_coins:=op.amount;
  new.base_reward_coins:=coalesce(op.base_amount,op.amount);
  new.reward_rank_index:=coalesce(op.reward_rank_index,0);
  new.reward_multiplier:=coalesce(op.reward_multiplier,1);
  return new;
end $$;
revoke all on function game_economy.personal_reward_receipt_rank_v1() from public,anon,authenticated,service_role;
create trigger personal_daily_reward_rank_receipt before insert on game_economy.personal_daily_task_claims
  for each row execute function game_economy.personal_reward_receipt_rank_v1();
create trigger personal_weekly_reward_rank_receipt before insert on game_economy.personal_weekly_task_claims
  for each row execute function game_economy.personal_reward_receipt_rank_v1();
create trigger personal_achievement_reward_rank_receipt before insert on game_economy.personal_tap_achievement_claims
  for each row execute function game_economy.personal_reward_receipt_rank_v1();
create trigger personal_chest_reward_rank_receipt before insert on game_economy.personal_chest_requests
  for each row execute function game_economy.personal_reward_receipt_rank_v1();

create function game_economy.personal_reward_response_v1(p_result jsonb,p_player uuid,p_operation uuid,p_category text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare op game_economy.personal_wallet_bigint_operations%rowtype;
begin
  if p_result is null or coalesce((p_result->>'claimed')::boolean,(p_result->>'opened')::boolean,false)=false then return p_result; end if;
  select * into op from game_economy.personal_wallet_bigint_operations where player=p_player and operation_key=p_operation;
  if not found or op.source<>'gameplay' then return p_result; end if;
  update game_economy.personal_wallet_bigint_operations set reward_category=p_category
    where player=p_player and operation_key=p_operation;
  return p_result||jsonb_build_object('reward_coins',op.amount,'base_reward_coins',coalesce(op.base_amount,op.amount),
    'reward_rank_index',coalesce(op.reward_rank_index,0),'reward_multiplier',coalesce(op.reward_multiplier,1),
    'reward_category',coalesce(op.reward_category,p_category));
end $$;
revoke all on function game_economy.personal_reward_response_v1(jsonb,uuid,uuid,text) from public,anon,authenticated,service_role;

-- Preserve public RPC signatures while augmenting their server-authored response and receipt.
alter function public.game_personal_claim_daily_login_v1() rename to game_personal_claim_daily_login_unranked_v1;
revoke all on function public.game_personal_claim_daily_login_unranked_v1() from public,anon,authenticated;
create function public.game_personal_claim_daily_login_v1() returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare who uuid:=auth.uid();result jsonb;period date;op uuid;
begin
  result:=public.game_personal_claim_daily_login_unranked_v1();
  period:=(result->>'period_start')::date;
  op:=md5('personal-daily-login-v1:'||who::text||':'||period::text)::uuid;
  return game_economy.personal_reward_response_v1(result,who,op,'daily_task');
end $$;
revoke all on function public.game_personal_claim_daily_login_v1() from public,anon;
grant execute on function public.game_personal_claim_daily_login_v1() to authenticated;

alter function public.game_personal_claim_periodic_tap_task_v1(text) rename to game_personal_claim_periodic_tap_task_unranked_v1;
revoke all on function public.game_personal_claim_periodic_tap_task_unranked_v1(text) from public,anon,authenticated;
create function public.game_personal_claim_periodic_tap_task_v1(p_task_id text) returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare who uuid:=auth.uid();result jsonb;period date;op uuid;
begin
  result:=public.game_personal_claim_periodic_tap_task_unranked_v1(p_task_id);
  period:=(result->>'period_start')::date;
  op:=md5('personal-periodic-task-v1:'||who::text||':'||p_task_id||':'||period::text)::uuid;
  return game_economy.personal_reward_response_v1(result,who,op,case when p_task_id like 'weekly_%' then 'weekly_task' else 'daily_task' end);
end $$;
revoke all on function public.game_personal_claim_periodic_tap_task_v1(text) from public,anon;
grant execute on function public.game_personal_claim_periodic_tap_task_v1(text) to authenticated;

alter function public.game_personal_tap_achievement_claim_v1(integer) rename to game_personal_tap_achievement_claim_unranked_v1;
revoke all on function public.game_personal_tap_achievement_claim_unranked_v1(integer) from public,anon,authenticated;
create function public.game_personal_tap_achievement_claim_v1(p_goal integer) returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare who uuid:=auth.uid();result jsonb;op uuid;
begin
  result:=public.game_personal_tap_achievement_claim_unranked_v1(p_goal);
  op:=md5('personal-tap-achievement-v1:'||who::text||':'||p_goal::text)::uuid;
  return game_economy.personal_reward_response_v1(result,who,op,'achievement');
end $$;
revoke all on function public.game_personal_tap_achievement_claim_v1(integer) from public,anon;
grant execute on function public.game_personal_tap_achievement_claim_v1(integer) to authenticated;

alter function public.game_personal_open_chest_v1(uuid) rename to game_personal_open_chest_unranked_v1;
revoke all on function public.game_personal_open_chest_unranked_v1(uuid) from public,anon,authenticated;
create function public.game_personal_open_chest_v1(p_request uuid) returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare who uuid:=auth.uid();result jsonb;op uuid;
begin
  result:=public.game_personal_open_chest_unranked_v1(p_request);
  op:=md5('personal-wallet-chest-v1:'||who::text||':'||p_request::text)::uuid;
  return game_economy.personal_reward_response_v1(result,who,op,'chest');
end $$;
revoke all on function public.game_personal_open_chest_v1(uuid) from public,anon;
grant execute on function public.game_personal_open_chest_v1(uuid) to authenticated;

-- Status responses keep current/public rank distinct from monotonic earned rank.
alter function public.game_personal_periodic_tap_tasks_status_v1() rename to game_personal_periodic_tap_tasks_status_unranked_v1;
revoke all on function public.game_personal_periodic_tap_tasks_status_unranked_v1() from public,anon,authenticated;
create function public.game_personal_periodic_tap_tasks_status_v1() returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare who uuid:=auth.uid();result jsonb;balance_now bigint;rank_now smallint;mult smallint;
begin
  result:=public.game_personal_periodic_tap_tasks_status_unranked_v1();
  if coalesce((result->>'enabled')::boolean,false)=false then return result; end if;
  balance_now:=(result->>'balance')::bigint;
  select attained_rank_index into rank_now from game_economy.personal_wallet_reward_rank where player=who;
  rank_now:=coalesce(rank_now,0);mult:=rank_now+1;
  return result||jsonb_build_object('current_rank_index',game_economy.personal_reward_rank_for_balance_v1(balance_now),
    'attained_rank_index',rank_now,'reward_multiplier',mult,'reward_source','highest_server_attained_rank',
    'daily_login_base_reward',500,'daily_login_reward',500*mult,
    'daily_taps_base_reward',3000,'daily_taps_reward',3000*mult,
    'daily_boost_base_reward',750,'daily_boost_reward',750*mult,
    'weekly_taps_base_reward',12000,'weekly_taps_reward',12000*mult);
end $$;
revoke all on function public.game_personal_periodic_tap_tasks_status_v1() from public,anon;
grant execute on function public.game_personal_periodic_tap_tasks_status_v1() to authenticated;

alter function public.game_personal_daily_tasks_status_v1() rename to game_personal_daily_tasks_status_unranked_v1;
revoke all on function public.game_personal_daily_tasks_status_unranked_v1() from public,anon,authenticated;
create function public.game_personal_daily_tasks_status_v1() returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare who uuid:=auth.uid();result jsonb;balance_now bigint;rank_now smallint;mult smallint;
begin
  result:=public.game_personal_daily_tasks_status_unranked_v1();
  if coalesce((result->>'enabled')::boolean,false)=false then return result; end if;
  balance_now:=(result->>'balance')::bigint;
  select attained_rank_index into rank_now from game_economy.personal_wallet_reward_rank where player=who;
  rank_now:=coalesce(rank_now,0);mult:=rank_now+1;
  return result||jsonb_build_object('current_rank_index',game_economy.personal_reward_rank_for_balance_v1(balance_now),
    'attained_rank_index',rank_now,'reward_multiplier',mult,'reward_source','highest_server_attained_rank',
    'daily_login_base_reward',500,'daily_login_reward',500*mult);
end $$;
revoke all on function public.game_personal_daily_tasks_status_v1() from public,anon;
grant execute on function public.game_personal_daily_tasks_status_v1() to authenticated;

alter function public.game_personal_tap_achievements_status_v1() rename to game_personal_tap_achievements_status_unranked_v1;
revoke all on function public.game_personal_tap_achievements_status_unranked_v1() from public,anon,authenticated;
create function public.game_personal_tap_achievements_status_v1() returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare who uuid:=auth.uid();result jsonb;balance_now bigint;rank_now smallint;mult smallint;
begin
  result:=public.game_personal_tap_achievements_status_unranked_v1();
  if coalesce((result->>'enabled')::boolean,false)=false then return result; end if;
  balance_now:=(result->>'balance')::bigint;
  select attained_rank_index into rank_now from game_economy.personal_wallet_reward_rank where player=who;
  rank_now:=coalesce(rank_now,0);mult:=rank_now+1;
  return result||jsonb_build_object('current_rank_index',game_economy.personal_reward_rank_for_balance_v1(balance_now),
    'attained_rank_index',rank_now,'reward_multiplier',mult,'reward_source','highest_server_attained_rank');
end $$;
revoke all on function public.game_personal_tap_achievements_status_v1() from public,anon;
grant execute on function public.game_personal_tap_achievements_status_v1() to authenticated;

alter function public.game_personal_chest_status_v1() rename to game_personal_chest_status_unranked_v1;
revoke all on function public.game_personal_chest_status_unranked_v1() from public,anon,authenticated;
create function public.game_personal_chest_status_v1() returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare who uuid:=auth.uid();result jsonb;balance_now bigint;rank_now smallint;mult smallint;
begin
  result:=public.game_personal_chest_status_unranked_v1();
  if coalesce((result->>'enabled')::boolean,false)=false then return result; end if;
  balance_now:=(result->>'wallet_balance')::bigint;
  select attained_rank_index into rank_now from game_economy.personal_wallet_reward_rank where player=who;
  rank_now:=coalesce(rank_now,0);mult:=rank_now+1;
  return result||jsonb_build_object('current_rank_index',game_economy.personal_reward_rank_for_balance_v1(balance_now),
    'attained_rank_index',rank_now,'reward_multiplier',mult,'reward_source','highest_server_attained_rank',
    'chest_base_min',250,'chest_base_max',800,'chest_reward_min',250*mult,'chest_reward_max',800*mult);
end $$;
revoke all on function public.game_personal_chest_status_v1() from public,anon;
grant execute on function public.game_personal_chest_status_v1() to authenticated;

commit;
