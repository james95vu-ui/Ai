-- Preserve the first three prices and each rank's level-15 price.
-- Spread the remaining increase evenly across purchases, rounded to 100 coins.
begin;
create or replace function game_economy.personal_critical_price_v1(p_level integer,p_rank integer)
returns bigint language sql immutable strict set search_path='' as $$
  select case
    when p_level between 0 and 2 then 2000+240*p_level+16*p_level*(p_level-1)
    when p_level between 3 and 13 then
      100*round(25.12*power(final_price/2512.0,(p_level-2)/12.0))::bigint
    when p_level=14 then final_price
    else 0
  end
  from (select 72::bigint *
    (array[600,1200,2400,4800,9600,16000,28000,39600,160000,1000000,4000000])[greatest(0,least(p_rank,10))+1] as final_price) prices
$$;
commit;
