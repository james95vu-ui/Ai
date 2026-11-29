
create or replace function public.game_set_nickname(p_nickname text)
 returns text language plpgsql security definer set search_path = '' as $$
declare actor uuid := (select auth.uid()); chosen_name text := btrim(p_nickname);
 old_name text; allowed_at timestamptz; v_now timestamptz := clock_timestamp();
begin
 if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false) then raise exception 'Требуется вход'; end if;
 if chosen_name is null or char_length(chosen_name) not between 2 and 30 or chosen_name ~ '[[:cntrl:]<>]' then
  raise exception 'Имя: 2–30 символов, без управляющих символов';
 end if;
 insert into public.game_player_profiles(player,nickname,updated_at)
 values(actor,chosen_name,v_now) on conflict(player) do nothing;
 select p.nickname,p.next_name_change_at into old_name,allowed_at
 from public.game_player_profiles p where p.player=actor for update;
 if old_name=chosen_name then return chosen_name; end if;
 if allowed_at is not null and allowed_at>v_now then
  raise exception 'Изменить имя можно после %',to_char(allowed_at at time zone 'UTC','YYYY-MM-DD HH24:MI UTC');
 end if;
 update public.game_player_profiles p set nickname=chosen_name,previous_nickname=old_name,
 previous_name_expires_at=v_now+interval '3 days',next_name_change_at=v_now+interval '7 days',
 updated_at=v_now where p.player=actor;
 return chosen_name;
exception when unique_violation then
 raise exception 'Это имя уже занято. Выберите другое.' using errcode='23505';
end $$;

create or replace function public.game_check_nickname(p_nickname text)
 returns boolean language plpgsql stable security definer set search_path = '' as $$
declare actor uuid := (select auth.uid()); v_name text := btrim(p_nickname);
begin
 if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false) then raise exception 'Требуется вход'; end if;
 if v_name is null or char_length(v_name) not between 2 and 30 or v_name ~ '[[:cntrl:]<>]' then
  raise exception 'Имя: 2–30 символов, без управляющих символов';
 end if;
 return not exists(select 1 from public.game_player_profiles p where lower(btrim(p.nickname))=lower(v_name) and p.player<>actor);
end $$;

create or replace function public.game_finish_registration(p_nickname text,p_avatar_id text,p_city_id text)
 returns text language plpgsql security definer set search_path = '' as $$
begin
 perform public.game_assert_gameplay_allowed();
 perform public.game_set_nickname(p_nickname);
 perform public.game_set_avatar(p_avatar_id);
 return public.city_join(p_city_id);
end $$;

create or replace function public.city_transfer(p_city_id text)
 returns text language plpgsql security definer set search_path = '' as $$
declare actor uuid := (select auth.uid()); v_old_name text; v_old_id text;
 v_new_name text; v_level integer; v_monday date := (date_trunc('week',now() at time zone 'utc'))::date;
begin
 perform public.game_assert_gameplay_allowed();
 if coalesce((auth.jwt()->>'is_anonymous')::boolean,false) then raise exception 'Требуется вход'; end if;
 perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
 select m.city into v_old_name from public.city_members m where m.user_id=actor for update;
 if not found then raise exception 'Сначала выберите город'; end if;
 select c.display_name into v_new_name from public.cities c where c.id=p_city_id;
 if v_new_name is null then raise exception 'Неизвестный город'; end if;
 if v_new_name=v_old_name then return v_new_name; end if;
 select c.id,(select max(l.level) from public.city_levels l where l.required_contribution<=c.total_contribution)
 into v_old_id,v_level from public.cities c where c.display_name=v_old_name;
 if coalesce(v_level,0)<5 then raise exception 'Переезд доступен после 5-го уровня вашего города'; end if;
 if exists(select 1 from public.city_exile_bans b where b.player=actor and b.city_id=p_city_id and b.banned_until>now()) then
  raise exception 'В этот город пока нельзя вернуться'; end if;
 if exists(select 1 from public.city_mayor_terms t where t.city_id=v_old_id and t.week_start=v_monday and t.mayor=actor) then
  raise exception 'Дождитесь окончания срока полномочий мэра'; end if;
 delete from public.city_mayor_deputies d where d.city_id=v_old_id and d.week_start=v_monday and d.deputy=actor;
 update public.city_members m set city=v_new_name,joined_at=clock_timestamp() where m.user_id=actor;
 return v_new_name;
end $$;

revoke execute on function public.game_check_nickname(text),public.game_finish_registration(text,text,text),public.city_transfer(text) from public,anon;
grant execute on function public.game_check_nickname(text),public.game_finish_registration(text,text,text),public.city_transfer(text) to authenticated;
