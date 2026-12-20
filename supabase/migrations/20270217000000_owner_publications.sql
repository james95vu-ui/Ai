begin;
create table game_economy.owner_publications_v1(
 id bigint generated always as identity primary key,
 actor uuid not null, request_id uuid not null,
 kind text not null check(kind in ('event','notice')),
 title text not null check(char_length(title) between 3 and 120),
 body text not null check(char_length(body)<=2000),
 audience text not null check(audience in ('all','city','test')),
 city_id text references public.cities(id),
 starts_at timestamptz not null, ends_at timestamptz not null,
 reward_coins integer not null check(reward_coins between 0 and 10000000),
 cancelled_at timestamptz,
 created_at timestamptz not null default clock_timestamp(),
 unique(actor,request_id),
 check(ends_at>starts_at),
 check((audience='city')=(city_id is not null)),
 check(kind='event' or reward_coins=0)
);
create index owner_publications_v1_active on game_economy.owner_publications_v1(starts_at,ends_at) where cancelled_at is null;
create table game_economy.owner_publication_reads_v1(
 player uuid not null, publication bigint not null references game_economy.owner_publications_v1(id),
 read_at timestamptz not null default clock_timestamp(), dismissed_at timestamptz, primary key(player,publication)
);
create table game_economy.owner_player_presence_v1(
 player uuid primary key references auth.users(id) on delete cascade, seen_at timestamptz not null
);
create index owner_player_presence_v1_seen on game_economy.owner_player_presence_v1(seen_at);
alter table game_economy.owner_publications_v1 enable row level security;
alter table game_economy.owner_publication_reads_v1 enable row level security;
alter table game_economy.owner_player_presence_v1 enable row level security;
revoke all on game_economy.owner_publications_v1,game_economy.owner_publication_reads_v1,game_economy.owner_player_presence_v1 from public,anon,authenticated;

