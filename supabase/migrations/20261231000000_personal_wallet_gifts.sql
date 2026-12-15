-- Bigint personal-wallet gifts. Legacy tycoon transfers remain untouched.
-- A personal gift only works when both accounts are on the bigint contour.
begin;

alter table game_economy.personal_wallet_bigint_operations
  drop constraint personal_wallet_bigint_operations_source_check;
alter table game_economy.personal_wallet_bigint_operations
  add constraint personal_wallet_bigint_operations_source_check
  check (source in ('legacy_server_wallet','confirmed_tap','manager','gameplay','personal_transfer') or source like 'specialist:%');

create table game_economy.personal_wallet_gift_daily_v1 (
  player uuid not null references auth.users(id) on delete cascade,
  utc_day date not null,
  sent_gross integer not null default 0 check(sent_gross between 0 and 2000),
  received_gross integer not null default 0 check(received_gross between 0 and 3000),
  primary key(player,utc_day)
);
alter table game_economy.personal_wallet_gift_daily_v1 enable row level security;
revoke all on game_economy.personal_wallet_gift_daily_v1 from public,anon,authenticated,service_role;

create table game_economy.personal_wallet_gifts_v1 (
  sender uuid not null references auth.users(id) on delete cascade,
  request_id uuid not null,
  recipient uuid not null references auth.users(id) on delete cascade,
  gross_amount integer not null check(gross_amount between 20 and 500),
  fee_amount integer not null check(fee_amount between 0 and 500),
  net_amount integer not null check(net_amount=gross_amount-fee_amount),
  utc_day date not null,
  sender_balance_after bigint not null,
  recipient_balance_after bigint not null,
  created_at timestamptz not null default clock_timestamp(),
  primary key(sender,request_id),
  check(sender<>recipient)
);
alter table game_economy.personal_wallet_gifts_v1 enable row level security;
revoke all on game_economy.personal_wallet_gifts_v1 from public,anon,authenticated,service_role;

create table game_economy.personal_wallet_gift_fees_v1 (
  sender uuid not null references auth.users(id) on delete cascade,
  request_id uuid not null,
  recipient uuid not null references auth.users(id) on delete cascade,
  gross_amount integer not null,
  fee_amount integer not null,
  created_at timestamptz not null default clock_timestamp(),
  primary key(sender,request_id),
  foreign key(sender,request_id) references game_economy.personal_wallet_gifts_v1(sender,request_id) on delete cascade
);
alter table game_economy.personal_wallet_gift_fees_v1 enable row level security;
revoke all on game_economy.personal_wallet_gift_fees_v1 from public,anon,authenticated,service_role;

