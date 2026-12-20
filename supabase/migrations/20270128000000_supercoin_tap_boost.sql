-- Fixed-price Double Reward, paid only from the server supercoin wallet.
begin;
alter table game_economy.personal_tap_boost_requests
  add column currency text not null default 'coins' check (currency in ('coins','supercoins'));

create function game_economy.personal_tap_boost_super_cost()
returns bigint language sql immutable set search_path='' as $$ select 100::bigint $$;
revoke all on function game_economy.personal_tap_boost_super_cost() from public, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.game_personal_energy_status_v1()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid:=(select auth.uid()); balance_now bigint; state jsonb; boost_end timestamptz; now_at timestamptz;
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
  state:=game_economy.personal_energy_view_v1(actor);
  now_at:=clock_timestamp();
  select s.boost_until into boost_end from game_economy.personal_tap_boost_state s where s.player=actor;
  boost_end:=coalesce(boost_end,'epoch'::timestamptz);
  return state || jsonb_build_object('enabled',true,'balance',balance_now,'source','server_energy',
    'boost_until',boost_end,'boost_active',boost_end>now_at,
    'boost_seconds_remaining',greatest(0,ceil(extract(epoch from (boost_end-now_at))))::integer,
    'boost_cost',-1,'boost_super_cost',game_economy.personal_tap_boost_super_cost(),'boost_duration_seconds',60);
end $function$;

CREATE OR REPLACE FUNCTION public.game_personal_tap_boost_v2(p_request uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid:=(select auth.uid()); prior game_economy.personal_tap_boost_requests%rowtype;
  balance_now bigint; boost_end timestamptz; price bigint:=game_economy.personal_tap_boost_super_cost(); state jsonb; now_at timestamptz;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_request is null or substring(p_request::text from 15 for 1)<>'4'
    or substring(p_request::text from 20 for 1) not in ('8','9','a','b') then
    raise exception 'A random UUIDv4 request id is required' using errcode='22023';
  end if;
  -- Match the wallet/energy lock order: account locks, wallet row, boost row.
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select * into prior from game_economy.personal_tap_boost_requests where player=actor and request_id=p_request;
  if found then
    if prior.currency <> 'supercoins' then
      return jsonb_build_object('enabled',false,'error','old_boost_request');
    end if;
    select balance into balance_now from game_economy.server_super_coin_wallet_v1 where player=actor;
    state:=public.game_personal_energy_status_v1();
    return state || jsonb_build_object('replayed',true,'price',prior.price,'super_balance',coalesce(balance_now,0));
  end if;
  if exists(select 1 from game_economy.personal_wallet_bigint_operations where player=actor and operation_key=p_request) then
    raise exception 'Request id already used for another action' using errcode='22023';
  end if;
  perform 1 from game_economy.personal_wallet_bigint where player=actor for update;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated'); end if;
  now_at:=clock_timestamp();
  insert into game_economy.personal_tap_boost_state(player,boost_until,updated_at)
    values(actor,'epoch'::timestamptz,now_at) on conflict(player) do nothing;
  select s.boost_until into boost_end from game_economy.personal_tap_boost_state s where s.player=actor for update;
  if boost_end>now_at then
    return public.game_personal_energy_status_v1() || jsonb_build_object('boost_error','already_active');
  end if;
  update game_economy.server_super_coin_wallet_v1 set balance=balance-price
    where player=actor and balance>=price returning balance into balance_now;
  if not found then
    select balance into balance_now from game_economy.server_super_coin_wallet_v1 where player=actor;
    return public.game_personal_energy_status_v1() || jsonb_build_object('boost_error','insufficient_supercoins','super_balance',coalesce(balance_now,0));
  end if;
  boost_end:=clock_timestamp()+interval '60 seconds';
  update game_economy.personal_tap_boost_state set boost_until=boost_end,updated_at=clock_timestamp() where player=actor;
  insert into game_economy.personal_tap_boost_requests(player,request_id,price,boost_until,balance_after,currency)
    values(actor,p_request,price,boost_end,balance_now,'supercoins');
  state:=public.game_personal_energy_status_v1();
  return state || jsonb_build_object('replayed',false,'price',price,'source','server_tap_boost','super_balance',balance_now);
end $function$;
revoke all on function public.game_personal_tap_boost_v2(uuid) from public, anon, authenticated, service_role;
grant execute on function public.game_personal_tap_boost_v2(uuid) to authenticated;

-- Clients that display a price in ordinary coins must never debit supercoins.
create or replace function public.game_personal_tap_boost_v1(p_request uuid)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare state jsonb; prior_price bigint;
begin
  state:=public.game_personal_energy_status_v1();
  select price into prior_price from game_economy.personal_tap_boost_requests
    where player=(select auth.uid()) and request_id=p_request and currency='coins';
  if found then
    return state || jsonb_build_object('replayed',true,'price',prior_price);
  end if;
  return jsonb_build_object('enabled',false,'error','supercoin_boost_update_required');
end $$;
commit;
