-- Private player-to-player chat.
-- Apply as a Supabase migration; every RPC verifies the caller and membership.

create table if not exists public.game_private_conversations (
	id uuid primary key default gen_random_uuid(),
	participant_low uuid not null references auth.users(id) on delete cascade,
	participant_high uuid not null references auth.users(id) on delete cascade,
	created_at timestamptz not null default now(),
	updated_at timestamptz not null default now(),
	last_read_low timestamptz not null default now(),
	last_read_high timestamptz not null default now(),
	constraint game_private_conversations_ordered check (participant_low < participant_high),
	constraint game_private_conversations_pair_unique unique (participant_low, participant_high)
);

create table if not exists public.game_private_messages (
	id bigint generated always as identity primary key,
	conversation_id uuid not null references public.game_private_conversations(id) on delete cascade,
	sender uuid not null references auth.users(id) on delete cascade,
	body text not null check (char_length(body) between 1 and 1000),
	created_at timestamptz not null default now()
);

create table if not exists public.game_private_blocks (
	blocker uuid not null references auth.users(id) on delete cascade,
	blocked uuid not null references auth.users(id) on delete cascade,
	created_at timestamptz not null default now(),
	constraint game_private_blocks_not_self check (blocker <> blocked),
	constraint game_private_blocks_pair_unique unique (blocker, blocked)
);

create index if not exists game_private_messages_conversation_idx
	on public.game_private_messages (conversation_id, id desc);
create index if not exists game_private_messages_sender_idx
	on public.game_private_messages (sender, created_at desc);
create index if not exists game_private_conversations_low_updated_idx
	on public.game_private_conversations (participant_low, updated_at desc);
create index if not exists game_private_conversations_high_updated_idx
	on public.game_private_conversations (participant_high, updated_at desc);
create index if not exists game_player_profiles_nickname_search_idx
	on public.game_player_profiles (lower(nickname) text_pattern_ops);

alter table public.game_private_conversations enable row level security;
alter table public.game_private_messages enable row level security;
alter table public.game_private_blocks enable row level security;

revoke all on table public.game_private_conversations from public, anon, authenticated;
revoke all on table public.game_private_messages from public, anon, authenticated;
revoke all on table public.game_private_blocks from public, anon, authenticated;

-- No client role gets table privileges. RLS stays enabled with no policies;
-- all access is through the participant-checking RPC functions below.

create or replace function public.game_private_search_players(p_query text)
returns table(player_id uuid, nickname text, avatar_id text)
language plpgsql stable security definer
set search_path = ''
as $function$
declare
	actor uuid := (select auth.uid());
	query_text text := lower(trim(coalesce(p_query, '')));
begin
	if actor is null or not exists (
		select 1 from auth.users u
		where u.id = actor and u.email_confirmed_at is not null and not coalesce(u.is_anonymous, true)
	) then
		raise exception 'Войдите в подтверждённый аккаунт Google для личных сообщений';
	end if;
	if char_length(query_text) < 2 or char_length(query_text) > 30 or query_text ~ '[%_]' then
		return;
	end if;
	return query
	select p.player, p.nickname, p.avatar_id
	from public.game_player_profiles p
	join auth.users u on u.id = p.player
	where p.player <> actor
		and lower(p.nickname) like query_text || '%'
		and u.email_confirmed_at is not null
		and not coalesce(u.is_anonymous, true)
		and (u.banned_until is null or u.banned_until <= now())
		and not exists (
			select 1 from public.game_private_blocks b
			where (b.blocker = actor and b.blocked = p.player)
				or (b.blocker = p.player and b.blocked = actor)
		)
	order by lower(p.nickname), p.player
	limit 20;
end;
$function$;

create or replace function public.game_private_open_conversation(p_player_id uuid)
returns uuid
language plpgsql security definer
set search_path = ''
as $function$
declare
	actor uuid := (select auth.uid());
	low_id uuid;
	high_id uuid;
	conversation uuid;
