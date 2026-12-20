begin;

-- A notice comes only from a new settled transfer, never from a retried request.
create table game_economy.super_gift_notices_v1 (
  id bigint generated always as identity primary key,
  recipient uuid not null references auth.users(id) on delete cascade,
  sender_nickname text not null,
  amount integer not null check (amount between 1 and 1000),
  created_at timestamptz not null,
  read_at timestamptz
);
create index super_gift_notices_recipient_v1 on game_economy.super_gift_notices_v1(recipient,id desc);
create index super_gift_notices_unread_v1 on game_economy.super_gift_notices_v1(recipient,id desc) where read_at is null;
alter table game_economy.super_gift_notices_v1 enable row level security;
revoke all on game_economy.super_gift_notices_v1 from public,anon,authenticated;

create function game_economy.notice_confirmed_super_gift_v1()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  insert into game_economy.super_gift_notices_v1(recipient,sender_nickname,amount,created_at)
  values(new.recipient,coalesce((select p.nickname from public.game_player_profiles p where p.player=new.sender),'Игрок'),
    new.amount,new.created_at);
  return new;
end $$;
revoke all on function game_economy.notice_confirmed_super_gift_v1() from public,anon,authenticated;
create trigger notice_confirmed_super_gift_v1 after insert on game_economy.super_gift_receipts_v1
  for each row execute function game_economy.notice_confirmed_super_gift_v1();

create function public.game_super_gift_inbox_v1(p_read_ids bigint[] default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  actor uuid := tycoon.private_build_actor();
  entries jsonb;
begin
  if p_read_ids is not null then
    if cardinality(p_read_ids)>30 then
      raise exception 'At most 30 notifications can be acknowledged at a time' using errcode='22023';
    end if;
    update game_economy.super_gift_notices_v1 n set read_at=statement_timestamp()
      where n.recipient=actor and n.read_at is null and n.id=any(p_read_ids);
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('id',n.id::text,'sender_nickname',n.sender_nickname,
      'amount',n.amount,'created_at',n.created_at,'unread',n.read_at is null)
      order by (n.read_at is null) desc,n.id desc),'[]'::jsonb)
    into entries from (
    select * from game_economy.super_gift_notices_v1 q where q.recipient=actor
    order by (q.read_at is null) desc,q.id desc limit 30
  ) n;
  return jsonb_build_object('entries',entries,'has_unread',exists(
    select 1 from game_economy.super_gift_notices_v1 q where q.recipient=actor and q.read_at is null));
end $$;
revoke all on function public.game_super_gift_inbox_v1(bigint[]) from public,anon;
grant execute on function public.game_super_gift_inbox_v1(bigint[]) to authenticated;

commit;
