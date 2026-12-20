-- Reserved negative ID keeps the new lobby distinct from city/project IDs and their identity sequence.
insert into public.game_public_rooms (id,city_id,project_id,title,kind,enabled) overriding system value
values (-1,null,null,'Общий чат','text',true)
on conflict (id) do nothing;

do $$
begin
  if not exists(select 1 from public.game_public_rooms where id=-1 and city_id is null and project_id is null and kind='text' and title='Общий чат') then
    raise exception 'Reserved global chat room ID is already in use';
  end if;
end $$;

CREATE OR REPLACE FUNCTION public.game_chat_messages(p_room_id bigint, p_limit integer DEFAULT 50)
 RETURNS TABLE(message_id bigint, author uuid, author_name text, body text, created_at timestamp with time zone)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid:=(select auth.uid()); room public.game_public_rooms%rowtype;
begin
 if actor is null then raise exception 'Требуется вход';end if;
 select r.* into room from public.game_public_rooms r where r.id=p_room_id and r.enabled and r.kind='text';
 if not found then raise exception 'Комната недоступна';end if;
 if room.id=-1 and room.city_id is null and room.project_id is null then
   perform public.game_assert_gameplay_allowed();
   if not exists(select 1 from auth.users u where u.id=actor and not coalesce(u.is_anonymous,false) and u.email_confirmed_at is not null)
   then raise exception 'Для общего чата войдите в аккаунт';end if;
 elsif room.city_id is null or (not exists(select 1 from public.city_members m join public.cities c on c.display_name=m.city
   where m.user_id=actor and c.id=room.city_id) and not public.game_is_owner())
 then raise exception 'Доступ к чату другого города запрещён';end if;
 return query select msg.id,msg.author,
 coalesce(profile.nickname,'Игрок '||left(msg.author::text,8)),msg.body,msg.created_at
 from public.game_public_messages msg
 left join public.game_player_profiles profile on profile.player=msg.author
 where msg.room_id=p_room_id and not msg.hidden
 order by msg.created_at desc limit least(greatest(coalesce(p_limit,50),1),100);
end;$function$;
CREATE OR REPLACE FUNCTION public.game_public_send_message(p_room_id bigint, p_body text)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid:=(select auth.uid()); room public.game_public_rooms%rowtype;
 mid bigint; slow_seconds integer:=0; last_at timestamptz;
begin
 perform public.game_assert_gameplay_allowed();
 select * into room from public.game_public_rooms where id=p_room_id and enabled and kind='text';
 if not found then raise exception 'Текстовая комната недоступна';end if;
 if room.id=-1 and room.city_id is null and room.project_id is null then
   if not exists(select 1 from auth.users u where u.id=actor and not coalesce(u.is_anonymous,false) and u.email_confirmed_at is not null)
   then raise exception 'Для общего чата войдите в аккаунт';end if;
 elsif room.city_id is null or not exists(select 1 from public.city_members m join public.cities c on c.display_name=m.city
   where m.user_id=actor and c.id=room.city_id)
 then raise exception 'Это чат другого города';end if;
 if exists(select 1 from public.game_player_sanctions s where s.player=actor and s.scope='public_chat'
 and s.revoked_at is null and s.ends_at>now()) then raise exception 'Отправка сообщений временно ограничена';end if;
 if exists(select 1 from public.game_public_room_mutes where room_id=p_room_id and player=actor and until_at>now())
 then raise exception 'Отправка сообщений временно ограничена';end if;
 if p_body is null or length(trim(p_body))<1 or length(p_body)>1000 then raise exception 'Длина сообщения 1–1000';end if;
 select least(greatest((value#>>'{}')::integer,0),300) into slow_seconds
 from public.game_settings where key='chat_slow_mode_seconds';
 slow_seconds:=coalesce(slow_seconds,0);
 if slow_seconds>0 then
 perform pg_advisory_xact_lock(hashtextextended(actor::text||':'||p_room_id::text,912));
 select max(created_at) into last_at from public.game_public_messages
 where room_id=p_room_id and author=actor;
 if last_at>clock_timestamp()-make_interval(secs=>slow_seconds) then
 raise exception 'Режим медленного чата: подожди перед следующим сообщением';end if;
 end if;
 insert into public.game_public_messages(room_id,author,body) values(p_room_id,actor,trim(p_body))
 returning id into mid;
 return mid;
end;$function$;

revoke execute on function public.game_chat_messages(bigint,integer), public.game_public_send_message(bigint,text) from public, anon;
grant execute on function public.game_chat_messages(bigint,integer), public.game_public_send_message(bigint,text) to authenticated;