begin
	if actor is null or not exists (
		select 1 from auth.users u
		where u.id = actor and u.email_confirmed_at is not null and not coalesce(u.is_anonymous, true)
	) then
		raise exception 'Войдите в подтверждённый аккаунт Google для личных сообщений';
	end if;
	if p_player_id is null or p_player_id = actor then
		raise exception 'Выберите другого игрока';
	end if;
	if not exists (
		select 1 from public.game_player_profiles p join auth.users u on u.id = p.player
		where p.player = p_player_id and u.email_confirmed_at is not null and not coalesce(u.is_anonymous, true)
		and (u.banned_until is null or u.banned_until <= now())
	) then
		raise exception 'Игрок не найден';
	end if;
	if exists (
		select 1 from public.game_private_blocks b
		where (b.blocker = actor and b.blocked = p_player_id)
			or (b.blocker = p_player_id and b.blocked = actor)
	) then
		raise exception 'Личный диалог недоступен';
	end if;
	low_id := least(actor, p_player_id);
	high_id := greatest(actor, p_player_id);
	insert into public.game_private_conversations(participant_low, participant_high)
	values (low_id, high_id)
	on conflict (participant_low, participant_high) do update
	set updated_at = public.game_private_conversations.updated_at
	returning id into conversation;
	return conversation;
end;
$function$;

create or replace function public.game_private_conversations_v1()
returns table(
	conversation_id uuid,
	partner_id uuid,
	partner_name text,
	partner_avatar_id text,
	last_body text,
	last_sent_at timestamptz,
	unread_count bigint,
	blocked_by_me boolean,
	blocked_me boolean
)
language plpgsql stable security definer
set search_path = ''
as $function$
declare actor uuid := (select auth.uid());
begin
	if actor is null or not exists (
		select 1 from auth.users u
		where u.id = actor and u.email_confirmed_at is not null and not coalesce(u.is_anonymous, true)
	) then
		raise exception 'Войдите в подтверждённый аккаунт Google для личных сообщений';
	end if;
	return query
	select c.id,
		partner.player,
		coalesce(p.nickname, 'Игрок'),
		p.avatar_id,
		last_message.body,
		last_message.created_at,
		(select count(*) from public.game_private_messages unread
			where unread.conversation_id = c.id and unread.sender = partner.player
			and unread.created_at > case when actor = c.participant_low then c.last_read_low else c.last_read_high end),
		exists(select 1 from public.game_private_blocks b where b.blocker = actor and b.blocked = partner.player),
		exists(select 1 from public.game_private_blocks b where b.blocker = partner.player and b.blocked = actor)
	from public.game_private_conversations c
	join lateral (select case when actor = c.participant_low then c.participant_high else c.participant_low end as player) partner on true
	left join public.game_player_profiles p on p.player = partner.player
	left join lateral (
		select m.body, m.created_at
		from public.game_private_messages m
		where m.conversation_id = c.id
		order by m.id desc limit 1
	) last_message on true
	where actor in (c.participant_low, c.participant_high)
	order by coalesce(last_message.created_at, c.updated_at) desc
	limit 100;
end;
$function$;

create or replace function public.game_private_messages_v1(p_conversation_id uuid, p_limit integer default 50)
returns table(message_id bigint, author uuid, author_name text, body text, created_at timestamptz, avatar_id text)
language plpgsql security definer
set search_path = ''
as $function$
declare
	actor uuid := (select auth.uid());
	conversation public.game_private_conversations%rowtype;
begin
	if actor is null or not exists (
		select 1 from auth.users u
		where u.id = actor and u.email_confirmed_at is not null and not coalesce(u.is_anonymous, true)
	) then
		raise exception 'Войдите в подтверждённый аккаунт Google для личных сообщений';
	end if;
	select * into conversation from public.game_private_conversations c
	where c.id = p_conversation_id and actor in (c.participant_low, c.participant_high);
	if not found then
		raise exception 'Личный диалог не найден';
	end if;
	if actor = conversation.participant_low then
		update public.game_private_conversations set last_read_low = now() where id = conversation.id;
	else
		update public.game_private_conversations set last_read_high = now() where id = conversation.id;
	end if;
	return query
	select m.id, m.sender, coalesce(p.nickname, 'Игрок'), m.body, m.created_at, p.avatar_id
	from public.game_private_messages m
	left join public.game_player_profiles p on p.player = m.sender
	where m.conversation_id = conversation.id
	order by m.id desc
	limit least(greatest(coalesce(p_limit, 50), 1), 100);
