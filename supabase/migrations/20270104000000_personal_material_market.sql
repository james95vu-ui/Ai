-- Personal materials and offers use the bigint personal wallet only.
-- Legacy materials, city resources, and old trading RPCs remain untouched.
begin;

alter table game_economy.personal_wallet_gift_daily_v1
  add column sent_materials integer not null default 0 check(sent_materials between 0 and 100),
  add column received_materials integer not null default 0 check(received_materials between 0 and 100);

create table game_economy.personal_material_inventory_v1 (
  player uuid primary key references auth.users(id) on delete cascade,
  quantity integer not null default 0 check(quantity>=0),
  updated_at timestamptz not null default clock_timestamp()
);
alter table game_economy.personal_material_inventory_v1 enable row level security;
revoke all on game_economy.personal_material_inventory_v1 from public,anon,authenticated,service_role;

create table game_economy.personal_material_offers_v1 (
  id uuid primary key default gen_random_uuid(),
  buyer uuid not null references auth.users(id) on delete cascade,
  seller uuid not null references auth.users(id) on delete cascade,
  material_quantity integer not null check(material_quantity between 1 and 20),
  gross_amount integer not null check(gross_amount between 20 and 500),
  fee_amount integer check(fee_amount between 0 and 500),
  net_amount integer,
  state text not null default 'open' check(state in ('open','accepted','cancelled')),
  expires_at timestamptz not null default (clock_timestamp()+interval '24 hours'),
  created_at timestamptz not null default clock_timestamp(),
  resolved_at timestamptz,
  check(buyer<>seller),
  check((state='accepted' and fee_amount is not null and net_amount is not null and net_amount=gross_amount-fee_amount)
    or (state<>'accepted' and fee_amount is null and net_amount is null))
);
create index personal_material_offers_buyer_open_v1
  on game_economy.personal_material_offers_v1(buyer,expires_at) where state='open';
create index personal_material_offers_seller_open_v1
  on game_economy.personal_material_offers_v1(seller,expires_at) where state='open';
alter table game_economy.personal_material_offers_v1 enable row level security;
revoke all on game_economy.personal_material_offers_v1 from public,anon,authenticated,service_role;

create table game_economy.personal_material_fees_v1 (
  offer_id uuid primary key references game_economy.personal_material_offers_v1(id) on delete cascade,
  buyer uuid not null references auth.users(id) on delete cascade,
  seller uuid not null references auth.users(id) on delete cascade,
  gross_amount integer not null check(gross_amount between 20 and 500),
  fee_amount integer not null check(fee_amount between 0 and gross_amount),
  created_at timestamptz not null default clock_timestamp()
);
alter table game_economy.personal_material_fees_v1 enable row level security;
revoke all on game_economy.personal_material_fees_v1 from public,anon,authenticated,service_role;

create table game_economy.personal_material_requests_v1 (
  player uuid not null references auth.users(id) on delete cascade,
  request_id uuid not null,
  action text not null check(action in ('purchase','offer','accept','cancel')),
  subject uuid,
  material_quantity integer,
  gross_amount integer,
  result jsonb not null,
  created_at timestamptz not null default clock_timestamp(),
  primary key(player,request_id)
);
alter table game_economy.personal_material_requests_v1 enable row level security;
revoke all on game_economy.personal_material_requests_v1 from public,anon,authenticated,service_role;

create function game_economy.personal_material_actor_v1()
returns uuid language plpgsql security definer set search_path='' as $$
declare actor uuid:=auth.uid();
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers')?'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if not exists(select 1 from game_economy.personal_wallet_bigint_rollout where singleton and enabled) then
    raise exception 'Server wallet is not enabled' using errcode='55000';
  end if;
  if not exists(select 1 from game_economy.personal_wallet_bigint_ready_players where player=actor)
    or not exists(select 1 from game_economy.personal_wallet_bigint where player=actor) then
    raise exception 'Account is not on the server wallet' using errcode='55000';
  end if;
  return actor;
end $$;
revoke all on function game_economy.personal_material_actor_v1() from public,anon,authenticated,service_role;