create or replace function public.game_owner_publish_v1(p_kind text,p_data jsonb,p_reason text,p_request uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 actor_id uuid:=auth.uid(); item game_economy.owner_publications_v1%rowtype;
 label text:=btrim(coalesce(p_data->>'title','')); message text:=btrim(coalesce(p_data->>'body',''));
 audience_mode text:=p_data->>'audience'; town text:=nullif(p_data->>'city_id','');
 begins timestamptz; expires timestamptz; reward integer:=0;
begin
 if public.game_is_owner() is not true then raise exception 'Недостаточно прав' using errcode='42501';end if;
 if p_request is null or p_kind is null or p_kind not in ('event','notice')
  or jsonb_typeof(p_data) is distinct from 'object' or octet_length(p_data::text)>12000
  or char_length(label) not between 3 and 120 or char_length(message)>2000
  or audience_mode is null or audience_mode not in ('all','city','test')
  or (audience_mode='city') is distinct from (town is not null)
  or char_length(btrim(coalesce(p_reason,''))) not between 10 and 1000 then
    raise exception 'Проверь данные и причину публикации' using errcode='22023';
 end if;
 if p_kind='notice' and char_length(message)<3 then
   raise exception 'Введите текст объявления' using errcode='22023';
 end if;
 if coalesce(p_data->>'channel','in_game')<>'in_game' then
   raise exception 'Доступен только канал в игре' using errcode='22023';
 end if;
 if town is not null and not exists(select 1 from public.cities where id=town) then
   raise exception 'Город не найден' using errcode='22023';
 end if;
 perform pg_advisory_xact_lock(hashtextextended(actor_id::text,782994));
 select * into item from game_economy.owner_publications_v1 p where p.actor=actor_id and p.request_id=p_request;
 if found then
   if item.kind<>p_kind or item.title<>label or item.body<>message or item.audience<>audience_mode
    or item.city_id is distinct from town
    or (nullif(p_data->>'starts_at','') is not null and item.starts_at<>(p_data->>'starts_at')::timestamptz)
    or (nullif(p_data->>'ends_at','') is not null and item.ends_at<>(p_data->>'ends_at')::timestamptz)
    or item.reward_coins<>coalesce((p_data->>'reward_coins')::integer,0) then
     raise exception 'Повтор с изменёнными данными' using errcode='22023';
   end if;
   return jsonb_build_object('ok',true,'id',item.id,'starts_at',item.starts_at,'ends_at',item.ends_at,'replayed',true);
 end if;
 if (coalesce(p_data->>'starts_at','')<>'' and (p_data->>'starts_at') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$')
  or (coalesce(p_data->>'ends_at','')<>'' and (p_data->>'ends_at') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$') then
   raise exception 'Укажи расписание в UTC' using errcode='22023';
 end if;
 begins:=coalesce(nullif(p_data->>'starts_at','')::timestamptz,statement_timestamp());
 expires:=coalesce(nullif(p_data->>'ends_at','')::timestamptz,begins+interval '7 days');
 if begins<statement_timestamp()-interval '10 minutes' or begins>statement_timestamp()+interval '1 year'
    or expires<=begins or expires>begins+interval '90 days' then
   raise exception 'Срок публикации вне допустимого диапазона' using errcode='22023';
 end if;
 if p_kind='event' then
   reward:=game_economy.admin_integer_v1(p_data,'reward_coins',0,10000000);
 end if;
 insert into game_economy.owner_publications_v1(actor,request_id,kind,title,body,audience,city_id,starts_at,ends_at,reward_coins)
   values(actor_id,p_request,p_kind,label,message,audience_mode,town,begins,expires,reward) returning * into item;
 insert into public.game_admin_audit(actor,action,subject_id,note) values(actor_id,'owner_'||p_kind||'_published',item.id,
   jsonb_build_object('title',label,'starts_at',begins,'ends_at',expires,'audience',audience_mode,'city',town,'reason',btrim(p_reason))::text);
 return jsonb_build_object('ok',true,'id',item.id,'starts_at',begins,'ends_at',expires);
end $$;

create or replace function public.game_owner_publications_v1(p_kind text)
returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if public.game_is_owner() is not true then raise exception 'Недостаточно прав' using errcode='42501';end if;
 return (select coalesce(jsonb_agg(to_jsonb(row_data) order by row_data.id desc),'[]'::jsonb) from (
   select id,title,body,audience,city_id,starts_at,ends_at,reward_coins,cancelled_at
   from game_economy.owner_publications_v1 where kind=p_kind order by id desc limit 50
 ) row_data);
end $$;

create or replace function game_economy.owner_visible_bulletin_v1(p game_economy.owner_publications_v1,p_player uuid,p_city text)
returns boolean language sql stable set search_path='' as $$
 select p.cancelled_at is null and p.starts_at<=statement_timestamp() and p.ends_at>statement_timestamp()
  and (p.audience='all' or (p.audience='city' and p.city_id=p_city) or (p.audience='test' and p.actor=p_player))
  and (p.kind<>'event' or coalesce((select s.value='true'::jsonb from public.game_settings s where s.key='events_enabled'),true));
$$;
revoke all on function game_economy.owner_visible_bulletin_v1(game_economy.owner_publications_v1,uuid,text) from public,anon,authenticated;

create or replace function public.game_player_bulletins_v1(p_read_ids bigint[] default null,p_dismiss boolean default false)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  who uuid:=tycoon.private_build_actor();
  city text:=tycoon.private_build_city(who);
begin
 if coalesce(cardinality(p_read_ids),0)>50 then raise exception 'Слишком много отметок' using errcode='22023';end if;
 insert into game_economy.owner_player_presence_v1 as existing(player,seen_at) values(who,statement_timestamp())
 on conflict(player) do update set seen_at=excluded.seen_at where existing.seen_at<excluded.seen_at-interval '20 seconds';
 if p_read_ids is not null then
   insert into game_economy.owner_publication_reads_v1 as existing(player,publication,dismissed_at)
   select who,p.id,case when p_dismiss and p.kind='notice' then statement_timestamp() end from game_economy.owner_publications_v1 p
     where p.id=any(p_read_ids) and game_economy.owner_visible_bulletin_v1(p,who,city)
   on conflict(player,publication) do update set dismissed_at=coalesce(existing.dismissed_at,excluded.dismissed_at);
 end if;
 return jsonb_build_object('rows',(
   select coalesce(jsonb_agg(to_jsonb(items) order by items.starts_at desc,items.id desc),'[]'::jsonb)
   from (
     select p.id,p.kind,p.title,p.body,p.starts_at,p.ends_at,p.reward_coins,r.publication is not null as read,
       exists(select 1 from game_economy.personal_wallet_bigint_operations w
         where w.player=who and w.operation_key=md5('owner-event-v1:'||p.id::text||':'||who::text)::uuid) as claimed
     from game_economy.owner_publications_v1 p
     left join game_economy.owner_publication_reads_v1 r on r.player=who and r.publication=p.id
     where game_economy.owner_visible_bulletin_v1(p,who,city) and r.dismissed_at is null
     order by p.starts_at desc,p.id desc limit 30
   ) items));
end $$;

create or replace function public.game_player_owner_event_claim_v1(p_event bigint)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 who uuid:=tycoon.private_build_actor(); p game_economy.owner_publications_v1%rowtype; reply jsonb;
begin
 perform public.game_assert_gameplay_allowed();
 select * into p from game_economy.owner_publications_v1 where id=p_event and kind='event' for share;
 if not found or p.reward_coins<1 or game_economy.owner_visible_bulletin_v1(p,who,tycoon.private_build_city(who)) is not true then
   return jsonb_build_object('ok',false,'error','event_unavailable');
 end if;
 reply:=game_economy.credit_personal_reward_v1(who,md5('owner-event-v1:'||p.id::text||':'||who::text)::uuid,p.reward_coins,'achievement');
 if coalesce((reply->>'applied')::boolean,false) or coalesce((reply->>'replayed')::boolean,false) then
  insert into game_economy.owner_publication_reads_v1(player,publication) values(who,p.id) on conflict do nothing;
 end if;
 return reply||jsonb_build_object('ok',coalesce((reply->>'applied')::boolean,false) or coalesce((reply->>'replayed')::boolean,false));
end $$;

create or replace function public.game_owner_cancel_publication_v1(p_id bigint,p_reason text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare item game_economy.owner_publications_v1%rowtype;
begin
 if public.game_is_owner() is not true then raise exception 'Недостаточно прав' using errcode='42501';end if;
 if char_length(btrim(coalesce(p_reason,''))) not between 10 and 1000 then raise exception 'Нужна причина отмены' using errcode='22023';end if;
 update game_economy.owner_publications_v1 set cancelled_at=clock_timestamp()
 where id=p_id and cancelled_at is null returning * into item;
 if not found then return jsonb_build_object('ok',false,'error','already_cancelled');end if;
 insert into public.game_admin_audit(actor,action,subject_id,note)
 values(auth.uid(),'owner_publication_cancelled',p_id,jsonb_build_object('title',item.title,'reason',btrim(p_reason))::text);
 return jsonb_build_object('ok',true,'id',p_id);
end $$;
revoke all on function public.game_owner_cancel_publication_v1(bigint,text) from public,anon,authenticated;
grant execute on function public.game_owner_cancel_publication_v1(bigint,text) to authenticated;
revoke all on function public.game_owner_publish_v1(text,jsonb,text,uuid),public.game_owner_publications_v1(text),
 public.game_player_bulletins_v1(bigint[],boolean),public.game_player_owner_event_claim_v1(bigint) from public,anon,authenticated;
grant execute on function public.game_owner_publish_v1(text,jsonb,text,uuid),public.game_owner_publications_v1(text),
 public.game_player_bulletins_v1(bigint[],boolean),public.game_player_owner_event_claim_v1(bigint) to authenticated;
CREATE OR REPLACE FUNCTION public.game_owner_console_read_v1(p_view text, p_query text DEFAULT NULL::text, p_player uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare q text := lower(btrim(coalesce(p_query, '')));
begin
  if public.game_is_owner() is not true then
    raise exception 'Недостаточно прав' using errcode = '42501';
  end if;

  if p_view = 'overview' then
    return jsonb_build_object(
      'users', (select count(*) from auth.users where deleted_at is null and not is_anonymous),
      'online', (select count(*) from game_economy.owner_player_presence_v1 where seen_at>statement_timestamp()-interval '90 seconds'),
      'chat_reports', (select count(*) from public.game_public_room_reports where status = 'pending'),
      'coin_total', (select coalesce(sum(balance),0)::text from game_economy.personal_wallet_bigint),
      'super_total', (select coalesce(sum(balance),0)::text from game_economy.server_super_coin_wallet_v1),
      'city_total', (select coalesce(sum(city_balance + exchange_fraction),0)::text from tycoon.private_build_accounts),
      'cities', (select coalesce(jsonb_agg(jsonb_build_object('name',c.display_name,'id',c.id,'points',c.total_contribution::text,'budget',
          coalesce((select sum(w.city_balance + w.exchange_fraction) from public.city_members m join tycoon.private_build_accounts w on w.player=m.user_id where m.city=c.display_name),0)::text) order by c.display_name),'[]'::jsonb) from public.cities c),
      'activity', (with hours as (
        select generate_series(date_trunc('hour',now())-interval '23 hours',date_trunc('hour',now()),interval '1 hour') as hour
      ), starts as (
        select date_trunc('hour',created_at) as hour,count(*) as n
        from auth.users where created_at >= date_trunc('hour',now())-interval '23 hours' and not is_anonymous and deleted_at is null group by 1
      ), swaps as (
        select date_trunc('hour',exchanged_at) as hour,count(*) as n
        from game_economy.city_super_exchange_receipts_v1 where exchanged_at >= date_trunc('hour',now())-interval '23 hours' group by 1
      )
      select jsonb_build_array(jsonb_agg(coalesce(starts.n,0) order by hours.hour),jsonb_agg(coalesce(swaps.n,0) order by hours.hour))
      from hours left join starts using(hour) left join swaps using(hour))
    );
  elsif p_view = 'search' then
    if char_length(q) not between 2 and 40 then
      return '[]'::jsonb;
    end if;
    return (select coalesce(jsonb_agg(to_jsonb(t)),'[]'::jsonb) from (
      select p.player as player_id, p.nickname, p.avatar_id, coalesce(m.city,'') as city, r.attained_rank_index as rank
      from public.game_player_profiles p
      join auth.users u on u.id=p.player and u.deleted_at is null and not u.is_anonymous
      left join public.city_members m on m.user_id=p.player
      left join game_economy.personal_wallet_reward_rank r on r.player=p.player
      where strpos(lower(p.nickname),q)>0
      order by (lower(p.nickname)=q) desc, lower(p.nickname), p.player limit 25
    ) t);
  elsif p_view = 'player' then
    return coalesce((
      select jsonb_build_object(
        'player_id',p.player,'nickname',p.nickname,'avatar_id',p.avatar_id,'city',coalesce(m.city,''),'rank',r.attained_rank_index,
        'coins',coalesce(w.balance,0)::text,'super',coalesce(s.balance,0)::text,
        'city_coins',(coalesce(c.city_balance,0) + coalesce(c.exchange_fraction,0))::text,
        'history', (select coalesce(jsonb_agg(to_jsonb(h) order by h.at desc),'[]'::jsonb) from (
          select op.operation_kind as kind,op.amount::text,op.created_at as at
          from game_economy.personal_wallet_bigint_operations op where op.player=p_player order by op.created_at desc limit 20
        ) h),
        'transfers', (select coalesce(jsonb_agg(to_jsonb(g) order by g.at desc),'[]'::jsonb) from (
          select case when t.sender=p_player then 'super_sent' else 'super_received' end as kind,t.amount,t.created_at as at
          from game_economy.super_gift_receipts_v1 t where t.sender=p_player or t.recipient=p_player order by t.created_at desc limit 20
        ) g))
      from public.game_player_profiles p
      join auth.users u on u.id=p.player and u.deleted_at is null and not u.is_anonymous
      left join public.city_members m on m.user_id=p.player
      left join game_economy.personal_wallet_reward_rank r on r.player=p.player
      left join game_economy.personal_wallet_bigint w on w.player=p.player
      left join game_economy.server_super_coin_wallet_v1 s on s.player=p.player
      left join tycoon.private_build_accounts c on c.player=p.player
      where p.player=p_player
    ),'{}'::jsonb);
  end if;
  raise exception 'Неизвестный раздел' using errcode = '22023';
end;
$function$;
notify pgrst,'reload schema';
commit;
