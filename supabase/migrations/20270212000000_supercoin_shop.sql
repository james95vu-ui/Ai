begin;

create table game_economy.supercoin_shop_catalog_v1 (
  item text primary key,
  price integer not null check (price > 0)
);
insert into game_economy.supercoin_shop_catalog_v1(item,price) values
  ('ruby',199),
  ('lunar_crescent',149),
  ('tower_keeper',99),
  ('aurora',399),
  ('fire_vortex',799),
  ('iron_chain',79),
  ('blossom',49),
  ('dragon_crystal',699),
  ('royal_jewel',999),
  ('amethyst',249),
  ('flame',299),
  ('lightning',349),
  ('thorn',599),
  ('star_laurel',499),
  ('mountain_peak',199),
  ('tower_emerald',49),
  ('wolf_emerald',149),
  ('city_awakening',299),
  ('restoration_fireworks',249),
  ('eagle_guardian',299),
  ('golden_crescent',399),
  ('phoenix_gold',79),
  ('sunburst',199),
  ('lightning_crystal',149),
  ('comet',99),
  ('frost_star',299),
  ('laurel_wreath',299),
  ('eternal_flame',299),
  ('amethyst_cluster',399),
  ('chechen_flag',199),
  ('moon_mountain',99),
  ('sakura_branch',499),
  ('golden_compass',699),
  ('gold_name',39),
  ('pearl_name',39),
  ('crimson_name',19),
  ('coral_name',19),
  ('amber_name',19),
  ('mint_name',19),
  ('emerald_name',19),
  ('teal_name',29),
  ('cyan_name',29),
  ('sky_name',29),
  ('blue_name',29),
  ('violet_name',29),
  ('magenta_name',29),
  ('pink_name',29),
  ('platinum_name',49),
  ('chat_gold',49),
  ('chat_tower',99),
  ('chat_ice',79),
  ('chat_leaves',99),
  ('chat_fire',149),
  ('chat_stars',149),
  ('chat_equalizer',199),
  ('chat_hearts',199),
  ('chat_wings',249),
  ('chat_crown',299),
  ('chat_water',249),
  ('chat_rose',349),
  ('chat_bg_sunset',29),
  ('chat_bg_iron',39),
  ('chat_bg_moon',49),
  ('chat_bg_citadel',59),
  ('chat_bg_bridge',69),
  ('chat_bg_autumn',79),
  ('chat_bg_snow',89),
  ('chat_bg_gate',99),
  ('chat_bg_highlands',119),
  ('chat_bg_firelight',149),
  ('world_night_mosque',299),
  ('world_waterfall',399);

create table game_economy.supercoin_shop_owned_v1 (
  player uuid not null references auth.users(id) on delete cascade,
  item text not null references game_economy.supercoin_shop_catalog_v1(item),
  paid integer not null check (paid > 0),
  bought_at timestamptz not null default now(),
  primary key (player,item)
);
alter table game_economy.supercoin_shop_catalog_v1 enable row level security;
alter table game_economy.supercoin_shop_owned_v1 enable row level security;
revoke all on game_economy.supercoin_shop_catalog_v1,game_economy.supercoin_shop_owned_v1 from public,anon,authenticated;

create function public.game_supercoin_shop_v1(p_item text default null,p_shown_price integer default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
  actor uuid := tycoon.private_build_actor();
  cost integer;
  balance_now bigint;
  charged integer := 0;
  failure text;
begin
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
revoke all on function public.game_supercoin_shop_v1(text,integer) from public,anon;
grant execute on function public.game_supercoin_shop_v1(text,integer) to authenticated;

commit;
