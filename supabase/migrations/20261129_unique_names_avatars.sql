
create unique index if not exists game_player_profiles_nickname_unique_ci
 on public.game_player_profiles (lower(btrim(nickname)));

alter table public.game_player_profiles add column if not exists avatar_id text
 check (avatar_id ~ '^[mf]_(08_11|12_14|15_17|18_21|22_25)_[1-5]$');

create or replace function public.game_set_nickname(p_nickname text)
 returns text language plpgsql security definer set search_path = '' as $$
declare actor uuid := (select auth.uid()); name text := btrim(p_nickname);
 old_name text; allowed_at timestamptz; current_time timestamptz := clock_timestamp();
begin
 if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false) then raise exception 'Требуется вход'; end if;
 if name is null or char_length(name) not between 2 and 30 or name ~ '[[:cntrl:]<>]' then
  raise exception 'Имя: 2–30 символов, без управляющих символов';
 end if;
 insert into public.game_player_profiles(player,nickname,updated_at)
 values(actor,name,current_time) on conflict(player) do nothing;
 select p.nickname,p.next_name_change_at into old_name,allowed_at
 from public.game_player_profiles p where p.player=actor for update;
 if old_name=name then return name; end if;
 if allowed_at is not null and allowed_at>current_time then
  raise exception 'Изменить имя можно после %',to_char(allowed_at at time zone 'UTC','YYYY-MM-DD HH24:MI UTC');
 end if;
 update public.game_player_profiles p set nickname=name,previous_nickname=old_name,
 previous_name_expires_at=current_time+interval '3 days',next_name_change_at=current_time+interval '7 days',
 updated_at=current_time where p.player=actor;
 return name;
exception when unique_violation then
 raise exception 'Это имя уже занято. Выберите другое.' using errcode='23505';
end $$;

create or replace function public.game_set_avatar(p_avatar_id text)
 returns text language plpgsql security definer set search_path = '' as $$
declare actor uuid := (select auth.uid());
begin
 if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false) then raise exception 'Требуется вход'; end if;
 if p_avatar_id is null or p_avatar_id !~ '^[mf]_(08_11|12_14|15_17|18_21|22_25)_[1-5]$' then raise exception 'Недоступный аватар'; end if;
 update public.game_player_profiles set avatar_id=p_avatar_id,updated_at=clock_timestamp() where player=actor;
 if not found then raise exception 'Сначала выберите имя'; end if;
 return p_avatar_id;
end $$;

create or replace function public.game_my_avatar()
 returns text language sql stable security definer set search_path = '' as $$
 select avatar_id from public.game_player_profiles where player=(select auth.uid())
$$;

create or replace function public.game_chat_messages_v2(p_room_id bigint,p_limit integer default 50)
 returns table(message_id bigint,author uuid,author_name text,body text,created_at timestamptz,avatar_id text)
 language plpgsql stable security definer set search_path = '' as $$
begin
 return query select m.message_id,m.author,m.author_name,m.body,m.created_at,p.avatar_id
 from public.game_chat_messages(p_room_id,p_limit) m
 left join public.game_player_profiles p on p.player=m.author
 order by m.created_at desc,m.message_id desc;
end $$;

create or replace function public.game_tap_ranking_v2(p_limit integer default 50)
 returns table(rank bigint,nickname text,taps bigint,earned bigint,avatar_id text)
 language sql stable security definer set search_path = '' as $$
 select row_number() over(order by s.earned desc,s.taps desc,s.player),
 coalesce(p.nickname,'Игрок '||left(s.player::text,8)),s.taps,s.earned,p.avatar_id
 from tycoon.tap_scores s join auth.users u on u.id=s.player
 left join public.game_player_profiles p on p.player=s.player
 where (select auth.uid()) is not null and u.email_confirmed_at is not null and not coalesce(u.is_anonymous,true)
 order by s.earned desc,s.taps desc,s.player
 limit least(greatest(coalesce(p_limit,50),1),100)
$$;

revoke execute on function public.game_set_nickname(text), public.game_set_avatar(text), public.game_my_avatar(), public.game_chat_messages_v2(bigint,integer), public.game_tap_ranking_v2(integer) from public,anon;
grant execute on function public.game_set_nickname(text),public.game_set_avatar(text),public.game_my_avatar(),public.game_chat_messages_v2(bigint,integer),public.game_tap_ranking_v2(integer) to authenticated;
