begin;

alter table game_economy.personal_workshops_v1
  add column uses_separate_cycles boolean not null default false;

create table game_economy.personal_workshop_cycles_v2 (
  player uuid not null references game_economy.personal_workshops_v1(player) on delete cascade,
  slot integer not null check(slot between 1 and 12),
  started_at timestamptz not null,
  settled_at timestamptz not null,
  accrued bigint not null check(accrued>=0),
  primary key (player,slot)
);
alter table game_economy.personal_workshop_cycles_v2 enable row level security;
revoke all on game_economy.personal_workshop_cycles_v2 from public,anon,authenticated,service_role;

alter function public.game_personal_workshops_v1(text,uuid,integer,integer,bigint)
  rename to workshop_shared_cycle_v1;
revoke all on function public.workshop_shared_cycle_v1(text,uuid,integer,integer,bigint)
  from public,anon,authenticated,service_role;

-- Old clients can finish their shared cycle until their account opens the new screen.
create function public.game_personal_workshops_v1(p_action text default 'status',
  p_request uuid default null,p_slot integer default 0,p_expected integer default 0,p_quoted_price bigint default 0)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare who uuid:=auth.uid();
begin
  perform pg_advisory_xact_lock(hashtextextended(who::text,741));
  if exists(select 1 from game_economy.personal_workshops_v1 where player=who and uses_separate_cycles) then
    return jsonb_build_object('enabled',false,'error','workshops_client_update_required');
  end if;
  return public.workshop_shared_cycle_v1(p_action,p_request,p_slot,p_expected,p_quoted_price);
end $$;

create function game_economy.workshop_cycle_units_v2(
  started timestamptz, settled timestamptz, checked_at timestamptz, workshop_level smallint, prior_units bigint)
returns bigint language sql immutable strict set search_path='' as $$
  select prior_units+greatest(0,floor(extract(epoch from
    (least(checked_at,started+interval '24 hours')-settled))*1000000))::bigint*workshop_level*5800
$$;
revoke all on function game_economy.workshop_cycle_units_v2(timestamptz,timestamptz,timestamptz,smallint,bigint)
  from public,anon,authenticated,service_role;

create function public.game_personal_workshops_v2(p_action text default 'status',
  p_request uuid default null,p_slot integer default 0,p_expected integer default 0,p_quoted_price bigint default 0)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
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
  levels_sum bigint;
  saved bigint:=0;
  share_units bigint;
  i integer;
begin
  if p_action is null or p_action not in ('status','open','upgrade','collect','legacy')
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
      units:=game_economy.workshop_cycle_units_v2(cycle.started_at,cycle.settled_at,t,ws.levels[p_slot],cycle.accrued);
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
    if not replayed and p_action='open' then
      insert into game_economy.personal_workshop_cycles_v2(player,slot,started_at,settled_at,accrued)
        values(who,cardinality(ws.levels)+1,t,t,0);
    elsif not replayed and p_action='upgrade' then
      select * into strict cycle from game_economy.personal_workshop_cycles_v2 where player=who and slot=p_slot;
      units:=game_economy.workshop_cycle_units_v2(cycle.started_at,cycle.settled_at,t,ws.levels[p_slot],cycle.accrued);
      update game_economy.personal_workshop_cycles_v2 set settled_at=t,accrued=units where player=who and slot=p_slot;
    end if;
    select * into strict ws from game_economy.personal_workshops_v1 where player=who;
  end if;

  select coalesce(balance,0) into super_now from game_economy.server_super_coin_wallet_v1 where player=who;
  select coalesce(jsonb_agg(jsonb_build_object('slot',slot,'level',level,'claimable',claimable,
      'remaining_seconds',remaining,'daily_numerator',level*5800) order by slot),'[]'),coalesce(sum(claimable),0)
    into slots,sum_claimable
  from (
    select c.slot,ws.levels[c.slot] as level,
      game_economy.workshop_cycle_units_v2(c.started_at,c.settled_at,t,ws.levels[c.slot],c.accrued)/denominator as claimable,
      greatest(0,ceil(extract(epoch from c.started_at+interval '24 hours'-t)))::int as remaining
    from game_economy.personal_workshop_cycles_v2 c where c.player=who
  ) result;
  return (base - 'elapsed_seconds') || jsonb_build_object('action',p_action,'request',p_request,'replayed',replayed,
    'amount',amount,'claimable',sum_claimable,'cycles',slots,'super_balance',coalesce(super_now,0)::text);
end $$;

revoke all on function public.game_personal_workshops_v1(text,uuid,integer,integer,bigint),
  public.game_personal_workshops_v2(text,uuid,integer,integer,bigint) from public,anon,authenticated,service_role;
grant execute on function public.game_personal_workshops_v1(text,uuid,integer,integer,bigint),
  public.game_personal_workshops_v2(text,uuid,integer,integer,bigint) to authenticated;

commit;
