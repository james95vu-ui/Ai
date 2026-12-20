-- Add the legacy ordinary-manager contract as a separate, server-owned pool.
-- Specialist construction managers and old local saves are deliberately untouched.
begin;

do $$
begin
  if to_regclass('tycoon.tap_scores') is null
     or not exists(select 1 from pg_attribute where attrelid=to_regclass('tycoon.tap_scores') and attname='player' and not attisdropped and atttypid='uuid'::regtype)
     or not exists(select 1 from pg_attribute where attrelid=to_regclass('tycoon.tap_scores') and attname='taps' and not attisdropped and atttypid='bigint'::regtype) then
    raise exception 'Authoritative bigint tap score table is unavailable' using errcode='55000';
  end if;
end $$;

create table game_economy.personal_ordinary_manager_state_v1 (
  player uuid primary key references auth.users(id) on delete cascade,
  manager_count smallint not null default 0 check(manager_count between 0 and 10),
  last_settled_at timestamptz not null default clock_timestamp(),
  last_claim_at timestamptz not null default clock_timestamp(),
  pending_coins bigint not null default 0 check(pending_coins>=0),
  fractional_numerator bigint not null default 0 check(fractional_numerator between 0 and 3599999999),
  updated_at timestamptz not null default clock_timestamp()
);
alter table game_economy.personal_ordinary_manager_state_v1 enable row level security;
revoke all on game_economy.personal_ordinary_manager_state_v1 from public,anon,authenticated,service_role;

create table game_economy.personal_ordinary_manager_requests_v1 (
  player uuid not null references auth.users(id) on delete cascade,
  request_id uuid not null,
  action text not null check(action in ('hire','claim')),
  charged bigint not null default 0 check(charged>=0),
  amount bigint not null default 0 check(amount>=0),
  manager_count_after smallint not null check(manager_count_after between 0 and 10),
  confirmed_taps_at_action bigint not null check(confirmed_taps_at_action>=0),
  balance_after bigint not null check(balance_after>=0),
  created_at timestamptz not null default clock_timestamp(),
  primary key(player,request_id)
);
alter table game_economy.personal_ordinary_manager_requests_v1 enable row level security;
revoke all on game_economy.personal_ordinary_manager_requests_v1 from public,anon,authenticated,service_role;

