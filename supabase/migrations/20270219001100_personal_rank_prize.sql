begin;
create table game_economy.personal_rank_prize_progress_v1(
  player uuid primary key references auth.users(id) on delete cascade,
  claimed_through smallint not null check(claimed_through between 0 and 10)
);
alter table game_economy.personal_rank_prize_progress_v1 enable row level security;
revoke all on game_economy.personal_rank_prize_progress_v1 from public,anon,authenticated,service_role;

-- Existing players can collect their latest verified title, not a bulk payout for all historical titles.
insert into game_economy.personal_rank_prize_progress_v1(player,claimed_through)
select player,attained_rank_index-1 from game_economy.personal_wallet_reward_rank
where attained_rank_index > 1;

create function public.game_personal_rank_prize_v1(p_rank integer default null)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare
  actor uuid := tycoon.private_build_actor();
  thresholds constant bigint[] := array[5000,25000,100000,1000000,2000000,10000000,50000000,100000000,1000000000,18000000000]::bigint[];
  balance_now bigint; attained integer; consumed integer; target integer; prize bigint;
begin
  if p_rank is not null then
    perform public.game_assert_gameplay_allowed();
    if p_rank not between 1 and 10 then
      raise exception 'Invalid rank prize' using errcode='22023';
    end if;
    perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
    perform 1 from game_economy.personal_wallet_bigint where player=actor for update;
  end if;
  select w.balance,greatest(coalesce(r.attained_rank_index,0),game_economy.personal_reward_rank_for_balance_v1(w.balance)),
      coalesce(c.claimed_through,0)
    into balance_now,attained,consumed
    from game_economy.personal_wallet_bigint w
    left join game_economy.personal_wallet_reward_rank r using(player)
    left join game_economy.personal_rank_prize_progress_v1 c using(player)
    where w.player=actor;
  if not found then return jsonb_build_object('ok',false,'error','wallet_unavailable'); end if;
  if p_rank > attained then return jsonb_build_object('ok',false,'error','rank_not_attained'); end if;
  if p_rank <= consumed then
    return jsonb_build_object('ok',true,'replayed',true,'rank_index',p_rank,'reward_coins',0,'balance',balance_now);
  end if;
  target:=coalesce(p_rank,attained);
  select coalesce(sum(thresholds[i]/20),0) into prize from generate_series(consumed+1,target) i;
  if p_rank is not null then
    balance_now:=balance_now+prize;
    insert into game_economy.personal_wallet_bigint_operations
      (player,operation_key,operation_kind,amount,balance_after,source,base_amount,reward_rank_index,reward_multiplier,reward_category)
    values(actor,md5('rank-prize-v1:'||actor::text||':'||target::text)::uuid,
      'credit',prize,balance_now,'gameplay',prize,target,1,'rank_promotion');
    update game_economy.personal_wallet_bigint set balance=balance_now where player=actor;
    insert into game_economy.personal_rank_prize_progress_v1(player,claimed_through)
      values(actor,target) on conflict(player) do update set claimed_through=excluded.claimed_through;
  end if;
  return jsonb_build_object('ok',true,'rank_index',target,'reward_coins',prize,'balance',balance_now);
end $$;
revoke all on function public.game_personal_rank_prize_v1(integer) from public,anon,authenticated,service_role;
grant execute on function public.game_personal_rank_prize_v1(integer) to authenticated;
commit;
