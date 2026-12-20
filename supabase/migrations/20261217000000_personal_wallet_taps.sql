-- Keep one tap's score, city contribution and wallet credit in one transaction.
-- The legacy no-argument RPC remains compatible for unfenced accounts.
begin;

create table game_economy.personal_tap_request_receipts (
  player uuid not null references auth.users(id) on delete cascade,
  request_id uuid not null,
  taps bigint not null check(taps>=1),
  earned bigint not null check(earned>=1),
  wallet_path text not null check(wallet_path in ('legacy_integer','bigint')),
  wallet_balance bigint not null check(wallet_balance>=0),
  created_at timestamptz not null default clock_timestamp(),
  primary key(player,request_id),
  unique(player,taps)
);
alter table game_economy.personal_tap_request_receipts enable row level security;
revoke all on game_economy.personal_tap_request_receipts from public,anon,authenticated,service_role;

-- Shared score update drives the existing city-contribution trigger and tap ranking.
create function game_economy.increment_authoritative_tap_score_v1(p_player uuid)
returns table(taps bigint,earned bigint)
language plpgsql volatile security definer set search_path='' as $$
declare now_at timestamptz:=clock_timestamp();
begin
 if p_player is null then raise exception 'Authenticated player required' using errcode='28000';end if;
 insert into tycoon.tap_scores(player) values(p_player) on conflict do nothing;
 update tycoon.tap_scores t set
  taps=t.taps+1,earned=t.earned+1,last_tap=now_at,
  day=(now_at at time zone 'utc')::date,
  day_taps=case when t.day=(now_at at time zone 'utc')::date then t.day_taps+1 else 1 end
 where t.player=p_player
 and (t.last_tap is null or t.last_tap<=now_at-interval '200 milliseconds')
 and (case when t.day=(now_at at time zone 'utc')::date then t.day_taps else 0 end)<10000
 returning t.taps,t.earned into taps,earned;
 if not found then raise exception 'Tap cooldown or daily limit reached' using errcode='22023';end if;
 return next;
end $$;
revoke all on function game_economy.increment_authoritative_tap_score_v1(uuid) from public,anon,authenticated,service_role;

-- Preserve the legacy signature/result. Its transaction shares the cutover lock
-- and is rejected for migrated players, preventing cross-version double credit.
create or replace function public.tycoon_record_tap()
returns table(taps bigint,earned bigint)
language plpgsql security definer set search_path='' as $$
declare actor uuid:=(select auth.uid());new_taps bigint;new_earned bigint;
begin
 perform public.game_assert_gameplay_allowed();
 if not exists(select 1 from auth.users u where u.id=actor and (u.is_anonymous is true or u.email_confirmed_at is not null)) then
   raise exception 'Требуется действующий аккаунт';
 end if;
 perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
 if exists(select 1 from game_economy.personal_wallet_bigint where player=actor) then
  raise exception 'Bigint wallet account must use city_record_confirmed_tap_v2' using errcode='55000';
 end if;
 select score.taps,score.earned into new_taps,new_earned
 from game_economy.increment_authoritative_tap_score_v1(actor) as score;
 insert into tycoon.wallets(player,coins,materials) values(actor,20,0)
 on conflict(player) do update set coins=tycoon.wallets.coins+20
 where tycoon.wallets.coins<=2147483627;
 if not found then raise exception 'Server wallet is at its integer ceiling';end if;
 taps:=new_taps;earned:=new_earned;return next;
end $$;
revoke all on function public.tycoon_record_tap() from public,anon;
grant execute on function public.tycoon_record_tap() to authenticated;

-- UUIDv4 request ids let clients repeat a request after a timeout without a second award.
create function public.city_record_confirmed_tap_v2(p_city_id text,p_request uuid)
returns table(taps bigint,earned bigint,replayed boolean,wallet_path text,wallet_balance bigint)
language plpgsql security definer set search_path='' as $$
declare actor uuid:=tycoon.actor();receipt game_economy.personal_tap_request_receipts%rowtype;
 new_taps bigint;new_earned bigint;balance_now bigint;path_now text;wallet_result jsonb;
begin
 perform public.game_assert_gameplay_allowed();
 if coalesce(auth.jwt()->>'is_anonymous','false')='true' then
  raise exception 'Confirmed sign-in required for city taps' using errcode='28000';
 end if;
 if p_request is null or substring(p_request::text from 15 for 1)<>'4'
 or substring(p_request::text from 20 for 1) not in ('8','9','a','b') then
  raise exception 'A random UUIDv4 tap request id is required' using errcode='22023';
 end if;
 perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
 perform 1 from public.city_members m join public.cities c on c.display_name=m.city
 where m.user_id=actor and c.id=p_city_id for update of m;
 if not found then raise exception 'City membership changed' using errcode='42501';end if;
 perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
 select * into receipt from game_economy.personal_tap_request_receipts
 where player=actor and request_id=p_request;
 if found then
  taps:=receipt.taps;earned:=receipt.earned;replayed:=true;
  wallet_path:=receipt.wallet_path;wallet_balance:=receipt.wallet_balance;return next;return;
 end if;

 select score.taps,score.earned into new_taps,new_earned
 from game_economy.increment_authoritative_tap_score_v1(actor) as score;
 select wallet.balance into balance_now from game_economy.personal_wallet_bigint as wallet where wallet.player=actor;
 if found then
  path_now:='bigint';
  wallet_result:=game_economy.apply_personal_wallet_bigint_v1(actor,p_request,'credit',20,'confirmed_tap');
  balance_now:=(wallet_result->>'balance')::bigint;
 else
  path_now:='legacy_integer';
  insert into tycoon.wallets(player,coins,materials) values(actor,20,0)
  on conflict(player) do update set coins=tycoon.wallets.coins+20
  where tycoon.wallets.coins<=2147483627;
  if not found then raise exception 'Server wallet is at its integer ceiling';end if;
  select wallet.coins::bigint into balance_now from tycoon.wallets as wallet where wallet.player=actor;
 end if;
 insert into game_economy.personal_tap_request_receipts(player,request_id,taps,earned,wallet_path,wallet_balance)
 values(actor,p_request,new_taps,new_earned,path_now,balance_now);
 taps:=new_taps;earned:=new_earned;replayed:=false;wallet_path:=path_now;wallet_balance:=balance_now;return next;
end $$;
revoke all on function public.city_record_confirmed_tap_v2(text,uuid) from public,anon;
grant execute on function public.city_record_confirmed_tap_v2(text,uuid) to authenticated;

commit;
