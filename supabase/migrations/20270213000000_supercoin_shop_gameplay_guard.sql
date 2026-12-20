begin;

create or replace function public.game_supercoin_shop_v1(p_item text default null,p_shown_price integer default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  actor uuid := tycoon.private_build_actor();
  cost integer;
  balance_now bigint;
  charged integer := 0;
  failure text;
begin
  if p_item is not null then
    perform public.game_assert_gameplay_allowed();
  end if;
  if not exists (select 1 from game_economy.personal_wallet_bigint_rollout where singleton and enabled)
     or not exists (select 1 from game_economy.personal_wallet_bigint_ready_players where player=actor) then
    return jsonb_build_object('ok',false,'error','wallet_unavailable');
  end if;
  if p_item is null then
    select w.balance into balance_now from game_economy.server_super_coin_wallet_v1 w where w.player=actor;
  else
    select c.price into cost from game_economy.supercoin_shop_catalog_v1 c where c.item=p_item;
    select w.balance into balance_now from game_economy.server_super_coin_wallet_v1 w where w.player=actor for update;
    if cost is null then
      failure := 'item_unavailable';
    elsif not exists(select 1 from game_economy.supercoin_shop_owned_v1 o where o.player=actor and o.item=p_item) then
      if p_shown_price is distinct from cost then
        failure := 'price_changed';
      elsif coalesce(balance_now,0)<cost then
        failure := 'insufficient_funds';
      else
        update game_economy.server_super_coin_wallet_v1 w set balance=w.balance-cost
          where w.player=actor returning w.balance into balance_now;
        insert into game_economy.supercoin_shop_owned_v1(player,item,paid) values(actor,p_item,cost);
        charged := cost;
      end if;
    end if;
  end if;
  return jsonb_build_object('ok',failure is null,'error',failure,'charged',charged,'item',p_item,
    'super_balance',coalesce(balance_now,0)::text,'owned',coalesce(
    (select jsonb_agg(o.item order by o.item) from game_economy.supercoin_shop_owned_v1 o where o.player=actor),'[]'::jsonb));
end $$;
commit;