create function public.game_personal_wallet_gift_v1(p_recipient uuid,p_amount integer,p_request uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  sender_id uuid:=auth.uid(); day_utc date:=(clock_timestamp() at time zone 'UTC')::date;
  wallet_sender bigint; wallet_recipient bigint; sent_today integer; received_today integer;
  fee integer; net integer; next_sender bigint; next_recipient bigint;
  prior game_economy.personal_wallet_gifts_v1%rowtype; account_id uuid;
  sender_operation uuid; recipient_operation uuid;
begin
  if sender_id is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_request is null or p_recipient is null or p_amount is null or p_amount not between 20 and 500 then
    raise exception 'Invalid gift request' using errcode='22023';
  end if;
  if p_recipient=sender_id then raise exception 'Gift recipient unavailable' using errcode='22023'; end if;
  if not exists(select 1 from game_economy.personal_wallet_bigint_rollout where singleton and enabled) then
    return jsonb_build_object('enabled',false,'error','server_wallet_not_enabled');
  end if;

  -- All wallet writers/migration fences use this advisory key. Acquire both
  -- players in UUID order before touching either wallet, independent of direction.
  for account_id in select u from unnest(array[sender_id,p_recipient]) as q(u) order by u loop
    perform pg_advisory_xact_lock(hashtextextended(account_id::text,239857));
  end loop;
  day_utc:=(clock_timestamp() at time zone 'UTC')::date;

  select * into prior from game_economy.personal_wallet_gifts_v1
    where sender=sender_id and request_id=p_request;
  if found then
    if prior.recipient<>p_recipient or prior.gross_amount<>p_amount then
      raise exception 'Request id already used for another gift' using errcode='22023';
    end if;
    select balance into wallet_sender from game_economy.personal_wallet_bigint where player=sender_id;
    return jsonb_build_object('enabled',true,'replayed',true,'recipient',p_recipient,
      'gross_amount',prior.gross_amount,'fee_amount',prior.fee_amount,'net_amount',prior.net_amount,
      'balance',wallet_sender,'utc_day',prior.utc_day);
  end if;

  -- Either both users are on the bigint contour, or this endpoint rejects the
  -- request. In particular, no legacy wallet is touched by this function.
  if not exists(select 1 from game_economy.personal_wallet_bigint where player=sender_id)
    or not exists(select 1 from game_economy.personal_wallet_bigint where player=p_recipient)
    or not exists(select 1 from game_economy.personal_wallet_bigint_ready_players where player=sender_id)
    or not exists(select 1 from game_economy.personal_wallet_bigint_ready_players where player=p_recipient) then
    raise exception 'Gift recipient unavailable for server wallet transfer' using errcode='55000';
  end if;
  for account_id in select player from game_economy.personal_wallet_bigint
    where player in(sender_id,p_recipient) order by player for update loop
    null;
  end loop;

  insert into game_economy.personal_wallet_gift_daily_v1(player,utc_day)
    values(sender_id,day_utc),(p_recipient,day_utc) on conflict do nothing;
  perform 1 from game_economy.personal_wallet_gift_daily_v1
    where player in(sender_id,p_recipient) and utc_day=day_utc order by player for update;
  select sent_gross into sent_today from game_economy.personal_wallet_gift_daily_v1
    where player=sender_id and utc_day=day_utc;
  select received_gross into received_today from game_economy.personal_wallet_gift_daily_v1
    where player=p_recipient and utc_day=day_utc;
  if sent_today+p_amount>2000 or received_today+p_amount>3000 then
    raise exception 'Daily gift limit reached' using errcode='23514';
  end if;
  select balance into wallet_sender from game_economy.personal_wallet_bigint where player=sender_id;
  select balance into wallet_recipient from game_economy.personal_wallet_bigint where player=p_recipient;
  if wallet_sender<p_amount then raise exception 'Insufficient server wallet balance' using errcode='23514'; end if;

  fee:=((tycoon.tax_basis(sent_today+p_amount)+99)/100)-((tycoon.tax_basis(sent_today)+99)/100);
  net:=p_amount-fee;
  next_sender:=wallet_sender-p_amount;
  next_recipient:=wallet_recipient+net;
  if next_recipient<wallet_recipient then raise exception 'Server wallet limit reached' using errcode='22003'; end if;
  sender_operation:=md5('personal-gift-sender:'||sender_id::text||':'||p_request::text)::uuid;
  recipient_operation:=md5('personal-gift-recipient:'||sender_id::text||':'||p_request::text)::uuid;

  update game_economy.personal_wallet_bigint set balance=next_sender where player=sender_id;
  update game_economy.personal_wallet_bigint set balance=next_recipient where player=p_recipient;
  insert into game_economy.personal_wallet_bigint_operations(player,operation_key,operation_kind,amount,balance_after,source,
    base_amount,reward_rank_index,reward_multiplier,reward_category)
    values(sender_id,sender_operation,'debit',p_amount,next_sender,'personal_transfer',p_amount,null,null,null),
      (p_recipient,recipient_operation,'credit',net,next_recipient,'personal_transfer',net,null,null,null);
  update game_economy.personal_wallet_gift_daily_v1 set sent_gross=sent_gross+p_amount
    where player=sender_id and utc_day=day_utc;
  update game_economy.personal_wallet_gift_daily_v1 set received_gross=received_gross+p_amount
    where player=p_recipient and utc_day=day_utc;
  insert into game_economy.personal_wallet_gifts_v1(sender,request_id,recipient,gross_amount,fee_amount,net_amount,utc_day,sender_balance_after,recipient_balance_after)
    values(sender_id,p_request,p_recipient,p_amount,fee,net,day_utc,next_sender,next_recipient);
  insert into game_economy.personal_wallet_gift_fees_v1(sender,request_id,recipient,gross_amount,fee_amount)
    values(sender_id,p_request,p_recipient,p_amount,fee);
  return jsonb_build_object('enabled',true,'replayed',false,'recipient',p_recipient,
    'gross_amount',p_amount,'fee_amount',fee,'net_amount',net,'balance',next_sender,'utc_day',day_utc);
end $$;

revoke all on function public.game_personal_wallet_gift_v1(uuid,integer,uuid) from public,anon;
grant execute on function public.game_personal_wallet_gift_v1(uuid,integer,uuid) to authenticated;
commit;
