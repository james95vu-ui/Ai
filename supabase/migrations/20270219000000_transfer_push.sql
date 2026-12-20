begin;

-- A private, expiring opt-in per Android installation. No tokens can be read by clients.
create table game_economy.transfer_push_device (
  binding uuid primary key,
  player uuid not null references auth.users(id) on delete cascade,
  token text not null unique check (length(token) between 40 and 4096),
  renewed_at timestamptz not null default now()
);
create index transfer_push_device_player on game_economy.transfer_push_device(player);
create table game_economy.transfer_push_outbox (
  notice_id bigint not null references game_economy.super_gift_notices_v1(id) on delete cascade,
  binding uuid not null references game_economy.transfer_push_device(binding) on delete cascade,
  ready_at timestamptz not null default now(),
  lease uuid,
  attempts integer not null default 0,
  primary key(notice_id,binding)
);
create index transfer_push_ready on game_economy.transfer_push_outbox(ready_at);
alter table game_economy.transfer_push_device enable row level security;
alter table game_economy.transfer_push_outbox enable row level security;
revoke all on game_economy.transfer_push_device, game_economy.transfer_push_outbox from public,anon,authenticated,service_role;

create function public.game_transfer_push_bind_v1(p_binding uuid,p_token text default null)
returns boolean language plpgsql volatile security definer set search_path='' as $$
declare actor uuid := tycoon.private_build_actor();
begin
  if p_binding is null then return false; end if;
  if p_token is null then
    delete from game_economy.transfer_push_device where binding=p_binding and player=actor;
    return found;
  end if;
  perform public.game_assert_gameplay_allowed();
  if length(p_token) not between 40 and 4096 or p_token !~ '^[A-Za-z0-9_:.~-]+$' then return false; end if;
  perform pg_advisory_xact_lock(hashtextextended(p_binding::text,9462));
  perform pg_advisory_xact_lock(hashtextextended(p_token,9463));
  if exists(select 1 from game_economy.transfer_push_device where binding=p_binding and player<>actor) then
    return false;
  end if;
  delete from game_economy.transfer_push_device where token=p_token and binding<>p_binding;
  insert into game_economy.transfer_push_device(binding,player,token) values(p_binding,actor,p_token)
  on conflict(binding) do update set token=excluded.token, renewed_at=now()
    where game_economy.transfer_push_device.player=actor;
  return found;
end $$;

create function game_economy.enqueue_transfer_push()
returns trigger language plpgsql security definer set search_path='' as $$
begin
  insert into game_economy.transfer_push_outbox(notice_id,binding)
  select new.id,d.binding from game_economy.transfer_push_device d
   where d.player=new.recipient and d.renewed_at > now()-interval '30 days'
  on conflict do nothing;
  return new;
end $$;
create trigger enqueue_transfer_push after insert on game_economy.super_gift_notices_v1
  for each row execute function game_economy.enqueue_transfer_push();

create function public.game_transfer_push_claim_v1(p_lease uuid)
returns table(notice_id text,binding uuid,token text)
language plpgsql volatile security definer set search_path='' as $$
begin
  if p_lease is null then raise exception 'Missing push lease'; end if;
  delete from game_economy.transfer_push_device where renewed_at<=now()-interval '30 days';
  delete from game_economy.transfer_push_outbox q using game_economy.super_gift_notices_v1 n
    where n.id=q.notice_id and (n.read_at is not null or n.dismissed_at is not null
      or n.created_at<=now()-interval '24 hours' or (q.attempts>=6 and q.ready_at<=now()));
  return query
    with candidates as (
      select q.notice_id,q.binding from game_economy.transfer_push_outbox q
      join game_economy.super_gift_notices_v1 n on n.id=q.notice_id
      where q.ready_at<=now() and q.attempts<6 and n.read_at is null and n.dismissed_at is null
      order by q.ready_at,q.notice_id limit 16 for update of q skip locked
    ), claimed as (
      update game_economy.transfer_push_outbox q
      set lease=p_lease,ready_at=now()+interval '2 minutes',attempts=q.attempts+1
      from candidates c where q.notice_id=c.notice_id and q.binding=c.binding
      returning q.notice_id,q.binding
    )
    select c.notice_id::text,c.binding,d.token from claimed c
    join game_economy.transfer_push_device d on d.binding=c.binding;
end $$;

create function public.game_transfer_push_finish_v1(p_lease uuid,p_notice bigint,p_binding uuid,p_token text,p_result text)
returns boolean language plpgsql volatile security definer set search_path='' as $$
begin
  if not exists(select 1 from game_economy.transfer_push_outbox q
    where q.lease=p_lease and q.notice_id=p_notice and q.binding=p_binding for update) then return false; end if;
  if p_result='unregistered' then
    -- A response for an old token must not revoke a newly refreshed installation.
    delete from game_economy.transfer_push_device where binding=p_binding and token=p_token;
    if found then return true; end if;
    p_result := 'retry';
  end if;
  if p_result='sent' then
    delete from game_economy.transfer_push_outbox where notice_id=p_notice and binding=p_binding;
  elsif p_result='retry' then
    update game_economy.transfer_push_outbox
      set lease=null,ready_at=now()+interval '1 minute'*power(2,least(attempts,5))
      where notice_id=p_notice and binding=p_binding;
  else
    return false;
  end if;
  return true;
end $$;

revoke all on function game_economy.enqueue_transfer_push() from public,anon,authenticated,service_role;
revoke all on function public.game_transfer_push_bind_v1(uuid,text) from public,anon,authenticated;
grant execute on function public.game_transfer_push_bind_v1(uuid,text) to authenticated;
revoke all on function public.game_transfer_push_claim_v1(uuid) from public,anon,authenticated;
revoke all on function public.game_transfer_push_finish_v1(uuid,bigint,uuid,text,text) from public,anon,authenticated;
grant execute on function public.game_transfer_push_claim_v1(uuid) to service_role;
grant execute on function public.game_transfer_push_finish_v1(uuid,bigint,uuid,text,text) to service_role;
commit;
