-- Freeze chest progress at its goal. Taps accumulated while full still earn normal rewards, but do not roll into the next chest.
begin;
create or replace function public.game_personal_tap_chest_v2(p_request uuid default null)
returns jsonb language plpgsql volatile security definer set search_path='' as $$
declare
  actor uuid:=(select auth.uid());
  goal constant integer:=1000;
  thresholds constant bigint[]:=array[5000,25000,100000,1000000,2000000,10000000,
    50000000,100000000,1000000000,18000000000]::bigint[];
  balance_now bigint; taps bigint; attained integer; progress_row game_economy.personal_tap_chest_progress%rowtype;
  next_threshold bigint; prize_percent integer; paid bigint; did_replay boolean:=false;
begin
  if actor is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false)
    or not (coalesce(auth.jwt()->'app_metadata'->>'provider'='google',false)
      or coalesce((auth.jwt()->'app_metadata'->'providers')?'google',false)) then
    raise exception 'Google authentication required' using errcode='28000';
  end if;
  perform public.game_assert_gameplay_allowed();
  if p_request is not null and (substring(p_request::text from 15 for 1)<>'4'
    or substring(p_request::text from 20 for 1) not in ('8','9','a','b')) then
    raise exception 'A random UUIDv4 chest request id is required' using errcode='22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(actor::text,741));
  perform pg_advisory_xact_lock(hashtextextended(actor::text,239857));
  select w.balance into balance_now from game_economy.personal_wallet_bigint w
    where w.player=actor for update;
  if not found then return jsonb_build_object('enabled',false,'error','bigint_wallet_not_migrated'); end if;
  select coalesce((select s.taps from tycoon.tap_scores s where s.player=actor),0) into taps;
  insert into game_economy.personal_tap_chest_progress(player,used_taps) values(actor,taps)
    on conflict do nothing;
  select * into strict progress_row from game_economy.personal_tap_chest_progress s where s.player=actor;
  select r.attained_rank_index into attained from game_economy.personal_wallet_reward_rank r where r.player=actor;
  attained:=coalesce(attained,game_economy.personal_reward_rank_for_balance_v1(balance_now));
  next_threshold:=thresholds[attained+1];
  prize_percent:=least(5,10-attained);

  if p_request is not null then
    select r.reward_coins into paid from game_economy.personal_tap_chest_receipts r
      where r.player=actor and r.request_id=p_request;
    did_replay:=found;
    if not did_replay and next_threshold is not null and taps-progress_row.used_taps>=goal then
      paid:=next_threshold*prize_percent/100;
      balance_now:=balance_now+paid;
      insert into game_economy.personal_wallet_bigint_operations
        (player,operation_key,operation_kind,amount,balance_after,source,base_amount,reward_rank_index,reward_multiplier,reward_category)
      values(actor,md5('personal-tap-chest-v2:'||actor::text||':'||p_request::text)::uuid,
        'credit',paid,balance_now,'tap_chest',paid,attained,1,'chest');
      update game_economy.personal_wallet_bigint set balance=balance_now where player=actor;
      update game_economy.personal_tap_chest_progress s
      set used_taps=taps,total_opened=s.total_opened+1 where s.player=actor returning * into progress_row;
      insert into game_economy.personal_tap_chest_receipts values(actor,p_request,paid);
      select r.attained_rank_index into strict attained from game_economy.personal_wallet_reward_rank r where r.player=actor;
      next_threshold:=thresholds[attained+1];
      prize_percent:=least(5,10-attained);
    end if;
  end if;
  return jsonb_build_object('enabled',true,'opened',paid is not null,'replayed',did_replay,
    'reward_coins',paid,'wallet_balance',balance_now,'total_opened',progress_row.total_opened,
    'goal',goal,'progress',least(goal,greatest(0,taps-progress_row.used_taps)),
    'used_taps',progress_row.used_taps,'confirmed_taps',taps,
    'next_rank_index',case when next_threshold is not null then attained+1 end,
    'next_rank_threshold',next_threshold,'reward_percent',case when next_threshold is not null then prize_percent end,
    'next_reward',next_threshold*prize_percent/100);
end $$;

commit;
