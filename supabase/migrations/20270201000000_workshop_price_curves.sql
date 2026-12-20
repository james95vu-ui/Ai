begin;

-- Keep the first workshop affordable; increase the premium as the player opens more slots.
create function game_economy.workshop_open_base_price_v1(slot integer)
returns bigint language sql immutable strict set search_path = '' as $$
  select slot::bigint * slot * 10000 * (1000 + 40*(slot-1) + 6*(slot-1)*(slot-2)) / 1000;
$$;

-- Alternate cheap starts, balanced progression and cheaper final upgrades.
-- Prices are in ordinary coins. The shared wallet flow applies the rank multiplier.
create function game_economy.workshop_upgrade_base_price_v1(slot integer, current_level integer)
returns bigint language sql immutable strict set search_path = '' as $$
  select slot::bigint * slot * 2500 * (case (slot-1) % 3
    when 0 then array[100,225,400,700]
    when 1 then array[115,255,380,610]
    else array[130,285,430,550]
  end)[current_level] / 100;
$$;

revoke all on function game_economy.workshop_open_base_price_v1(integer),
  game_economy.workshop_upgrade_base_price_v1(integer,integer) from public,anon,authenticated,service_role;

-- CREATE OR REPLACE retains the private function's existing owner and grants.
CREATE OR REPLACE FUNCTION public.workshop_shared_cycle_v1(p_action text DEFAULT 'status'::text, p_request uuid DEFAULT NULL::uuid, p_slot integer DEFAULT 0, p_expected integer DEFAULT 0, p_quoted_price bigint DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  who uuid:=auth.uid();
  t timestamptz;
  old_state game_economy.personal_ordinary_manager_state_v1%rowtype;
  ws game_economy.personal_workshops_v1%rowtype;
  receipt game_economy.personal_workshop_receipts_v1%rowtype;
  -- Units are microseconds ? summed levels ? 5800. This denominator is exact.
  denominator constant bigint:=5184000000000;
  units bigint;
  elapsed bigint;
  levels_sum bigint;
  amount bigint:=0;
  price bigint:=0;
  multiplier integer;
  balance_now bigint;
  super_now bigint;
  taps bigint;
  wallet_result jsonb;
  repeated boolean:=false;
begin
  if who is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers')?'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_action is null or p_action not in ('status','open','upgrade','collect','legacy') or p_slot is null or p_expected is null or p_quoted_price is null
    or (p_action<>'status' and (p_request is null or p_request::text !~ '^........-....-4...-[89ab]...-............$')) then
    raise exception 'Invalid workshop request' using errcode='22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(who::text,741));
  perform pg_advisory_xact_lock(hashtextextended(who::text,239857));
  if not exists(select 1 from game_economy.personal_wallet_bigint_rollout where singleton and enabled)
    or not exists(select 1 from game_economy.personal_wallet_bigint_ready_players where player=who) then
    return jsonb_build_object('enabled',false,'error','server_wallet_not_enabled');
  end if;
  select balance into balance_now from game_economy.personal_wallet_bigint where player=who for update;
  if not found then return jsonb_build_object('enabled',false,'error','server_wallet_not_enabled');end if;
  select coalesce((select score.taps from tycoon.tap_scores score where score.player=who),0) into taps;
  select coalesce((select attained_rank_index+1 from game_economy.personal_wallet_reward_rank where player=who),1) into multiplier;
  t:=clock_timestamp();
  select * into ws from game_economy.personal_workshops_v1 where player=who;
  if not found then
    select * into old_state from game_economy.personal_ordinary_manager_state_v1 where player=who;
    elapsed:=greatest(0,floor(extract(epoch from
      (least(t,old_state.last_claim_at+interval '24 hours')-greatest(old_state.last_settled_at,old_state.last_claim_at)))*1000000))::bigint;
    insert into game_economy.personal_workshops_v1(player,levels,settled_at,collected_at,legacy_due)
    values(who,array_fill(1::smallint,array[coalesce(old_state.manager_count,0)]),t,t,
      coalesce(old_state.pending_coins+(elapsed*old_state.manager_count::bigint*120+old_state.fractional_numerator)/3600000000,0))
    returning * into ws;
  end if;
  select coalesce(sum(level),0) into levels_sum from unnest(ws.levels) level;
  elapsed:=greatest(0,floor(extract(epoch from (least(t,ws.collected_at+interval '24 hours')-ws.settled_at))*1000000))::bigint;
  units:=ws.accrued+elapsed*levels_sum*5800;
  if p_action<>'status' then
    select * into receipt from game_economy.personal_workshop_receipts_v1 where player=who and request=p_request;
    if found then
      if receipt.action<>p_action or receipt.slot<>p_slot or receipt.expected<>p_expected or receipt.quoted_price<>p_quoted_price then
        raise exception 'Workshop request already used' using errcode='22023';
      end if;
      repeated:=true;
      amount:=receipt.amount;
    else
      if exists(select 1 from game_economy.personal_wallet_bigint_operations where player=who and operation_key=p_request)
        or exists(select 1 from game_economy.personal_ordinary_manager_requests_v1 where player=who and request_id=p_request) then
        raise exception 'Wallet request already used' using errcode='22023';
      end if;
      if p_action='open' then
        if cardinality(ws.levels)>=12 or p_expected<>cardinality(ws.levels) or taps<1000 then
          raise exception 'Opening is unavailable or quote expired' using errcode='22023';
        end if;
        price:=game_economy.workshop_open_base_price_v1(p_expected+1);
        if p_expected=0 then ws.collected_at:=t; end if;
        ws.levels:=array_append(ws.levels,1::smallint);
      elsif p_action='upgrade' then
        if p_slot<1 or p_slot>cardinality(ws.levels) or p_expected not between 1 and 4 or ws.levels[p_slot]<>p_expected then
          raise exception 'Upgrade is unavailable or quote expired' using errcode='22023';
        end if;
        price:=game_economy.workshop_upgrade_base_price_v1(p_slot,p_expected);
        ws.levels[p_slot]:=(p_expected+1)::smallint;
      elsif p_action='collect' then
        amount:=units/denominator;
        if amount>0 then
          insert into game_economy.server_super_coin_wallet_v1(player,balance) values(who,amount)
          on conflict(player) do update set balance=game_economy.server_super_coin_wallet_v1.balance+excluded.balance;
          units:=units%denominator;
          ws.collected_at:=t;
        end if;
      else
        amount:=ws.legacy_due;
        if amount>0 then
          wallet_result:=game_economy.apply_personal_wallet_bigint_v1(who,p_request,'credit',amount,'gameplay');
          balance_now:=(wallet_result->>'balance')::bigint;
          ws.legacy_due:=0;
        end if;
      end if;
      if price>0 then
        price:=price*multiplier;
        if price<>p_quoted_price then raise exception 'Workshop price changed' using errcode='22023';end if;
        if balance_now<price then raise exception 'Insufficient personal balance' using errcode='23514';end if;
        wallet_result:=game_economy.apply_personal_wallet_bigint_v1(who,p_request,'debit',price,'gameplay');
        balance_now:=(wallet_result->>'balance')::bigint;
        amount:=price;
      end if;
      update game_economy.personal_workshops_v1 set levels=ws.levels,settled_at=t,
        collected_at=ws.collected_at,accrued=units,legacy_due=ws.legacy_due where player=who;
      insert into game_economy.personal_workshop_receipts_v1 values(who,p_request,p_action,p_slot,p_expected,amount,p_quoted_price);
    end if;
  end if;
  select coalesce(balance,0) into super_now from game_economy.server_super_coin_wallet_v1 where player=who;
  select coalesce(sum(level),0) into levels_sum from unnest(ws.levels) level;
  return jsonb_build_object('enabled',true,'action',p_action,'request',p_request,'replayed',repeated,'amount',amount,
    'levels',ws.levels,'next_price',case when cardinality(ws.levels)<12 then game_economy.workshop_open_base_price_v1(cardinality(ws.levels)+1)*multiplier else 0 end,
    'upgrade_prices',(select coalesce(jsonb_agg(case when n<5 then game_economy.workshop_upgrade_base_price_v1(i::integer,n)*multiplier else 0 end order by i),'[]') from unnest(ws.levels) with ordinality as l(n,i)),
    'claimable',units/denominator,'daily_numerator',levels_sum*5800,'daily_denominator',60,
    'elapsed_seconds',least(86400,greatest(0,extract(epoch from (t-ws.collected_at))))::int,
    'price_multiplier',multiplier,'legacy_due',ws.legacy_due,'confirmed_taps',taps,'balance',balance_now::text,'super_balance',coalesce(super_now,0)::text);
end $function$;

commit;