create function public.game_personal_ordinary_managers_status_v1()
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());enabled_now boolean;balance_now bigint;tap_count bigint:=0;
  state_row game_economy.personal_ordinary_manager_state_v1%rowtype;now_at timestamptz:=clock_timestamp();
  accrual_start timestamptz;accrual_end timestamptz;elapsed_microseconds bigint:=0;earned_numerator bigint:=0;
  earned_coins bigint:=0;claimable_now bigint:=0;manager_count_now integer:=0;remainder_now integer:=0;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not(coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers')?'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  select enabled into enabled_now from game_economy.personal_wallet_bigint_rollout where singleton;
  if not coalesce(enabled_now,false)
    or not exists(select 1 from game_economy.personal_wallet_bigint_ready_players where player=actor) then
    return jsonb_build_object('enabled',false,'error','server_wallet_not_enabled');
  end if;
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor;
  if balance_now is null then return jsonb_build_object('enabled',false,'error','server_wallet_not_enabled');end if;
  select coalesce(taps,0) into tap_count from tycoon.tap_scores where player=actor;
  tap_count:=coalesce(tap_count,0);
  select * into state_row from game_economy.personal_ordinary_manager_state_v1 where player=actor;
  if found then
    manager_count_now:=state_row.manager_count;remainder_now:=state_row.fractional_numerator;
    accrual_start:=greatest(state_row.last_settled_at,state_row.last_claim_at);
    accrual_end:=least(now_at,state_row.last_claim_at+interval '24 hours');
    elapsed_microseconds:=greatest(0,floor(extract(epoch from (accrual_end-accrual_start))*1000000))::bigint;
    earned_numerator:=elapsed_microseconds*manager_count_now::bigint*120+remainder_now;
    earned_coins:=earned_numerator/3600000000;
    claimable_now:=state_row.pending_coins+earned_coins;
  end if;
  return jsonb_build_object('enabled',true,'balance',balance_now,'manager_count',manager_count_now,
    'confirmed_taps',tap_count,'taps_required',1000,'max_managers',10,
    'next_price',case when manager_count_now<10 then (manager_count_now+1)::bigint*(manager_count_now+1)*10000 else 0 end,
    'hourly_rate',manager_count_now::bigint*120,'claimable',claimable_now,
    'source','server_ordinary_manager_pool_v1');
end $$;
revoke all on function public.game_personal_ordinary_managers_status_v1() from public,anon;
grant execute on function public.game_personal_ordinary_managers_status_v1() to authenticated;

create function public.game_personal_ordinary_managers_action_v1(p_action text,p_request uuid)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());enabled_now boolean;balance_now bigint;tap_count bigint:=0;
  now_at timestamptz;state_row game_economy.personal_ordinary_manager_state_v1%rowtype;
  prior game_economy.personal_ordinary_manager_requests_v1%rowtype;
  next_count integer;price_now bigint:=0;charged_now bigint:=0;amount_now bigint:=0;
  accrual_start timestamptz;accrual_end timestamptz;elapsed_microseconds bigint:=0;earned_numerator bigint:=0;
  earned_coins bigint:=0;next_remainder bigint:=0;claimable_now bigint:=0;wallet_result jsonb;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not(coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers')?'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_action is null or p_action not in ('hire','claim') or p_request is null
    or substring(p_request::text from 15 for 1)<>'4'
    or substring(p_request::text from 20 for 1) not in ('8','9','a','b') then
    raise exception 'A UUIDv4 manager request and supported action are required' using errcode='22023';
  end if;

  -- Match tap, specialist purchase/income, wallet and cutover lock ordering.
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select enabled into enabled_now from game_economy.personal_wallet_bigint_rollout where singleton for share;
  if not coalesce(enabled_now,false)
    or not exists(select 1 from game_economy.personal_wallet_bigint_ready_players where player=actor) then
    return jsonb_build_object('enabled',false,'error','server_wallet_not_enabled');
  end if;
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor for update;
  if balance_now is null then return jsonb_build_object('enabled',false,'error','server_wallet_not_enabled');end if;
  select coalesce(taps,0) into tap_count from tycoon.tap_scores where player=actor;
  tap_count:=coalesce(tap_count,0);
  now_at:=clock_timestamp();
  select * into prior from game_economy.personal_ordinary_manager_requests_v1 where player=actor and request_id=p_request;
  if found then
    if prior.action<>p_action then raise exception 'Request id already used for another manager action' using errcode='22023';end if;
    select * into state_row from game_economy.personal_ordinary_manager_state_v1 where player=actor;
    accrual_start:=greatest(state_row.last_settled_at,state_row.last_claim_at);
    accrual_end:=least(now_at,state_row.last_claim_at+interval '24 hours');
    elapsed_microseconds:=greatest(0,floor(extract(epoch from (accrual_end-accrual_start))*1000000))::bigint;
    earned_numerator:=elapsed_microseconds*state_row.manager_count::bigint*120+state_row.fractional_numerator;
    claimable_now:=state_row.pending_coins+earned_numerator/3600000000;
    return jsonb_build_object('enabled',true,'action',p_action,'request',p_request,'replayed',true,
      'balance',balance_now,'manager_count',state_row.manager_count,'confirmed_taps',tap_count,
      'hourly_rate',state_row.manager_count::bigint*120,'claimable',claimable_now,
      'charged',prior.charged,'price',prior.charged,'amount',prior.amount,
      'manager_count_after',prior.manager_count_after,'confirmed_taps_at_action',prior.confirmed_taps_at_action);
  end if;
  -- Prevent a nonce from replaying a different wallet source/action.
  if exists(select 1 from game_economy.personal_wallet_bigint_operations where player=actor and operation_key=p_request) then
    raise exception 'Request id already belongs to another personal-wallet operation' using errcode='22023';
  end if;
  insert into game_economy.personal_ordinary_manager_state_v1(player,last_settled_at,last_claim_at)
    values(actor,now_at,now_at) on conflict(player) do nothing;
  select * into state_row from game_economy.personal_ordinary_manager_state_v1 where player=actor for update;

  accrual_start:=greatest(state_row.last_settled_at,state_row.last_claim_at);
  accrual_end:=least(now_at,state_row.last_claim_at+interval '24 hours');
  elapsed_microseconds:=greatest(0,floor(extract(epoch from (accrual_end-accrual_start))*1000000))::bigint;
  earned_numerator:=elapsed_microseconds*state_row.manager_count::bigint*120+state_row.fractional_numerator;
  earned_coins:=earned_numerator/3600000000;
  next_remainder:=earned_numerator%3600000000;
  claimable_now:=state_row.pending_coins+earned_coins;
  next_count:=state_row.manager_count;

  if p_action='hire' then
    if state_row.manager_count>=10 then raise exception 'Ordinary manager limit reached' using errcode='22023';end if;
    if tap_count<1000 then raise exception 'At least 1000 confirmed server taps are required' using errcode='22023';end if;
    next_count:=state_row.manager_count+1;
    price_now:=next_count::bigint*next_count::bigint*10000;
    if balance_now<price_now then raise exception 'Insufficient server wallet balance' using errcode='23514';end if;
    wallet_result:=game_economy.apply_personal_wallet_bigint_v1(actor,p_request,'debit',price_now,'manager');
    balance_now:=(wallet_result->>'balance')::bigint;
    charged_now:=price_now;
    update game_economy.personal_ordinary_manager_state_v1 set manager_count=next_count,
      last_settled_at=now_at,pending_coins=claimable_now,fractional_numerator=next_remainder,updated_at=now_at
      where player=actor;
  else
    amount_now:=claimable_now;
    if amount_now>0 then
      wallet_result:=game_economy.apply_personal_wallet_bigint_v1(actor,p_request,'credit',amount_now,'manager');
      balance_now:=(wallet_result->>'balance')::bigint;
    end if;
    update game_economy.personal_ordinary_manager_state_v1 set last_settled_at=now_at,last_claim_at=now_at,
      pending_coins=0,fractional_numerator=next_remainder,updated_at=now_at where player=actor;
    claimable_now:=0;
  end if;
  insert into game_economy.personal_ordinary_manager_requests_v1(player,request_id,action,charged,amount,
    manager_count_after,confirmed_taps_at_action,balance_after)
    values(actor,p_request,p_action,charged_now,amount_now,next_count,tap_count,balance_now);
  return jsonb_build_object('enabled',true,'action',p_action,'request',p_request,'replayed',false,
    'balance',balance_now,'manager_count',next_count,'confirmed_taps',tap_count,
    'hourly_rate',next_count::bigint*120,'claimable',claimable_now,
    'charged',charged_now,'price',price_now,'amount',amount_now,
    'manager_count_after',next_count,'confirmed_taps_at_action',tap_count);
end $$;
revoke all on function public.game_personal_ordinary_managers_action_v1(text,uuid) from public,anon;
grant execute on function public.game_personal_ordinary_managers_action_v1(text,uuid) to authenticated;

commit;
