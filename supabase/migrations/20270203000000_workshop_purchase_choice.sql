begin;

-- Keep cycle slot IDs and existing receipts unchanged. Types fall back to their
-- original slots until an account explicitly chooses a workshop.
alter table game_economy.personal_workshops_v1
  add column workshop_types integer[],
  add constraint workshop_types_match_slots check (
    workshop_types is null or (
      cardinality(workshop_types)=cardinality(levels)
      and workshop_types <@ array[1,2,3,4,5,6,7,8,9,10,11,12]
    )
  );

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
  if p_action is null or p_action not in ('status','open','open_choice','upgrade','collect','legacy') or p_slot is null or p_expected is null or p_quoted_price is null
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
      if p_action in ('open','open_choice') then
        if cardinality(ws.levels)>=12 or p_expected<>cardinality(ws.levels) or taps<1000 then
          raise exception 'Opening is unavailable or quote expired' using errcode='22023';
        end if;
        if p_action='open_choice' then
          if not ws.uses_separate_cycles or p_slot not between 1 and 12 then
            raise exception 'Select an available workshop' using errcode='22023';
          end if;
          ws.workshop_types:=coalesce(ws.workshop_types,array(select generate_series(1,cardinality(ws.levels))));
          if p_slot=any(ws.workshop_types) then
            raise exception 'Workshop already owned' using errcode='22023';
          end if;
          ws.workshop_types:=array_append(ws.workshop_types,p_slot);
          price:=game_economy.workshop_open_base_price_v1(p_slot);
        else
          if ws.workshop_types is not null then
            raise exception 'Select which workshop to open' using errcode='22023';
          end if;
          price:=game_economy.workshop_open_base_price_v1(p_expected+1);
        end if;
        if p_expected=0 then ws.collected_at:=t; end if;
        ws.levels:=array_append(ws.levels,1::smallint);
      elsif p_action='upgrade' then
        if p_slot<1 or p_slot>cardinality(ws.levels) or p_expected not between 1 and 4 or ws.levels[p_slot]<>p_expected then
          raise exception 'Upgrade is unavailable or quote expired' using errcode='22023';
        end if;
        price:=game_economy.workshop_upgrade_base_price_v1(coalesce(ws.workshop_types[p_slot],p_slot),p_expected);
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
      update game_economy.personal_workshops_v1 set levels=ws.levels,workshop_types=ws.workshop_types,settled_at=t,
        collected_at=ws.collected_at,accrued=units,legacy_due=ws.legacy_due where player=who;
      insert into game_economy.personal_workshop_receipts_v1 values(who,p_request,p_action,p_slot,p_expected,amount,p_quoted_price);
    end if;
  end if;
  select coalesce(balance,0) into super_now from game_economy.server_super_coin_wallet_v1 where player=who;
  select coalesce(sum(level),0) into levels_sum from unnest(ws.levels) level;
  return jsonb_build_object('enabled',true,'action',p_action,'request',p_request,'replayed',repeated,'amount',amount,
    'levels',ws.levels,'next_price',case when cardinality(ws.levels)<12 then game_economy.workshop_open_base_price_v1(cardinality(ws.levels)+1)*multiplier else 0 end,
    'upgrade_prices',(select coalesce(jsonb_agg(case when n<5 then game_economy.workshop_upgrade_base_price_v1(coalesce(ws.workshop_types[i],i::integer),n)*multiplier else 0 end order by i),'[]') from unnest(ws.levels) with ordinality as l(n,i)),
    'claimable',units/denominator,'daily_numerator',levels_sum*5800,'daily_denominator',60,
    'elapsed_seconds',least(86400,greatest(0,extract(epoch from (t-ws.collected_at))))::int,
    'price_multiplier',multiplier,'legacy_due',ws.legacy_due,'confirmed_taps',taps,'balance',balance_now::text,'super_balance',coalesce(super_now,0)::text);
end $function$;

