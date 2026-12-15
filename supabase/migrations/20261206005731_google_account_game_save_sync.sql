create table if not exists tycoon.game_saves (
  player uuid primary key references auth.users(id) on delete cascade,
  payload jsonb not null check (jsonb_typeof(payload) = 'object'),
  revision bigint not null check (revision > 0),
  updated_at timestamptz not null default clock_timestamp()
);

alter table tycoon.game_saves enable row level security;
revoke all on table tycoon.game_saves from public, anon, authenticated;

create or replace function public.game_save_sync(p_save jsonb default null, p_revision bigint default 0)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  actor uuid := (select auth.uid());
  existing tycoon.game_saves%rowtype;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean, false) then
    raise exception 'Требуется аккаунт Google' using errcode = '28000';
  end if;
  if coalesce((auth.jwt()->'app_metadata'->>'provider') = 'google', false) is false
     and not coalesce((auth.jwt()->'app_metadata'->'providers') ? 'google', false) then
    raise exception 'Требуется аккаунт Google' using errcode = '28000';
  end if;
  if p_revision is null or p_revision < 0 then
    raise exception 'Недопустимая версия сохранения' using errcode = '22023';
  end if;

  if p_save is null then
    select * into existing from tycoon.game_saves where player = actor;
    if not found then
      return jsonb_build_object('ok', true, 'revision', 0, 'save', null, 'updated_at', null);
    end if;
    return jsonb_build_object('ok', true, 'revision', existing.revision, 'save', existing.payload, 'updated_at', existing.updated_at);
  end if;

  if jsonb_typeof(p_save) <> 'object' or octet_length(p_save::text) > 262144 then
    raise exception 'Сохранение имеет неверный формат или слишком большой размер' using errcode = '22023';
  end if;

  insert into tycoon.game_saves(player, payload, revision, updated_at)
  values (actor, p_save, 1, clock_timestamp())
  on conflict (player) do nothing
  returning * into existing;
  if found then
    return jsonb_build_object('ok', true, 'revision', existing.revision, 'save', existing.payload, 'updated_at', existing.updated_at);
  end if;

  select * into existing from tycoon.game_saves where player = actor for update;
  if p_revision <> existing.revision then
    return jsonb_build_object('ok', false, 'conflict', true, 'revision', existing.revision, 'save', existing.payload, 'updated_at', existing.updated_at);
  end if;

  update tycoon.game_saves
  set payload = p_save, revision = existing.revision + 1, updated_at = clock_timestamp()
  where player = actor
  returning * into existing;
  return jsonb_build_object('ok', true, 'revision', existing.revision, 'save', existing.payload, 'updated_at', existing.updated_at);
end;
$$;

revoke execute on function public.game_save_sync(jsonb, bigint) from public, anon;
grant execute on function public.game_save_sync(jsonb, bigint) to authenticated;