create function public.game_personal_material_market_status_v1()
returns jsonb language plpgsql security definer set search_path='' as $$
declare actor uuid; balance_now bigint; materials_now integer; offers_now jsonb;
begin
  actor:=game_economy.personal_material_actor_v1();
  select balance into balance_now from game_economy.personal_wallet_bigint where player=actor;
  select coalesce(quantity,0) into materials_now from game_economy.personal_material_inventory_v1 where player=actor;
  if not found then materials_now:=0; end if;
  select coalesce(jsonb_agg(jsonb_build_object(
      'id',o.id,'buyer',o.buyer,'seller',o.seller,'materials',o.material_quantity,
      'gross',o.gross_amount,'state',case when o.state='open' and o.expires_at<=clock_timestamp() then 'expired' else o.state end,
      'expires_at',o.expires_at,'created_at',o.created_at
    ) order by o.created_at desc),'[]'::jsonb)
    into offers_now from (
      select * from game_economy.personal_material_offers_v1
      where buyer=actor or seller=actor
      order by created_at desc limit 30
    ) o;
  return jsonb_build_object('enabled',true,'balance',balance_now,'materials',materials_now,
    'buy_price_per_material',12,'daily_gross_sent_limit',2000,'daily_gross_received_limit',3000,
    'daily_material_sent_limit',100,'daily_material_received_limit',100,'offers',offers_now,
    'source','server_personal_material_market_v1');
end $$;
revoke all on function public.game_personal_material_market_status_v1() from public,anon;
grant execute on function public.game_personal_material_market_status_v1() to authenticated;

create function public.game_personal_material_market_action_v1(
  p_action text,p_request uuid,p_subject uuid default null,p_materials integer default null,p_gross integer default null
) returns jsonb language plpgsql security definer set search_path='' as $$
declare
  actor uuid; other_id uuid; buyer_id uuid; seller_id uuid; offer_row game_economy.personal_material_offers_v1%rowtype;
  prior game_economy.personal_material_requests_v1%rowtype; account_id uuid; day_utc date;
  wallet_result jsonb; balance_now bigint; buyer_balance bigint; seller_balance bigint;
  own_materials integer; buyer_materials integer; seller_materials integer;
  sent_gross_now integer; received_gross_now integer; sent_materials_now integer; received_materials_now integer;
  fee_now integer; net_now integer; cost_now integer; result_now jsonb; open_count integer; expires_now timestamptz;