end;
$function$;

create or replace function public.game_private_send_message(p_conversation_id uuid, p_body text)
returns bigint
language plpgsql security definer
set search_path = ''
as $function$
declare
	actor uuid := (select auth.uid());
	conversation public.game_private_conversations%rowtype;
	message_id bigint;
	last_at timestamptz;
begin
	if actor is null or not exists (
		select 1 from auth.users u
		where u.id = actor and u.email_confirmed_at is not null and not coalesce(u.is_anonymous, true)
	) then
		raise exception 'Войдите в подтверждённый аккаунт Google для личных сообщений';
	end if;
	if p_body is null or char_length(trim(p_body)) < 1 or char_length(p_body) > 1000 then
		raise exception 'Длина сообщения должна быть от 1 до 1000 символов';
	end if;
	select * into conversation from public.game_private_conversations c
	where c.id = p_conversation_id and actor in (c.participant_low, c.participant_high);
	if not found then
		raise exception 'Личный диалог не найден';
	end if;
	if exists (
		select 1 from public.game_private_blocks b
		where (b.blocker = actor and b.blocked in (conversation.participant_low, conversation.participant_high))
			or (b.blocked = actor and b.blocker in (conversation.participant_low, conversation.participant_high))
	) then
		raise exception 'Сообщения в этот диалог недоступны';
	end if;
	if exists (
		select 1 from public.game_player_sanctions s
		where s.player = actor and s.scope = 'public_chat' and s.revoked_at is null and s.ends_at > now()
	) then
		raise exception 'Отправка сообщений временно ограничена';
	end if;
	perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(actor::text || ':private-chat', 912));
	select max(m.created_at) into last_at from public.game_private_messages m where m.sender = actor;
	if last_at > clock_timestamp() - interval '2 seconds' then
		raise exception 'Подожди немного перед следующим сообщением';
	end if;
	insert into public.game_private_messages(conversation_id, sender, body)
	values (conversation.id, actor, trim(p_body))
	returning id into message_id;
	update public.game_private_conversations
	set updated_at = now(),
		last_read_low = case when actor = participant_low then now() else last_read_low end,
		last_read_high = case when actor = participant_high then now() else last_read_high end
	where id = conversation.id;
	return message_id;
end;
$function$;

create or replace function public.game_private_set_block(p_player_id uuid, p_block boolean)
returns boolean
language plpgsql security definer
set search_path = ''
as $function$
declare actor uuid := (select auth.uid());
begin
	if actor is null or not exists (
		select 1 from auth.users u
		where u.id = actor and u.email_confirmed_at is not null and not coalesce(u.is_anonymous, true)
	) then
		raise exception 'Войдите в подтверждённый аккаунт Google для управления блокировками';
	end if;
	if p_player_id is null or p_player_id = actor or not exists (select 1 from auth.users u where u.id = p_player_id) then
		raise exception 'Игрок не найден';
	end if;
	if coalesce(p_block, false) then
		insert into public.game_private_blocks(blocker, blocked) values (actor, p_player_id)
		on conflict (blocker, blocked) do nothing;
	else
		delete from public.game_private_blocks where blocker = actor and blocked = p_player_id;
	end if;
	return coalesce(p_block, false);
end;
$function$;

revoke all on function public.game_private_search_players(text) from public, anon, authenticated;
revoke all on function public.game_private_open_conversation(uuid) from public, anon, authenticated;
revoke all on function public.game_private_conversations_v1() from public, anon, authenticated;
revoke all on function public.game_private_messages_v1(uuid, integer) from public, anon, authenticated;
revoke all on function public.game_private_send_message(uuid, text) from public, anon, authenticated;
revoke all on function public.game_private_set_block(uuid, boolean) from public, anon, authenticated;
grant execute on function public.game_private_search_players(text) to authenticated;
grant execute on function public.game_private_open_conversation(uuid) to authenticated;
grant execute on function public.game_private_conversations_v1() to authenticated;
grant execute on function public.game_private_messages_v1(uuid, integer) to authenticated;
grant execute on function public.game_private_send_message(uuid, text) to authenticated;
grant execute on function public.game_private_set_block(uuid, boolean) to authenticated;
