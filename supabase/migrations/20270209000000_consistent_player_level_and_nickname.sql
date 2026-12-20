-- Use the same level for the signed-in profile and the transfer recipient.
-- Administrative grants, returned funds and passive income are not tap progression.
create function game_economy.personal_confirmed_tap_level_v1(p_player uuid)
returns integer language sql stable strict set search_path='' as $$
 select least(20,1+floor(sqrt(greatest(0,coalesce(sum(amount),0))/10000)))::integer
 from game_economy.personal_wallet_bigint_operations
 where player=p_player and operation_kind='credit' and source='confirmed_tap'
$$;
revoke all on function game_economy.personal_confirmed_tap_level_v1(uuid) from public,anon,authenticated;

CREATE OR REPLACE FUNCTION public.game_set_nickname(p_nickname text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid := (select auth.uid()); chosen_name text := btrim(p_nickname);
 old_name text; allowed_at timestamptz; v_now timestamptz := clock_timestamp();
begin
 if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false) then raise exception 'Требуется вход'; end if;
 if chosen_name is null or char_length(chosen_name) not between 2 and 8 or chosen_name ~ '[[:cntrl:]<>]' then
  raise exception 'Имя: 2–8 символов, без управляющих символов';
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
end $function$;

CREATE OR REPLACE FUNCTION public.game_check_nickname(p_nickname text)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare actor uuid := (select auth.uid()); v_name text := btrim(p_nickname);
begin
 if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false) then raise exception 'Требуется вход'; end if;
 if v_name is null or char_length(v_name) not between 2 and 8 or v_name ~ '[[:cntrl:]<>]' then
  raise exception 'Имя: 2–8 символов, без управляющих символов';
 end if;
 return not exists(select 1 from public.game_player_profiles p where lower(btrim(p.nickname))=lower(v_name) and p.player<>actor);
end $function$;

CREATE OR REPLACE FUNCTION public.game_super_gift_verify_v1(p_nickname text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  actor uuid:=tycoon.private_build_actor();
  target record;
  balance_now bigint;
  sent numeric;
  rank_index integer;
  city_name text;
  confirmation uuid;
  clean_name text:=lower(btrim(p_nickname));
  state jsonb;
begin
  perform public.game_assert_gameplay_allowed();
  if not exists(select 1 from game_economy.personal_wallet_bigint where player=actor) then
    return jsonb_build_object('ok',false,'error','wallet_unavailable');
  end if;
  select balance into balance_now from game_economy.server_super_coin_wallet_v1 where player=actor;
  select coalesce(sum(amount),0) into sent from game_economy.super_gift_receipts_v1
    where sender=actor and utc_day=(statement_timestamp() at time zone 'UTC')::date;
  state:=jsonb_build_object('ok',true,'super_balance',coalesce(balance_now,0)::text,'remaining',greatest(0,1000-sent));
  if p_nickname is null then return state; end if;
  if clean_name='' or char_length(clean_name)>32 then return jsonb_build_object('ok',false,'error','invalid_nickname'); end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select p.player,p.nickname,p.avatar_id into target from public.game_player_profiles p
    where lower(btrim(p.nickname))=clean_name
      and exists(select 1 from game_economy.personal_wallet_bigint w where w.player=p.player);
  if not found then return jsonb_build_object('ok',false,'error','not_found'); end if;
  select attained_rank_index into rank_index from game_economy.personal_wallet_reward_rank where player=target.player;
  select city into city_name from public.city_members where user_id=target.player limit 1;
  if target.player<>actor then
    confirmation:=gen_random_uuid();
  insert into game_economy.super_gift_verified_v1 as v(sender,recipient,ticket,nickname,expires_at)
    values(actor,target.player,confirmation,target.nickname,clock_timestamp()+interval '10 minutes')
    on conflict(sender) do update set recipient=excluded.recipient,ticket=excluded.ticket,
      nickname=excluded.nickname,expires_at=excluded.expires_at;
  end if;
  return state||jsonb_build_object('ticket',confirmation,'recipient',jsonb_build_object(
    'is_self',target.player=actor,'nickname',target.nickname,'avatar_id',target.avatar_id,'city',coalesce(city_name,''),
    'rank_index',coalesce(rank_index,0),'level',game_economy.personal_confirmed_tap_level_v1(target.player)));
end $function$;

CREATE OR REPLACE FUNCTION public.game_personal_tap_achievements_status_v1()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare who uuid:=auth.uid();result jsonb;balance_now bigint;rank_now smallint;mult smallint;
begin
  result:=public.game_personal_tap_achievements_status_unranked_v1();
  if coalesce((result->>'enabled')::boolean,false)=false then return result; end if;
  balance_now:=(result->>'balance')::bigint;
  select attained_rank_index into rank_now from game_economy.personal_wallet_reward_rank where player=who;
  rank_now:=coalesce(rank_now,0);mult:=rank_now+1;
  return result||jsonb_build_object('current_rank_index',game_economy.personal_reward_rank_for_balance_v1(balance_now),
    'player_level',game_economy.personal_confirmed_tap_level_v1(who),'attained_rank_index',rank_now,'reward_multiplier',mult,'reward_source','highest_server_attained_rank');
end $function$;