begin
  actor:=game_economy.personal_material_actor_v1();
  if p_request is null or p_action not in ('purchase','offer','accept','cancel') then
    raise exception 'Invalid material action request' using errcode='22023';
  end if;

  if p_action in ('purchase','offer') then
    if p_materials is null or p_materials not between 1 and 20 then raise exception 'Invalid material quantity' using errcode='22023'; end if;
    if p_action='purchase' then other_id:=actor; else other_id:=p_subject; end if;
    if p_action='offer' and (other_id is null or other_id=actor or p_gross is null or p_gross not between 20 and 500) then
      raise exception 'Invalid offer' using errcode='22023';
    end if;
  else
    if p_subject is null then raise exception 'Offer is required' using errcode='22023'; end if;
    select * into offer_row from game_economy.personal_material_offers_v1 where id=p_subject;
    if not found then raise exception 'Offer unavailable' using errcode='55000'; end if;
    if p_action='accept' and actor<>offer_row.seller then raise exception 'Only the seller can accept this offer' using errcode='42501'; end if;
    if p_action='cancel' and actor<>offer_row.buyer and actor<>offer_row.seller then raise exception 'Offer unavailable' using errcode='42501'; end if;
    other_id:=case when offer_row.buyer=actor then offer_row.seller else offer_row.buyer end;
  end if;

  -- Same UUID-ordered wallet lock used by migration and gifts, before wallet,
  -- daily-limit, inventory, or offer row locks.
  for account_id in select u from unnest(array[actor,other_id]) as q(u) order by u loop
    perform pg_advisory_xact_lock(hashtextextended(account_id::text,239857));
  end loop;
  day_utc:=(clock_timestamp() at time zone 'UTC')::date;
  select * into prior from game_economy.personal_material_requests_v1 where player=actor and request_id=p_request;
  if found then
    if prior.action is distinct from p_action or prior.subject is distinct from p_subject
      or prior.material_quantity is distinct from p_materials or prior.gross_amount is distinct from p_gross then
      raise exception 'Request id already used for another material action' using errcode='22023';
    end if;
    return prior.result || jsonb_build_object('replayed',true);
  end if;
  if not exists(select 1 from game_economy.personal_wallet_bigint where player=other_id)
    or not exists(select 1 from game_economy.personal_wallet_bigint_ready_players where player=other_id) then
    raise exception 'Other account unavailable for server trade' using errcode='55000';
  end if;

  insert into game_economy.personal_wallet_gift_daily_v1(player,utc_day)
    values(actor,day_utc),(other_id,day_utc) on conflict do nothing;
  perform 1 from game_economy.personal_wallet_gift_daily_v1
    where player in(actor,other_id) and utc_day=day_utc order by player for update;

  if p_action='purchase' then
    cost_now:=p_materials*12;
    -- Like the legacy system shop, this is a wallet debit, not a player transfer.
    -- Do not charge transfer fees or consume either peer-to-peer daily limit.
    wallet_result:=game_economy.apply_personal_wallet_bigint_v1(actor,p_request,'debit',cost_now::bigint,'personal_transfer');
    balance_now:=(wallet_result->>'balance')::bigint;
    insert into game_economy.personal_material_inventory_v1(player,quantity)
      values(actor,p_materials) on conflict(player) do update set quantity=game_economy.personal_material_inventory_v1.quantity+excluded.quantity,updated_at=clock_timestamp()
      returning quantity into own_materials;
    result_now:=jsonb_build_object('enabled',true,'action',p_action,'balance',balance_now,'materials',own_materials,
      'quantity',p_materials,'gross',cost_now,'fee',0,'net',cost_now,'source','server_personal_material_market_v1');
  elsif p_action='offer' then
    select count(*) into open_count from game_economy.personal_material_offers_v1
      where buyer=actor and state='open' and expires_at>clock_timestamp();
    if open_count>=5 then raise exception 'Maximum open offers reached' using errcode='23514'; end if;
    insert into game_economy.personal_material_offers_v1(buyer,seller,material_quantity,gross_amount)
      values(actor,other_id,p_materials,p_gross) returning id,expires_at into buyer_id,expires_now;
    select balance into balance_now from game_economy.personal_wallet_bigint where player=actor;
    select coalesce(quantity,0) into own_materials from game_economy.personal_material_inventory_v1 where player=actor;
    if not found then own_materials:=0; end if;
    result_now:=jsonb_build_object('enabled',true,'action',p_action,'balance',balance_now,'materials',own_materials,
      'offer_id',buyer_id,'buyer',actor,'seller',other_id,'quantity',p_materials,'gross',p_gross,
      'expires_at',expires_now,'source','server_personal_material_market_v1');
  else
    select * into offer_row from game_economy.personal_material_offers_v1 where id=p_subject for update;
    if not found or offer_row.state<>'open' then raise exception 'Offer is no longer open' using errcode='55000'; end if;
    if p_action='accept' then
      if actor<>offer_row.seller then raise exception 'Only the seller can accept this offer' using errcode='42501'; end if;
      if offer_row.expires_at<=clock_timestamp() then raise exception 'Offer expired' using errcode='55000'; end if;
      buyer_id:=offer_row.buyer; seller_id:=offer_row.seller;
      insert into game_economy.personal_material_inventory_v1(player,quantity) values(buyer_id,0),(seller_id,0) on conflict do nothing;
      perform 1 from game_economy.personal_material_inventory_v1 where player in(buyer_id,seller_id) order by player for update;
      select quantity into buyer_materials from game_economy.personal_material_inventory_v1 where player=buyer_id;
      select quantity into seller_materials from game_economy.personal_material_inventory_v1 where player=seller_id;
      if seller_materials<offer_row.material_quantity then raise exception 'Seller has insufficient materials' using errcode='23514'; end if;
      select sent_gross,received_materials into sent_gross_now,received_materials_now
        from game_economy.personal_wallet_gift_daily_v1 where player=buyer_id and utc_day=day_utc;
      if sent_gross_now+offer_row.gross_amount>2000 then raise exception 'Daily outgoing gross limit reached' using errcode='23514'; end if;
      if received_materials_now+offer_row.material_quantity>100 then raise exception 'Daily material receiving limit reached' using errcode='23514'; end if;
      select received_gross,sent_materials into received_gross_now,sent_materials_now
        from game_economy.personal_wallet_gift_daily_v1 where player=seller_id and utc_day=day_utc;
      if received_gross_now+offer_row.gross_amount>3000 then raise exception 'Daily incoming gross limit reached' using errcode='23514'; end if;
      if sent_materials_now+offer_row.material_quantity>100 then raise exception 'Daily material sending limit reached' using errcode='23514'; end if;
      select balance into buyer_balance from game_economy.personal_wallet_bigint where player=buyer_id;
      select balance into seller_balance from game_economy.personal_wallet_bigint where player=seller_id;
      if buyer_balance<offer_row.gross_amount then raise exception 'Buyer has insufficient server wallet balance' using errcode='23514'; end if;
      fee_now:=((tycoon.tax_basis(sent_gross_now+offer_row.gross_amount)+99)/100)-((tycoon.tax_basis(sent_gross_now)+99)/100);
      net_now:=offer_row.gross_amount-fee_now;
      wallet_result:=game_economy.apply_personal_wallet_bigint_v1(buyer_id,p_request,'debit',offer_row.gross_amount::bigint,'personal_transfer');
      buyer_balance:=(wallet_result->>'balance')::bigint;
      wallet_result:=game_economy.apply_personal_wallet_bigint_v1(seller_id,p_request,'credit',net_now::bigint,'personal_transfer');
      seller_balance:=(wallet_result->>'balance')::bigint;
      update game_economy.personal_material_inventory_v1 set quantity=quantity+offer_row.material_quantity,updated_at=clock_timestamp() where player=buyer_id returning quantity into buyer_materials;
      update game_economy.personal_material_inventory_v1 set quantity=quantity-offer_row.material_quantity,updated_at=clock_timestamp() where player=seller_id returning quantity into seller_materials;
      update game_economy.personal_wallet_gift_daily_v1 set sent_gross=sent_gross+offer_row.gross_amount,
        received_materials=received_materials+offer_row.material_quantity where player=buyer_id and utc_day=day_utc;
      update game_economy.personal_wallet_gift_daily_v1 set received_gross=received_gross+offer_row.gross_amount,
        sent_materials=sent_materials+offer_row.material_quantity where player=seller_id and utc_day=day_utc;
      update game_economy.personal_material_offers_v1 set state='accepted',fee_amount=fee_now,net_amount=net_now,resolved_at=clock_timestamp() where id=p_subject;
      insert into game_economy.personal_material_fees_v1(offer_id,buyer,seller,gross_amount,fee_amount)
        values(p_subject,buyer_id,seller_id,offer_row.gross_amount,fee_now);
      if actor=buyer_id then balance_now:=buyer_balance; own_materials:=buyer_materials; else balance_now:=seller_balance; own_materials:=seller_materials; end if;
      result_now:=jsonb_build_object('enabled',true,'action',p_action,'balance',balance_now,'materials',own_materials,
        'offer_id',p_subject,'gross',offer_row.gross_amount,'fee',fee_now,'net',net_now,'quantity',offer_row.material_quantity,
        'source','server_personal_material_market_v1');
    else
      if actor<>offer_row.buyer and actor<>offer_row.seller then raise exception 'Offer unavailable' using errcode='42501'; end if;
      update game_economy.personal_material_offers_v1 set state='cancelled',resolved_at=clock_timestamp() where id=p_subject;
      select balance into balance_now from game_economy.personal_wallet_bigint where player=actor;
      select coalesce(quantity,0) into own_materials from game_economy.personal_material_inventory_v1 where player=actor;
      if not found then own_materials:=0; end if;
      result_now:=jsonb_build_object('enabled',true,'action',p_action,'balance',balance_now,'materials',own_materials,
        'offer_id',p_subject,'quantity',offer_row.material_quantity,'gross',offer_row.gross_amount,'fee',0,'net',0,
        'source','server_personal_material_market_v1');
    end if;
  end if;
  insert into game_economy.personal_material_requests_v1(player,request_id,action,subject,material_quantity,gross_amount,result)
    values(actor,p_request,p_action,p_subject,p_materials,p_gross,result_now);
  return result_now||jsonb_build_object('replayed',false);
end $$;
revoke all on function public.game_personal_material_market_action_v1(text,uuid,uuid,integer,integer) from public,anon;
grant execute on function public.game_personal_material_market_action_v1(text,uuid,uuid,integer,integer) to authenticated;
commit;
