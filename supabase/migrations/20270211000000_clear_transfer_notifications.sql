begin;

-- Keep transfer receipts and notice history intact. Clearing affects only the recipient's inbox.
alter table game_economy.super_gift_notices_v1 add column dismissed_at timestamptz;

create or replace function public.game_super_gift_inbox_v1(p_read_ids bigint[] default null)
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
      where n.recipient=actor and n.dismissed_at is null and n.read_at is null and n.id=any(p_read_ids);
  end if;
  select coalesce(jsonb_agg(jsonb_build_object('id',n.id::text,'sender_nickname',n.sender_nickname,
      'amount',n.amount,'created_at',n.created_at,'unread',n.read_at is null)
      order by (n.read_at is null) desc,n.id desc),'[]'::jsonb)
    into entries from (
    select * from game_economy.super_gift_notices_v1 q where q.recipient=actor and q.dismissed_at is null
    order by (q.read_at is null) desc,q.id desc limit 30
  ) n;
  return jsonb_build_object('entries',entries,'has_unread',exists(
    select 1 from game_economy.super_gift_notices_v1 q where q.recipient=actor and q.dismissed_at is null and q.read_at is null));
end $$;

create function public.game_super_gift_inbox_clear_v1()
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  actor uuid := tycoon.private_build_actor();
begin
  update game_economy.super_gift_notices_v1 n set dismissed_at=statement_timestamp()
    where n.recipient=actor and n.dismissed_at is null;
  return public.game_super_gift_inbox_v1();
end $$;
revoke all on function public.game_super_gift_inbox_clear_v1() from public,anon;
grant execute on function public.game_super_gift_inbox_clear_v1() to authenticated;

commit;
