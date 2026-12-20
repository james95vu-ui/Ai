begin;
create or replace function public.game_super_gift_send_v1(p_ticket uuid,p_amount integer,p_request uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  actor uuid:=tycoon.private_build_actor();
  target uuid;
  locked_player uuid;
  prior game_economy.super_gift_receipts_v1%rowtype;
  sent numeric;
  balance_now bigint;
  today date;
begin
  perform public.game_assert_gameplay_allowed();
  if p_ticket is null or p_request is null or p_amount is null or p_amount not between 1 and 1000 then
    return jsonb_build_object('ok',false,'error','invalid_amount');
  end if;
  select coalesce(
    (select r.recipient from game_economy.super_gift_receipts_v1 r where r.sender=actor and r.request_id=p_request),
    (select v.recipient from game_economy.super_gift_verified_v1 v where v.sender=actor and v.ticket=p_ticket))
    into target;
  if target is null or target=actor then return jsonb_build_object('ok',false,'error','verify_again'); end if;
  -- Same player lock as taps and the city exchange. Sorting avoids opposite-direction deadlocks.
  for locked_player in select u from unnest(array[actor,target]) as q(u) order by u loop
    perform pg_advisory_xact_lock(hashtextextended(locked_player::text,239857));
  end loop;
  today:=(clock_timestamp() at time zone 'UTC')::date;
  select * into prior from game_economy.super_gift_receipts_v1 where sender=actor and request_id=p_request;
  select coalesce(sum(amount),0) into sent from game_economy.super_gift_receipts_v1 where sender=actor and utc_day=today;
  if prior.request_id is not null then
    if prior.ticket<>p_ticket or prior.amount<>p_amount then return jsonb_build_object('ok',false,'error','request_conflict'); end if;
    select balance into balance_now from game_economy.server_super_coin_wallet_v1 where player=actor;
    return jsonb_build_object('ok',true,'replayed',true,'amount',p_amount,
      'super_balance',coalesce(balance_now,0)::text,'remaining',greatest(0,1000-sent));
  end if;
  -- Leave receipts from before the minimum replayable without another debit.
  if p_amount<100 then
    return jsonb_build_object('ok',false,'error','minimum_amount','minimum',100);
  end if;
  if not exists(select 1 from game_economy.personal_wallet_bigint where player=actor)
    or not exists(select 1 from game_economy.personal_wallet_bigint where player=target) then
    return jsonb_build_object('ok',false,'error','wallet_unavailable');
  end if;
  perform 1 from game_economy.super_gift_verified_v1 v join public.game_player_profiles p
    on p.player=v.recipient and p.nickname=v.nickname
    where v.sender=actor and v.recipient=target and v.ticket=p_ticket and v.expires_at>clock_timestamp()
    for share of p;
  if not found then return jsonb_build_object('ok',false,'error','verify_again'); end if;
  if sent+p_amount>1000 then return jsonb_build_object('ok',false,'error','daily_limit','remaining',greatest(0,1000-sent)); end if;
  update game_economy.server_super_coin_wallet_v1 set balance=balance-p_amount
    where player=actor and balance>=p_amount returning balance into balance_now;
  if not found then return jsonb_build_object('ok',false,'error','insufficient_balance'); end if;
  insert into game_economy.server_super_coin_wallet_v1 as w(player,balance) values(target,p_amount)
    on conflict(player) do update set balance=w.balance+excluded.balance;
  insert into game_economy.super_gift_receipts_v1(sender,request_id,recipient,ticket,amount,utc_day)
    values(actor,p_request,target,p_ticket,p_amount,today);
  return jsonb_build_object('ok',true,'replayed',false,'amount',p_amount,
    'super_balance',balance_now::text,'remaining',1000-sent-p_amount);
end $$;

commit;
