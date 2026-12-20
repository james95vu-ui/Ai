create table game_economy.release_push_state (
  singleton boolean primary key default true check (singleton),
  enabled_since timestamptz not null default now(),
  sent_code bigint not null default 0,
  pending_code bigint not null default 0,
  lease uuid,
  lease_until timestamptz
);
insert into game_economy.release_push_state default values;
alter table game_economy.release_push_state enable row level security;
revoke all on game_economy.release_push_state from public, anon, authenticated, service_role;

create function public.game_release_push_claim_v1(p_code bigint, p_published timestamptz, p_lease uuid)
returns boolean language plpgsql volatile security definer set search_path = '' as $$
begin
  if p_lease is null or p_code is null or p_code not between 1 and 999999999999
      or p_published is null or p_published > now() then return false; end if;
  update game_economy.release_push_state
     set pending_code = p_code, lease = p_lease, lease_until = now() + interval '2 minutes'
   where singleton and p_published >= enabled_since and p_code > sent_code
     and p_code >= pending_code and (lease_until is null or lease_until < now());
  return found;
end $$;

create function public.game_release_push_finish_v1(p_lease uuid)
returns boolean language plpgsql volatile security definer set search_path = '' as $$
begin
  update game_economy.release_push_state
     set sent_code = pending_code, lease = null, lease_until = null
   where singleton and lease = p_lease and lease_until >= now();
  return found;
end $$;

revoke all on function public.game_release_push_claim_v1(bigint,timestamptz,uuid), public.game_release_push_finish_v1(uuid)
  from public, anon, authenticated;
grant execute on function public.game_release_push_claim_v1(bigint,timestamptz,uuid), public.game_release_push_finish_v1(uuid)
  to service_role;