CREATE OR REPLACE FUNCTION public.game_personal_workshops_v3(p_action text DEFAULT 'status'::text, p_request uuid DEFAULT NULL::uuid, p_slot integer DEFAULT 0, p_expected integer DEFAULT 0, p_quoted_price bigint DEFAULT 0)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  who uuid:=auth.uid();
  t timestamptz;
  base jsonb;
  ws game_economy.personal_workshops_v1%rowtype;
  cycle game_economy.personal_workshop_cycles_v2%rowtype;
  receipt game_economy.personal_workshop_receipts_v1%rowtype;
  denominator constant bigint:=5184000000000;
  units bigint;
  amount bigint:=0;
  super_now bigint;
  replayed boolean:=false;
  slots jsonb;
  sum_claimable bigint;
  daily_total bigint;
  levels_sum bigint;
  saved bigint:=0;
  share_units bigint;
  i integer;
begin
  if p_action is null or p_action not in ('status','open','open_choice','upgrade','collect','legacy')
    or p_slot is null or p_expected is null or p_quoted_price is null
    or (p_action<>'status' and (p_request is null or p_request::text !~ '^........-....-4...-[89ab]...-............$')) then
    raise exception 'Invalid workshop request' using errcode='22023';
  end if;
  -- The private status routine checks Google auth, sanctions and wallet rollout,
  -- and holds the shared wallet locks for the remainder of this transaction.
  base:=public.workshop_shared_cycle_v1();
  if not (base->>'enabled')::boolean then return base; end if;
  t:=clock_timestamp();
  select * into strict ws from game_economy.personal_workshops_v1 where player=who;
  if not ws.uses_separate_cycles then
    select coalesce(sum(level),0) into levels_sum from unnest(ws.levels) level;
    units:=greatest(0,floor(extract(epoch from
      (least(t,ws.collected_at+interval '24 hours')-ws.settled_at))*1000000))::bigint*levels_sum*5800 + ws.accrued;
    for i in 1..cardinality(ws.levels) loop
      -- Allocate whole earned coins by level; keep the exact remainder and all
      -- indivisible coins on the last workshop so the old payout is not reduced.
      share_units:=case when i=cardinality(ws.levels) then units-saved
        else (units/denominator*ws.levels[i]/levels_sum)*denominator end;
      insert into game_economy.personal_workshop_cycles_v2(player,slot,started_at,settled_at,accrued)
        values(who,i,ws.collected_at,t,share_units);
      saved:=saved+share_units;
    end loop;
    update game_economy.personal_workshops_v1 set uses_separate_cycles=true where player=who;
  end if;

  if p_action='collect' then
    select * into receipt from game_economy.personal_workshop_receipts_v1 where player=who and request=p_request;
    if found then
      if receipt.action<>'collect' or receipt.slot<>p_slot or receipt.expected<>p_expected or receipt.quoted_price<>p_quoted_price then
        raise exception 'Workshop request already used' using errcode='22023';
      end if;
      replayed:=true;
      amount:=receipt.amount;
    else
      if p_slot<1 or p_slot>cardinality(ws.levels) or p_expected<>0 or p_quoted_price<>0 then
        raise exception 'Select one workshop to collect' using errcode='22023';
      end if;
      if exists(select 1 from game_economy.personal_wallet_bigint_operations where player=who and operation_key=p_request)
        or exists(select 1 from game_economy.personal_ordinary_manager_requests_v1 where player=who and request_id=p_request) then
        raise exception 'Wallet request already used' using errcode='22023';
      end if;
      select * into strict cycle from game_economy.personal_workshop_cycles_v2 where player=who and slot=p_slot;
      units:=game_economy.workshop_cycle_units_v3(cycle.started_at,cycle.settled_at,t,coalesce(ws.workshop_types[p_slot],p_slot),ws.levels[p_slot],cycle.accrued);
      amount:=units/denominator;
      if amount>0 then
        insert into game_economy.server_super_coin_wallet_v1(player,balance) values(who,amount)
        on conflict(player) do update set balance=game_economy.server_super_coin_wallet_v1.balance+excluded.balance;
      end if;
      if amount>0 or t>=cycle.started_at+interval '24 hours' then
        update game_economy.personal_workshop_cycles_v2 set started_at=t,settled_at=t,accrued=units%denominator
          where player=who and slot=p_slot;
      end if;
      insert into game_economy.personal_workshop_receipts_v1 values(who,p_request,p_action,p_slot,0,amount,0);
    end if;
  elsif p_action<>'status' then
    -- Reuse the existing server quotes, wallet rules and idempotent receipts.
    -- The shared accrual fields are historical; never call shared collect here.
    base:=public.workshop_shared_cycle_v1(p_action,p_request,p_slot,p_expected,p_quoted_price);
    replayed:=coalesce((base->>'replayed')::boolean,false);
    amount:=coalesce((base->>'amount')::bigint,0);
    if not replayed and p_action in ('open','open_choice') then
      insert into game_economy.personal_workshop_cycles_v2(player,slot,started_at,settled_at,accrued)
        values(who,cardinality(ws.levels)+1,t,t,0);
    elsif not replayed and p_action='upgrade' then
      select * into strict cycle from game_economy.personal_workshop_cycles_v2 where player=who and slot=p_slot;
      units:=game_economy.workshop_cycle_units_v3(cycle.started_at,cycle.settled_at,t,coalesce(ws.workshop_types[p_slot],p_slot),ws.levels[p_slot],cycle.accrued);
      update game_economy.personal_workshop_cycles_v2 set settled_at=t,accrued=units where player=who and slot=p_slot;
    end if;
    select * into strict ws from game_economy.personal_workshops_v1 where player=who;
  end if;

  select coalesce(balance,0) into super_now from game_economy.server_super_coin_wallet_v1 where player=who;
  select coalesce(jsonb_agg(jsonb_build_object('slot',slot,'level',level,'claimable',claimable,
      'remaining_seconds',remaining,'daily_numerator',daily_numerator) order by slot),'[]'),coalesce(sum(claimable),0),coalesce(sum(daily_numerator),0)
    into slots,sum_claimable,daily_total
  from (
    select c.slot,ws.levels[c.slot] as level,
      game_economy.workshop_cycle_units_v3(c.started_at,c.settled_at,t,coalesce(ws.workshop_types[c.slot],c.slot),ws.levels[c.slot],c.accrued)/denominator as claimable,
      ws.levels[c.slot]*game_economy.workshop_base_daily_numerator_v1(coalesce(ws.workshop_types[c.slot],c.slot)) as daily_numerator,
      greatest(0,ceil(extract(epoch from c.started_at+interval '24 hours'-t)))::int as remaining
    from game_economy.personal_workshop_cycles_v2 c where c.player=who
  ) result;
  return (base - 'elapsed_seconds') || jsonb_build_object('action',p_action,'request',p_request,'replayed',replayed,
    'amount',amount,'claimable',sum_claimable,'cycles',slots,'super_balance',coalesce(super_now,0)::text,
    'daily_numerator',daily_total,
    'workshop_types',coalesce(ws.workshop_types,array(select generate_series(1,cardinality(ws.levels)))),
    'opening_offers',coalesce((
      select jsonb_agg(jsonb_build_object('type',n,'price',
        game_economy.workshop_open_base_price_v1(n)*(base->>'price_multiplier')::integer) order by n)
      from generate_series(1,12) n
      where not (n=any(coalesce(ws.workshop_types,array(select generate_series(1,cardinality(ws.levels))))))
    ),'[]'::jsonb),
    'daily_base_numerators',
    (select jsonb_agg(game_economy.workshop_base_daily_numerator_v1(n) order by n) from generate_series(1,12) n));
end $function$;

revoke all on function public.game_personal_workshops_v3(text,uuid,integer,integer,bigint)
  from public,anon,authenticated,service_role;
grant execute on function public.game_personal_workshops_v3(text,uuid,integer,integer,bigint)
  to authenticated;

-- Old clients cannot present out-of-order ownership correctly. Keep their
-- accounts playable until the first explicit choice in a newer client.
create or replace function public.game_personal_workshops_v2(p_action text default 'status',
  p_request uuid default null,p_slot integer default 0,p_expected integer default 0,p_quoted_price bigint default 0)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare who uuid:=auth.uid();
begin
  if p_action='open_choice' then
    raise exception 'Update the workshop client' using errcode='22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(who::text,741));
  if exists(select 1 from game_economy.personal_workshops_v1 where player=who and workshop_types is not null) then
    return jsonb_build_object('enabled',false,'error','workshops_client_update_required');
  end if;
  return public.game_personal_workshops_v3(p_action,p_request,p_slot,p_expected,p_quoted_price);
end $$;

commit;
