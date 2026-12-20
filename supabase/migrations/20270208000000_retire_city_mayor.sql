-- Retire the City Mayor feature without deleting historical decisions, complaints or appeals.
-- Keep city transfer's existing level requirement and enforcement of previous bans.
CREATE OR REPLACE FUNCTION public.city_transfer(p_city_id text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid := (select auth.uid()); v_old_name text;
 v_new_name text; v_level integer;
begin
 perform public.game_assert_gameplay_allowed();
 if coalesce((auth.jwt()->>'is_anonymous')::boolean,false) then raise exception 'Требуется вход'; end if;
 perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
 select m.city into v_old_name from public.city_members m where m.user_id=actor for update;
 if not found then raise exception 'Сначала выберите город'; end if;
 select c.display_name into v_new_name from public.cities c where c.id=p_city_id;
 if v_new_name is null then raise exception 'Неизвестный город'; end if;
 if v_new_name=v_old_name then return v_new_name; end if;
 select (select max(l.level) from public.city_levels l where l.required_contribution<=c.total_contribution)
 into v_level from public.cities c where c.display_name=v_old_name;
 if coalesce(v_level,0)<5 then raise exception 'Переезд доступен после 5-го уровня вашего города'; end if;
 if exists(select 1 from public.city_exile_bans b where b.player=actor and b.city_id=p_city_id and b.banned_until>now()) then
  raise exception 'В этот город пока нельзя вернуться'; end if;
 update public.city_members m set city=v_new_name,joined_at=clock_timestamp() where m.user_id=actor;
 return v_new_name;
end $function$;

CREATE OR REPLACE FUNCTION public.game_owner_action(p_action text, p_target text, p_value text, p_reason text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid:=(select auth.uid()); target_user uuid;
 amount bigint; old_amount bigint; new_amount bigint; result jsonb;
begin
 if not public.game_is_owner() then raise exception 'Недостаточно прав'; end if;
 if p_reason is null or length(trim(p_reason))<10 or length(p_reason)>1000
 then raise exception 'Укажи причину действия (10–1000 символов)'; end if;
 if p_action in ('set_coins','add_coins','set_materials','add_materials') then
  begin target_user:=p_target::uuid;
  exception when invalid_text_representation then raise exception 'Неверный ID игрока'; end;
  if not exists(select 1 from auth.users where id=target_user) then raise exception 'Игрок не найден'; end if;
 end if;
 if p_action in ('set_coins','add_coins','set_materials','add_materials') then
  begin amount:=p_value::bigint;
  exception when invalid_text_representation or numeric_value_out_of_range then raise exception 'Неверное количество'; end;
  insert into tycoon.wallets(player,coins,materials) values(target_user,0,0) on conflict(player) do nothing;
  perform 1 from tycoon.wallets where player=target_user for update;
  if p_action like '%coins' then
   select coins into old_amount from tycoon.wallets where player=target_user;
  else
   select materials into old_amount from tycoon.wallets where player=target_user;
  end if;
  new_amount:=case when p_action like 'add_%' then old_amount+amount else amount end;
  if new_amount<0 or new_amount>2147483647 then raise exception 'Значение вне допустимого диапазона'; end if;
  if p_action like '%coins' then
   update tycoon.wallets set coins=new_amount::integer where player=target_user;
  else
   update tycoon.wallets set materials=new_amount::integer where player=target_user;
  end if;
  result:=jsonb_build_object('player',target_user,'before',old_amount,'after',new_amount);
 elsif p_action='announce' then
  if length(p_target)<3 or length(p_target)>120 or length(p_value)<3 or length(p_value)>2000
  then raise exception 'Заголовок 3–120 символов, текст 3–2000'; end if;
  insert into public.game_announcements(title,body)
  values(p_target,p_value) returning jsonb_build_object('announcement_id',id) into result;
 elsif p_action='close_announcement' then
  begin amount:=p_target::bigint;
  exception when others then raise exception 'Неверный ID объявления'; end;
  update public.game_announcements set active=false where id=amount;
  if not found then raise exception 'Объявление не найдено'; end if;
  result:=jsonb_build_object('closed',amount);
 else raise exception 'Неизвестное действие'; end if;
 insert into public.game_admin_audit(actor,action,note)
 values(actor,p_action,concat('target=',left(coalesce(p_target,''),150),'; value=',left(coalesce(p_value,''),200),'; reason=',trim(p_reason),'; result=',result::text));
 return result;
end;$function$;

CREATE OR REPLACE FUNCTION public.game_owner_dashboard()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if not public.game_is_owner() then raise exception 'Недостаточно прав'; end if;
 return jsonb_build_object(
 'users',(select count(*) from auth.users),
 'members',(select count(*) from public.city_members),
 'cities',(select jsonb_agg(jsonb_build_object('id',id,'name',display_name,'points',total_contribution) order by display_name) from public.cities),
 'pending_complaints',(select count(*) from public.city_resident_complaints where status='pending'),
 'validated_complaints',(select count(*) from public.city_resident_complaints where status='validated'),
 'pending_appeals',(select count(*) from public.city_exile_appeals where status='pending'),
 'active_bans',(select count(*) from public.city_exile_bans where banned_until>now()),
 'announcements',(select count(*) from public.game_announcements where active)
 );
end;$function$;

revoke execute on function public.city_elect_mayors(), public.city_mayor_overview(text),
 public.city_appoint_deputy(uuid), public.city_remove_deputy(uuid),
 public.city_mayor_resolve_complaints(uuid,boolean,text) from public, anon, authenticated;
