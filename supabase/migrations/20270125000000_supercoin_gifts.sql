begin;

create table game_economy.super_gift_verified_v1 (
  sender uuid primary key references auth.users(id) on delete cascade,
  recipient uuid not null references auth.users(id) on delete cascade,
  ticket uuid not null,
  nickname text not null,
  expires_at timestamptz not null,
  check(sender<>recipient)
);
create table game_economy.super_gift_receipts_v1 (
  sender uuid not null references auth.users(id) on delete cascade,
  request_id uuid not null,
  recipient uuid not null references auth.users(id) on delete cascade,
  ticket uuid not null,
  amount integer not null check(amount between 1 and 1000),
  utc_day date not null,
  created_at timestamptz not null default clock_timestamp(),
  primary key(sender,request_id),
  check(sender<>recipient)
);
create index super_gift_receipts_sender_day_v1 on game_economy.super_gift_receipts_v1(sender,utc_day);
create index super_gift_receipts_recipient_v1 on game_economy.super_gift_receipts_v1(recipient);
alter table game_economy.super_gift_verified_v1 enable row level security;
alter table game_economy.super_gift_receipts_v1 enable row level security;
revoke all on game_economy.super_gift_verified_v1,game_economy.super_gift_receipts_v1 from public,anon,authenticated,service_role;

create function public.game_super_gift_verify_v1(p_nickname text default null)
returns jsonb language plpgsql security definer set search_path='' as $$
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
  if target.player=actor then return jsonb_build_object('ok',false,'error','self'); end if;
  select coalesce(sum(amount),0) into earned from game_economy.personal_wallet_bigint_operations
    where player=target.player and operation_kind='credit';
  select attained_rank_index into rank_index from game_economy.personal_wallet_reward_rank where player=target.player;
  select city into city_name from public.city_members where user_id=target.player limit 1;
  confirmation:=gen_random_uuid();
  insert into game_economy.super_gift_verified_v1 as v(sender,recipient,ticket,nickname,expires_at)
    values(actor,target.player,confirmation,target.nickname,clock_timestamp()+interval '10 minutes')
    on conflict(sender) do update set recipient=excluded.recipient,ticket=excluded.ticket,
      nickname=excluded.nickname,expires_at=excluded.expires_at;
  return state||jsonb_build_object('ticket',confirmation,'recipient',jsonb_build_object(
    'nickname',target.nickname,'avatar_id',target.avatar_id,'city',coalesce(city_name,''),
    'rank_index',coalesce(rank_index,0),'level',least(20,1+floor(sqrt(greatest(0,earned)/10000)))::integer));
end $$;

create function public.game_super_gift_send_v1(p_ticket uuid,p_amount integer,p_request uuid)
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

-- Existing clients can only recover receipts, not initiate old-currency gifts.
alter function public.game_personal_wallet_gift_v1(uuid,integer,uuid) set schema game_economy;
revoke all on function game_economy.game_personal_wallet_gift_v1(uuid,integer,uuid) from public,anon,authenticated,service_role;
create function public.game_personal_wallet_gift_v1(p_recipient uuid,p_amount integer,p_request uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid:=tycoon.private_build_actor();
begin
  perform public.game_assert_gameplay_allowed();
  if exists(select 1 from game_economy.personal_wallet_gifts_v1
    where sender=actor and request_id=p_request and recipient=p_recipient and gross_amount=p_amount) then
    return game_economy.game_personal_wallet_gift_v1(p_recipient,p_amount,p_request);
  end if;
  return jsonb_build_object('enabled',false,'error','supercoins_only');
end $$;

revoke all on function public.game_super_gift_verify_v1(text),public.game_super_gift_send_v1(uuid,integer,uuid),
  public.game_personal_wallet_gift_v1(uuid,integer,uuid) from public,anon,authenticated,service_role;
grant execute on function public.game_super_gift_verify_v1(text),public.game_super_gift_send_v1(uuid,integer,uuid),
  public.game_personal_wallet_gift_v1(uuid,integer,uuid) to authenticated;
commit;
