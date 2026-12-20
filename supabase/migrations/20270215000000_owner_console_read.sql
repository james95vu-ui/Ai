begin;

-- Read-only dashboard for the game owner. No email, credentials or session tokens
-- leave the database. Existing owner-write RPCs remain the only mutation paths.
create or replace function public.game_owner_console_read_v1(
  p_view text, p_query text default null, p_player uuid default null
) returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare q text := lower(btrim(coalesce(p_query, '')));
begin
  if public.game_is_owner() is not true then
    raise exception 'Недостаточно прав' using errcode = '42501';
  end if;

  if p_view = 'overview' then
    return jsonb_build_object(
      'users', (select count(*) from auth.users where deleted_at is null and not is_anonymous),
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
$$;
revoke all on function public.game_owner_console_read_v1(text,text,uuid) from public, anon, authenticated;
grant execute on function public.game_owner_console_read_v1(text,text,uuid) to authenticated;
commit;
