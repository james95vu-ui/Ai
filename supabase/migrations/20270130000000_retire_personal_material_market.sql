-- Retire only the personal materials market, not city construction or coin exchange.
-- Historical receipts, balances and inventories remain unchanged.
begin;
revoke execute on function public.game_personal_material_market_status_v1() from public, anon, authenticated, service_role;
revoke execute on function public.game_personal_material_market_action_v1(text,uuid,uuid,integer,integer) from public, anon, authenticated, service_role;
commit;
