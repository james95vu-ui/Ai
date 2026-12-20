-- Route chest rewards to the trusted per-account bigint wallet after cutover.
-- The existing integer RPCs keep their signatures for non-migrated accounts.
begin;

create table game_economy.personal_chest_requests (
  player uuid not null references auth.users(id) on delete cascade,
  request_id uuid not null,
  reward_coins integer not null check (reward_coins in (250,400,800)),
  wallet_balance bigint not null check (wallet_balance >= 0),
  total_opened integer not null check (total_opened > 0),
  opened_at timestamptz not null default clock_timestamp(),
  primary key (player,request_id)
);
alter table game_economy.personal_chest_requests enable row level security;
revoke all on game_economy.personal_chest_requests from public,anon,authenticated,service_role;

create function public.game_personal_chest_status_v1()
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare actor uuid:=tycoon.actor();balance_now bigint;remaining integer;opened integer;
begin
  if actor is null or actor is distinct from (select auth.uid())
    or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers')?'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  select w.balance into balance_now from game_economy.personal_wallet_bigint w where w.player=actor;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated');end if;
  select coalesce(greatest(0,ceil(extract(epoch from c.next_open_at-clock_timestamp())))::integer,0),
    coalesce(c.total_opened,0) into remaining,opened
  from (select actor as player) a left join public.game_player_chests c on c.player=a.player;
  return jsonb_build_object('enabled',true,'remaining_seconds',remaining,'total_opened',opened,
    'wallet_balance',balance_now,'source','server_wallet_bigint');
end $$;
revoke all on function public.game_personal_chest_status_v1() from public,anon;
grant execute on function public.game_personal_chest_status_v1() to authenticated;

create function public.game_personal_open_chest_v1(p_request uuid)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare actor uuid:=tycoon.actor();request_row game_economy.personal_chest_requests%rowtype;
  chest_row public.game_player_chests%rowtype;balance_now bigint;wallet_result jsonb;operation_key uuid;
  prize integer;now_at timestamptz;remaining integer;opened integer;
begin
  if actor is null or actor is distinct from (select auth.uid())
    or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers')?'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_request is null or substring(p_request::text from 15 for 1)<>'4'
    or substring(p_request::text from 20 for 1) not in ('8','9','a','b') then
    raise exception 'A random UUIDv4 chest request id is required' using errcode='22023';
  end if;
  if not exists(select 1 from game_economy.personal_wallet_bigint w where w.player=actor) then
    return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated');
  end if;

  -- Match the legacy chest-first write order. This lets an in-flight legacy open
  -- finish (and be fenced) before this RPC enters the bigint wallet lock domain.
  insert into public.game_player_chests(player) values(actor) on conflict do nothing;
  select * into strict chest_row from public.game_player_chests c where c.player=actor for update;
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select * into request_row from game_economy.personal_chest_requests r
    where r.player=actor and r.request_id=p_request;
  if found then
    return jsonb_build_object('enabled',true,'opened',true,'replayed',true,
      'reward_coins',request_row.reward_coins,'remaining_seconds',14400,
      'total_opened',request_row.total_opened,'wallet_balance',request_row.wallet_balance);
  end if;
  select w.balance into balance_now from game_economy.personal_wallet_bigint w where w.player=actor for update;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated');end if;
  now_at:=clock_timestamp();
  if chest_row.next_open_at>now_at then
    remaining:=greatest(0,ceil(extract(epoch from chest_row.next_open_at-now_at)))::integer;
    return jsonb_build_object('enabled',true,'opened',false,'error','chest_on_cooldown',
      'remaining_seconds',remaining,'total_opened',chest_row.total_opened,'wallet_balance',balance_now);
  end if;

  -- Preserve the live server distribution exactly: the two random() calls are independent.
  prize:=case when random()<0.65 then 250 when random()<0.85 then 400 else 800 end;
  operation_key:=md5('personal-wallet-chest-v1:'||actor::text||':'||p_request::text)::uuid;
  wallet_result:=game_economy.apply_personal_wallet_bigint_v1(actor,operation_key,'credit',prize,'gameplay');
  if coalesce((wallet_result->>'replayed')::boolean,false) then
    raise exception 'Chest wallet operation key already exists without a receipt' using errcode='55000';
  end if;
  balance_now:=(wallet_result->>'balance')::bigint;
  update public.game_player_chests set next_open_at=now_at+interval '4 hours',total_opened=total_opened+1
    where player=actor returning total_opened into opened;
  insert into game_economy.personal_chest_requests(player,request_id,reward_coins,wallet_balance,total_opened)
    values(actor,p_request,prize,balance_now,opened);
  return jsonb_build_object('enabled',true,'opened',true,'replayed',false,'reward_coins',prize,
    'remaining_seconds',14400,'total_opened',opened,'wallet_balance',balance_now);
end $$;
revoke all on function public.game_personal_open_chest_v1(uuid) from public,anon;
grant execute on function public.game_personal_open_chest_v1(uuid) to authenticated;

commit;
