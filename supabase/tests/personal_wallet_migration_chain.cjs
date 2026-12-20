// Migration-chain smoke test on an isolated PGlite database only.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { PGlite } = require('@electric-sql/pglite');

const fresh = '00000000-0000-4000-8000-000000000240';
const legacy = '00000000-0000-4000-8000-000000000241';
const peer = '00000000-0000-4000-8000-000000000242';
const lib = path.join(__dirname, '../migrations');
const old = path.join(__dirname, '../../vozrozhdenie-chr-android/supabase/migrations');
const nonce = n => '00000000-1000-4000-8000-' + String(n).padStart(12, '0');

async function run(db) {
  const exec = sql => db.exec(sql);
  const one = async (sql, args) => (await db.query(sql, args)).rows[0];
  const val = async (sql, args) => Object.values(await one(sql, args))[0];
  const actor = async id => { await exec("reset role; set test.actor='" + id + "'; set role authenticated"); };
  const apply = async (dir, name) => {
    try { await exec(fs.readFileSync(path.join(dir, name), 'utf8')); }
    catch (e) { throw new Error('Migration failed: ' + name + ': ' + e.message, {cause:e}); }
  };

  // Supabase auth and sanctions stand-ins; legacy economy functions come from the repository.
  await exec("create role anon; create role authenticated; create role service_role; create schema auth; grant usage on schema auth to authenticated;"
    + "create table auth.users(id uuid primary key,email_confirmed_at timestamptz,is_anonymous boolean not null default false,raw_user_meta_data jsonb not null default '{}');"
    + "create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('test.actor',true),'')::uuid $$;"
    + "create function auth.jwt() returns jsonb language sql stable as $$ select '{\"app_metadata\":{\"provider\":\"google\"},\"is_anonymous\":false}'::jsonb $$;"
    + "create function public.game_assert_gameplay_allowed() returns void language plpgsql stable security definer set search_path='' as $$ begin if auth.uid() is null then raise exception 'Sign-in required'; end if; end $$;"
    + "create table public.city_members(user_id uuid not null,city text not null);");
  for (const prefix of ['001','003','004','005','029','030','031','032','033']) {
    await apply(old, fs.readdirSync(old).find(name => name.startsWith(prefix + '_')));
  }
  await exec("insert into auth.users(id,email_confirmed_at) values ('" + fresh + "',now()),('" + legacy + "',now());"
    + "insert into auth.users(id,email_confirmed_at) values ('" + peer + "',now());"
    + "insert into public.cities(id,display_name) values ('chain-town','Chain Town');"
    + "insert into public.city_members(user_id,city) values ('" + fresh + "','Chain Town'),('" + legacy + "','Chain Town');"
    + "insert into tycoon.wallets(player,coins) values ('" + fresh + "',0),('" + legacy + "',100),('" + peer + "',0);");

  await exec("create table public.game_player_profiles(player uuid primary key,nickname text,avatar_id text); insert into public.game_player_profiles values ('" + peer + "','Peer','m_18_21_1');");
  const names = fs.readdirSync(lib).filter(s => /^\d{14}_.+\.sql$/.test(s) && s.slice(0,14) >= '20261214000000').sort();
  assert.ok(names.includes('20270104000000_personal_material_market.sql'));
  await apply(lib,'20261206005731_google_account_game_save_sync.sql');
  await apply(lib,'20261213235900_legacy_wallet_status_bridge.sql');
  await actor(legacy);
  assert.deepEqual(await val('select public.game_personal_manager_income_status_v1()'),{enabled:false,source:'legacy_save'});
  await exec('reset role; set role anon');
  await assert.rejects(db.query('select public.game_personal_manager_income_status_v1()'), e=>e.code==='42501');
  await exec('reset role');
  const marketRetirement = "20270130000000_retire_personal_material_market.sql";
  assert.ok(names.includes(marketRetirement));
  for (const name of names) {
    if (name === marketRetirement) continue;
    await apply(lib,name);
    if (name.startsWith('20261216000000')) {
      await actor(legacy);
      await assert.rejects(db.query('select public.game_personal_manager_income_status_v1()'), e=>e.code==='55000');
      await exec('reset role');
    }
  }
  await actor(legacy);
  assert.equal((await val('select public.game_personal_manager_income_status_v1()')).error,'bigint_wallet_not_migrated');
  await exec('reset role');
  assert.deepEqual(await one('select enabled,legacy_writers_fenced from game_economy.personal_wallet_bigint_rollout'),{enabled:false,legacy_writers_fenced:false});
  assert.equal(await val('select count(*)::integer from game_economy.personal_wallet_bigint'),0);
  assert.equal(await val('select enabled from game_economy.personal_coin_hunter_rules_v1'),false);
  assert.equal(await val('select enabled from game_economy.personal_tower_guard_rules_v1'),false);
  await actor(legacy);
  assert.equal((await val('select public.game_personal_wallet_bigint_v1()')).enabled,false);
  await val("select * from public.city_record_confirmed_tap_v2('chain-town',$1)",[nonce(1)]);
  await exec('reset role');
  assert.equal(await val('select coins from tycoon.wallets where player=$1',[legacy]),120);
  assert.equal(await val('select coins from tycoon.wallets where player=$1',[fresh]),0);

  const guest = '00000000-0000-4000-8000-000000000243';
  await db.query('insert into auth.users(id,is_anonymous) values($1,true)',[guest]);
  await actor(guest);
  await one('select * from public.tycoon_record_tap()');
  await exec('reset role');
  assert.equal(await val('select coins from tycoon.wallets where player=$1',[guest]),20,'legacy guests retain server taps before the rollout');
  await db.query('insert into game_economy.personal_wallet_bigint_ready_players(player) values($1)',[fresh]);
  await exec('set role service_role');
  const snapshot = await val('select game_economy.migrate_personal_wallet_bigint_v1($1)',[fresh]);
  assert.equal(snapshot.balance,0);
  assert.equal((await val('select game_economy.migrate_personal_wallet_bigint_v1($1)',[fresh])).already_migrated,true);
  await exec('reset role');
  await db.query('insert into game_economy.personal_wallet_bigint_ready_players(player) values($1)',[peer]);
  await exec('set role service_role');
  assert.equal((await val('select game_economy.migrate_personal_wallet_bigint_v1($1)',[peer])).balance,0);
  await exec('reset role; update game_economy.personal_wallet_bigint_rollout set enabled=true,legacy_writers_fenced=true');
  await actor(fresh);
  assert.equal((await val('select public.game_personal_wallet_bigint_v1()')).balance,0);
  await assert.rejects(db.query('select * from public.tycoon_record_tap()'),e=>e.code==='55000');
  const tap = await one("select * from public.city_record_confirmed_tap_v3('chain-town',$1)",[nonce(2)]);
  assert.equal(Number(tap.wallet_balance),20);
  assert.equal((await one("select * from public.city_record_confirmed_tap_v3('chain-town',$1)",[nonce(2)])).replayed,true);
  const daily = await val('select public.game_personal_claim_daily_login_v1()');
  assert.equal(daily.reward_coins,500);
  assert.equal((await val('select public.game_personal_claim_daily_login_v1()')).reward_coins,500);
  const shop = await val("select public.game_personal_material_market_action_v1('purchase',$1,null,1,null)",[nonce(3)]);
  assert.equal(shop.balance,508);
  assert.equal(shop.materials,1);
  await actor(peer);
  assert.equal((await val('select public.game_personal_claim_daily_login_v1()')).reward_coins,500);
  const offer = await val("select public.game_personal_material_market_action_v1('offer',$1,$2,1,20)",[nonce(4),fresh]);
  await actor(fresh);
  const settlement = await val("select public.game_personal_material_market_action_v1('accept',$1,$2,null,null)",[nonce(5),offer.offer_id]);
  assert.deepEqual([settlement.balance,settlement.materials,settlement.fee,settlement.net],[527,0,1,19]);
  assert.equal((await val("select public.game_personal_material_market_action_v1('accept',$1,$2,null,null)",[nonce(5),offer.offer_id])).replayed,true);
  await actor(peer);
  assert.equal((await val('select public.game_personal_wallet_bigint_v1()')).balance,480);
  await actor(fresh);

  const exchange = (units, rate, key) =>
    val('select public.game_city_coin_exchange_v1($1,$2,$3)',[units,rate,nonce(key)]);
  assert.equal((await val('select public.game_city_coin_exchange_status_v1()')).enabled,false);
  assert.equal((await exchange(2,1000,6)).error,'exchange_not_enabled');
  await exec('reset role; set role anon');
  await assert.rejects(db.query('select public.game_city_coin_exchange_status_v1()'),e=>e.code==='42501');
  await exec('reset role; update game_economy.city_coin_exchange_rules_v1 set enabled=true');
  await actor(legacy);
  assert.equal((await exchange(2,1000,6)).error,'personal_wallet_required');
  await actor(peer);
  assert.equal((await exchange(2,1000,6)).error,'city_membership_required');
  await actor(fresh);
  const quote = await val('select public.game_city_coin_exchange_status_v1()');
  assert.deepEqual([quote.rate,quote.remaining,quote.personal_balance,quote.city_balance],[1000,1000,'527','0']);
  assert.equal((await exchange(2,999,6)).error,'rate_changed');
  assert.equal((await exchange(1001,1000,6)).error,'daily_limit');
  assert.equal((await exchange(1,1000,6)).error,'insufficient_personal_balance');
  assert.equal((await exchange(0,1000,6)).error,'invalid_amount');
  await exec('reset role');
  await val("select game_economy.apply_personal_wallet_bigint_v1($1,$2,'credit',1000000,'gameplay')",[fresh,nonce(90)]);
  await db.query('insert into tycoon.private_build_accounts(player,city_balance) values($1,9223372036854775807)',[fresh]);
  await actor(fresh);
  await assert.rejects(exchange(1,1000,7),e=>e.code==='22003');
  assert.equal((await val('select public.game_city_coin_exchange_status_v1()')).personal_balance,'1000527','credit failure rolls back debit');
  await exec("reset role; update tycoon.private_build_accounts set city_balance=0 where player='"+fresh+"'");
  await actor(fresh);
  const completed = await exchange(1000,1000,6);
  assert.deepEqual([completed.ok,completed.personal_spent,completed.personal_balance,completed.city_balance],[true,'1000000','527','1000']);
  assert.equal((await exchange(1000,1000,6)).replayed,true);
  assert.equal((await exchange(1,1000,6)).error,'request_conflict');
  assert.equal((await val('select public.private_build_view_v1()')).city_balance,1000);
  assert.equal((await val('select public.game_city_coin_exchange_status_v1()')).remaining,0);
  assert.equal((await exchange(1,1000,8)).error,'daily_limit');
  await assert.rejects(db.query('select * from game_economy.city_coin_exchange_receipts_v1'),e=>e.code==='42501');

  await exec('reset role; update game_economy.personal_wallet_bigint_rollout set enabled=false');
  await actor(fresh);
  assert.equal((await val('select public.game_personal_wallet_bigint_v1()')).enabled,false);
  await assert.rejects(db.query('select * from public.tycoon_record_tap()'),e=>e.code==='55000');
  await exec('reset role');
  assert.equal(Number(await val('select balance from game_economy.personal_wallet_bigint where player=$1',[fresh])),527);
  assert.equal(await val('select coins from tycoon.wallets where player=$1',[fresh]),0);
  // Super coins are only issued for unique confirmed bigint tap receipts.
  await exec('reset role; update game_economy.personal_wallet_bigint_rollout set enabled=true');
  await actor(fresh);
  assert.equal((await val('select public.game_city_super_exchange_status_v1()')).enabled,false);
  await exec('reset role; update game_economy.city_super_exchange_rules_v1 set enabled=true');
  await actor(fresh);
  const initialSuper = await val('select public.game_city_super_exchange_status_v1()');
  assert.equal(initialSuper.super_balance,'1');
  const superStatus = () => val('select public.game_city_super_exchange_status_v1()');
  const superExchange = (units,key,rate=initialSuper.rate,fee=5) =>
    val('select public.game_city_super_exchange_v2($1,$2,$3,$4)',[units,rate,nonce(key),fee]);
  assert.ok(initialSuper.rate>=30 && initialSuper.rate<=120,'Hourly rate range');
  assert.ok(initialSuper.rate_seconds>0 && initialSuper.rate_seconds<=1200,'Quote expiration');
  assert.equal((await superStatus()).rate,initialSuper.rate);
  assert.equal(initialSuper.fee_percent,5);
  assert.equal(initialSuper.limit_window_seconds,18000);
  assert.equal((await superExchange(10,110,10)).error,'rate_changed');
  assert.equal((await superExchange(10,110,initialSuper.rate,0)).error,'fee_changed');
  assert.equal((await superExchange(0,110)).error,'invalid_amount');
  assert.equal((await superExchange(10,110)).error,'insufficient_super_balance');
  assert.equal((await val('select public.game_city_super_exchange_v1(10,10,$1)',[nonce(110)])).error,'client_update_required');
  await exec('reset role');
  await db.query("insert into game_economy.city_super_exchange_receipts_v1(player,request_id,utc_day,city_units,super_after,city_after,exchanged_at) values($1,$2,current_date-1,10,0,10,null)",[fresh,nonce(900)]);
  const nextRate=await val("select game_economy.city_super_hourly_rate_v1(date_bin(interval '20 minutes',statement_timestamp(),'2000-01-01 00:00:00+00'::timestamptz)+interval '20 minutes')");
  assert.ok(nextRate>=30 && nextRate<=120 && nextRate!==initialSuper.rate);
  await db.query("update tycoon.tap_scores set last_tap=now()-interval '2 seconds' where player=$1",[fresh]);
  await actor(fresh);
  assert.equal((await val('select public.game_city_super_exchange_v1(10,10,$1)',[nonce(900)])).super_spent,'100','Legacy receipt still works');
  await one("select * from public.city_record_confirmed_tap_v3('chain-town',$1)",[nonce(111)]);
  await one("select * from public.city_record_confirmed_tap_v3('chain-town',$1)",[nonce(111)]);
  assert.equal((await superStatus()).super_balance,'2');
  await exec('reset role');
  await db.query("update game_economy.server_super_coin_wallet_v1 set balance=$1 where player=$2",[initialSuper.rate*20,fresh]);
  await db.query("insert into tycoon.game_saves(player,payload,revision) values($1,'{\"super_coins\":18000,\"coins\":23,\"stage\":5}',1)",[fresh]);
  await db.query('insert into game_economy.legacy_super_coin_retirements_v1(player,prior_save,prior_revision) select player,payload,revision from tycoon.game_saves where player=$1',[fresh]);
  await db.query("update tycoon.game_saves set payload=jsonb_set(payload,'{super_coins}','60000') where player=$1",[fresh]);
  assert.deepEqual(await val('select payload from tycoon.game_saves where player=$1',[fresh]),{super_coins:0,coins:23,stage:5});
  assert.equal((await val('select prior_save from game_economy.legacy_super_coin_retirements_v1 where player=$1',[fresh])).super_coins,18000);
  await actor(fresh);
  const premiumResult = await superExchange(10,110);
  assert.deepEqual([premiumResult.super_spent,premiumResult.city_units,premiumResult.city_balance,premiumResult.city_fraction,premiumResult.credited_city_units,premiumResult.treasury_fee],[String(initialSuper.rate*10),10,'1009','0.50','9.50','0.50']);
  assert.equal((await superStatus()).remaining,990);
  assert.equal((await val('select public.private_build_view_v1()')).city_fraction,'0.50');
  assert.equal((await superExchange(20,110)).error,'request_conflict');
  await exec('reset role');
  assert.equal(await val("select balance::text from tycoon.private_build_treasuries where city_id='chain-town'"),'0.50');
  await db.query("update game_economy.city_super_exchange_hourly_rates_v1 set rate=$1 where starts_at=date_bin(interval '20 minutes',statement_timestamp(),'2000-01-01 00:00:00+00'::timestamptz)",[nextRate]);
  await actor(fresh);
  assert.equal((await superExchange(10,110)).replayed,true,'Retry at prior rate must not spend again');
  assert.equal((await superExchange(10,114)).error,'rate_changed');
  await exec('reset role');
  assert.equal(await val("select balance::text from tycoon.private_build_treasuries where city_id='chain-town'"),'0.50');
  await db.query("update game_economy.server_super_coin_wallet_v1 set balance=$1 where player=$2",[nextRate*10,fresh]);
  await db.query("insert into public.cities(id,display_name) values ('fee-town','Fee Town')");
  await db.query("update public.city_members set city='Fee Town' where user_id=$1",[fresh]);
  await actor(fresh);
  const secondPremium=await superExchange(10,114,nextRate);
  assert.deepEqual([secondPremium.city_balance,secondPremium.city_fraction,secondPremium.super_balance],['1019','0.00','0']);
  assert.equal((await superStatus()).remaining,980);
  await exec('reset role');
  await db.query("insert into game_economy.city_super_exchange_receipts_v1(player,request_id,utc_day,city_units,super_after,city_after,exchanged_at) values($1,$2,current_date-1,980,0,0,statement_timestamp()-interval '4 hours')",[fresh,nonce(115)]);
  await actor(fresh);
  assert.equal((await superStatus()).remaining,0,'The limit spans date boundaries');
  assert.equal((await superExchange(10,116,nextRate)).error,'daily_limit');
  await exec('reset role');
  await db.query("update game_economy.city_super_exchange_receipts_v1 set exchanged_at=statement_timestamp()-interval '5 hours 1 second' where request_id=$1",[nonce(115)]);
  await actor(fresh);
  assert.equal((await superStatus()).remaining,980,'Expired trades release allowance after five rolling hours');
  await exec('reset role');
  assert.deepEqual((await db.query("select balance::text from tycoon.private_build_treasuries order by city_id")).rows.map(x=>x.balance),['0.50','0.50']);
  await db.query("update public.city_members set city='Chain Town' where user_id=$1",[fresh]);
  await db.query("update game_economy.server_super_coin_wallet_v1 set balance=$1 where player=$2",[nextRate,fresh]);
  await actor(fresh);
  assert.equal((await superStatus()).lot,1);
  const single=await superExchange(1,117,nextRate);
  assert.deepEqual([single.city_balance,single.city_fraction,single.credited_city_units,single.treasury_fee,single.super_spent],['1019','0.95','0.95','0.05',String(nextRate)]);
  assert.equal((await superExchange(1,117,nextRate)).replayed,true);
  assert.equal((await val('select public.private_build_view_v1()')).city_fraction,'0.95');
  await exec('reset role');
  assert.equal(await val("select balance::text from tycoon.private_build_treasuries where city_id='chain-town'"),'0.55');
  console.log('PASS super coins: hourly range, stale quote, gross limit, fractional fee and wallet carry, current city treasury, old and new exact replay');

  // A chest uses the full next-rank threshold, not the current wallet gap.
  await exec('reset role');
  await db.query('delete from game_economy.personal_wallet_reward_rank where player=$1',[fresh]);
  await db.query('update game_economy.personal_wallet_bigint set balance=10000 where player=$1',[fresh]);
  await actor(fresh);
  const chest = async (id) => id
    ? val('select public.game_personal_tap_chest_v2($1)',[id])
    : val('select public.game_personal_tap_chest_v2()');
  let chestState = await chest();
  assert.equal(chestState.progress,0);
  assert.equal(chestState.next_rank_threshold,25000);
  assert.equal(chestState.next_reward,1250);
  assert.equal((await chest(nonce(241))).opened,false);
  const addChestTaps = async (count) => {
    await exec('reset role');
    await db.query('update tycoon.tap_scores set taps=taps+$1 where player=$2',[count,fresh]);
    await actor(fresh);
  };
  await addChestTaps(999);
  assert.equal((await chest()).progress,999);
  assert.equal((await chest(nonce(241))).opened,false);
  await addChestTaps(1);
  assert.equal((await chest()).progress,1000);
  await addChestTaps(1001);
  assert.equal((await chest()).progress,1000);
  chestState = await chest(nonce(241));
  assert.equal(chestState.reward_coins,1250);
  assert.equal(chestState.wallet_balance,11250);
  assert.equal(chestState.progress,0);
  assert.equal(chestState.used_taps,chestState.confirmed_taps);
  assert.equal((await chest(nonce(241))).wallet_balance,11250);
  assert.equal((await chest(nonce(242))).opened,false);
  assert.equal((await chest()).progress,0);
  await addChestTaps(1);
  assert.equal((await chest()).progress,1);
  await exec('reset role');
  await db.query("update public.game_player_chests set next_open_at=now()-interval '1 second' where player=$1",[fresh]);
  await actor(fresh);
  await assert.rejects(db.query('select public.game_personal_open_chest_v1($1)',[nonce(243)]),e=>e.code==='55000');
  await exec('reset role');
  await db.query('update game_economy.personal_wallet_bigint set balance=2000000 where player=$1',[fresh]);
  await actor(fresh);
  assert.equal((await chest()).next_reward,500000);
  await addChestTaps(999);
  assert.equal((await chest(nonce(244))).reward_coins,500000);
  for (const [rankBalance,percent,reward] of [
    [10000000,4,2000000], [50000000,3,3000000], [100000000,2,20000000], [1000000000,1,180000000]
  ]) {
    await exec('reset role');
    await db.query('update game_economy.personal_wallet_bigint set balance=$1 where player=$2',[rankBalance,fresh]);
    await actor(fresh);
    const prize = await chest();
    assert.equal(prize.reward_percent,percent);
    assert.equal(prize.next_reward,reward);
  }
  await addChestTaps(1000);
  assert.equal((await chest(nonce(246))).reward_coins,180000000);
  await actor(peer);
  assert.equal((await chest()).progress,0);
  await exec('reset role');
  await db.query('update game_economy.personal_wallet_bigint set balance=18000000000 where player=$1',[fresh]);
  await actor(fresh);
  assert.equal((await chest()).next_rank_threshold,null);
  assert.equal((await chest(nonce(245))).opened,false);
  await exec('reset role');

  // Fifty taps in a single server batch, with no second payout on replay.
  await exec('reset role');
  await db.query("update tycoon.tap_scores set last_tap=clock_timestamp()-interval '2 seconds' where player=$1",[fresh]);
  await db.query('update game_economy.personal_energy_state set energy=400,updated_at=clock_timestamp() where player=$1',[fresh]);
  await actor(fresh);
  const batch = Array.from({length:50},(_,i)=>nonce(1000+i));
  const batchTap = ids => val("select public.city_record_confirmed_taps_v4('chain-town',$1::uuid[])",[ids]);
  const rapid = await batchTap(batch);
  assert.equal(rapid.accepted,50);
  assert.equal(rapid.confirmed.length,50);
  assert.equal(rapid.energy,350);
  const same = await batchTap(batch);
  assert.equal(same.accepted,0);
  assert.equal(same.confirmed.length,50);
  assert.equal(same.wallet_balance,rapid.wallet_balance);
  await assert.rejects(batchTap([...batch,nonce(1050)]),e=>e.code==='22023');
  await exec('reset role');
  // Exhaust the daily allowance even though time and energy permit tapping.
  await db.query("update tycoon.tap_scores set day=(clock_timestamp() at time zone 'UTC')::date,day_taps=10000 where player=$1",[fresh]);
  await actor(fresh);
  const dailyBound = await batchTap([nonce(1051)]);
  assert.equal(dailyBound.accepted,0);
  assert.equal(dailyBound.reason,'daily_limit');
  await exec('reset role');

  // Power purchase is priced on the server and affects coins, not city score.
  await exec('reset role');
  await db.query("update tycoon.tap_scores set day_taps=0,last_tap=clock_timestamp()-interval '2 seconds' where player=$1",[fresh]);
  await db.query("update game_economy.personal_tap_boost_state set boost_until=now()-interval '1 second' where player=$1",[fresh]);
  await actor(fresh);
  const rankFactor = (await val('select public.game_personal_energy_upgrade_status_v1()')).price_multiplier;
  const power = await val("select public.game_purchase_personal_energy_upgrade_v2($1,'power',$2)",[nonce(1100),600*rankFactor]);
  assert.equal(power.level,2);
  assert.equal(power.price,600*rankFactor);
  const again = await val("select public.game_purchase_personal_energy_upgrade_v2($1,'power',$2)",[nonce(1100),600*rankFactor]);
  assert.equal(again.replayed,true);
  assert.equal(again.balance,power.balance);
  const powered = await batchTap([nonce(1101)]);
  assert.equal(powered.accepted,1);
  assert.equal(powered.credited,'21');
  assert.equal((await batchTap([nonce(1101)])).credited,'0');
  await exec('reset role');

  // Combo advances only on accepted new taps and expires on server time.
  await exec('reset role');
  await db.query("update tycoon.tap_scores set day_taps=0,last_tap=clock_timestamp()-interval '2 seconds' where player=$1",[fresh]);
  await actor(fresh);
  const five = Array.from({length:5},(_,i)=>nonce(1200+i));
  const nextFive = Array.from({length:5},(_,i)=>nonce(1210+i));
  const firstCombo = await batchTap(five);
  assert.equal(firstCombo.combo,5);
  assert.equal(firstCombo.credited,'106');
  const sameCombo = await batchTap(five);
  assert.equal(sameCombo.combo,5);
  assert.equal(sameCombo.credited,'0');
  await exec('reset role');
  await db.query("update tycoon.tap_scores set last_tap=clock_timestamp()-interval '1 second' where player=$1 returning last_tap",[fresh]);
  await db.query('update game_economy.personal_tap_batch_budget_v1 b set seen_tap=s.last_tap from tycoon.tap_scores s where s.player=$1 and s.player=b.player',[fresh]);
  await actor(fresh);
  const continuedCombo = await batchTap(nextFive);
  assert.equal(continuedCombo.combo,5);
  assert.equal(continuedCombo.credited,'106');
  assert.equal(continuedCombo.tap_rewards[nextFive[4]],22);
  assert.equal(continuedCombo.tap_combo[nextFive[4]],5);
  assert.deepEqual(sameCombo.tap_rewards,{});
  await exec('reset role');
  await db.query("update tycoon.tap_scores set day_taps=0,last_tap=clock_timestamp()-interval '2 seconds' where player=$1",[fresh]);
  await actor(fresh);
  const afterPause = await batchTap([nonce(1220)]);
  assert.equal(afterPause.combo,1);
  assert.equal(afterPause.credited,'21');
  await exec('reset role');

  // Backdate a full meter by one second, including the 150 ms grace.
  await db.query("update tycoon.tap_scores set last_tap=clock_timestamp()-interval '1 second' where player=$1",[fresh]);
  await db.query('update game_economy.personal_tap_batch_budget_v1 b set combo_count=50,seen_tap=s.last_tap from tycoon.tap_scores s where s.player=$1 and s.player=b.player',[fresh]);
  await actor(fresh);
  const decayed = await batchTap([nonce(1221)]);
  assert.equal(decayed.combo,40);
  assert.equal(decayed.credited,'29');
  assert.equal((await batchTap([nonce(1221)])).credited,'0');
  await exec('reset role');

  // Combo and Double Reward both add a bonus based on the unmodified tap amount.
  await db.query("insert into game_economy.personal_tap_boost_state(player,boost_until) values ($1,now()+interval '60 seconds') on conflict(player) do update set boost_until=excluded.boost_until",[fresh]);
  await db.query("update tycoon.tap_scores set last_tap=clock_timestamp()-interval '100 milliseconds' where player=$1",[fresh]);
  await db.query("update game_economy.personal_tap_batch_budget_v1 b set combo_count=50,tokens=50,seen_tap=s.last_tap from tycoon.tap_scores s where s.player=$1 and s.player=b.player",[fresh]);
  await actor(fresh);
  const addedBonuses = await batchTap([nonce(1222)]);
  assert.equal(addedBonuses.combo,50);
  assert.equal(addedBonuses.tap_rewards[nonce(1222)],52,'21 base + floor(10.5) combo + 21 boost');
  assert.equal(addedBonuses.credited,'52');
  assert.equal(BigInt(addedBonuses.wallet_balance)-BigInt(decayed.wallet_balance),52n);
  assert.equal((await batchTap([nonce(1222)])).credited,'0','retry must not credit either bonus twice');
  await exec('reset role');

  // Rank-scaled purchases: old prices cannot silently charge high-rank users.
  await exec('reset role');
  await db.query('update game_economy.personal_wallet_bigint set balance=20000000 where player=$1',[peer]);
  await db.query('insert into game_economy.personal_wallet_reward_rank(player,attained_rank_index) values ($1,7) on conflict(player) do update set attained_rank_index=excluded.attained_rank_index',[peer]);
  await actor(peer);
  const energyPurchase = (kind, id, quote) =>
    val('select public.game_purchase_personal_energy_upgrade_v2($1,$2,$3)',[nonce(id),kind,quote]);
  const incomeAction = (action, id, quote) =>
    val('select public.game_personal_income_upgrade_action_v2($1,$2,$3)',[action,nonce(id),quote]);
  assert.equal((await val('select public.game_personal_energy_upgrade_status_v1()')).price_multiplier,8);
  assert.equal((await val('select public.game_personal_income_upgrade_status_v1()')).price_multiplier,8);
  await assert.rejects(val("select public.game_purchase_personal_energy_upgrade_v1($1,'power')",[nonce(1300)]),e=>e.code==='22023');
  await assert.rejects(val("select public.game_personal_income_upgrade_action_v1('purchase',$1)",[nonce(1301)]),e=>e.code==='22023');
  await assert.rejects(energyPurchase('power',1302,600),e=>e.code==='22023');
  assert.equal((await val('select public.game_personal_energy_upgrade_status_v1()')).balance,20000000);
  for (const [kind,id,base] of [['energy',1303,1200],['regen',1304,900],['power',1305,600]]) {
    const receipt=await energyPurchase(kind,id,base*8);
    assert.equal(receipt.price,base*8);
    assert.equal(receipt.level,2);
    const replay=await energyPurchase(kind,id,base);
    assert.equal(replay.replayed,true);
    assert.equal(replay.balance,receipt.balance);
  }
  assert.equal((await incomeAction('purchase',1306,3600*8)).charged,3600*8);
  const catalog=await val('select public.game_personal_income_upgrade_status_v1()');
  const devAction='dev:0:0:'+peer;
  const oldQuote=catalog.development.prices[0]*8;
  await exec('reset role');
  await db.query('update game_economy.personal_wallet_reward_rank set attained_rank_index=8 where player=$1',[peer]);
  await actor(peer);
  await assert.rejects(incomeAction(devAction,1307,oldQuote),e=>e.code==='22023');
  const dev=await incomeAction(devAction,1307,catalog.development.prices[0]*9);
  assert.equal(dev.charged,catalog.development.prices[0]*9);
  assert.equal(dev.development.levels[0],1);
  assert.equal((await incomeAction(devAction,1307,oldQuote)).replayed,true);
  assert.equal((await val("select public.game_personal_income_upgrade_action_v1('settle',$1)",[nonce(1308)])).action,'settle');
  const before=await val('select public.game_personal_income_upgrade_status_v1()');
  await exec('reset role');
  await db.query('update game_economy.personal_wallet_bigint set balance=1 where player=$1',[peer]);
  await actor(peer);
  await assert.rejects(incomeAction('purchase',1309,before.next_price*9),e=>e.code==='23514');
  assert.equal((await val('select public.game_personal_income_upgrade_status_v1()')).balance,1);
  await exec('reset role');
  assert.equal(await val("select has_function_privilege('anon','public.game_personal_income_upgrade_action_v2(text,uuid,bigint)','execute')"),false);
  assert.equal(await val("select has_function_privilege('authenticated','game_economy.personal_upgrade_price_multiplier_v1(uuid)','execute')"),false);
  // Only successful outgoing receipts count across dates. Rewards are one-time and rank scaled.
  await actor(peer);
  const ownGiftProfile=await val('select public.game_super_gift_verify_v1($1)',['Peer']);
  assert.equal(ownGiftProfile.recipient.nickname,'Peer');
  assert.equal(ownGiftProfile.recipient.is_self,true);
  assert.equal(ownGiftProfile.ticket,null);
  assert.equal((await val('select public.game_super_gift_send_v1($1,100,$2)',[nonce(1500),nonce(1501)])).error,'verify_again');
  const giftClaim=()=>val("select public.game_personal_claim_periodic_tap_task_v1('gift_supercoins_1000')");
  const giftStatus=()=>val('select public.game_personal_periodic_tap_tasks_status_v1()');
  assert.equal((await giftStatus()).gift_supercoins_progress,0);
  assert.equal((await giftClaim()).error,'goal_not_reached');
  await exec('reset role');
  await db.query("insert into game_economy.super_gift_receipts_v1(sender,request_id,recipient,ticket,amount,utc_day) values ($1,$3,$2,$3,400,current_date-1),($2,$4,$1,$4,1000,current_date)",[peer,fresh,nonce(1502),nonce(1503)]);
  await actor(peer);
  assert.equal((await giftStatus()).gift_supercoins_progress,400,'incoming gifts do not count');
  assert.equal((await giftClaim()).error,'goal_not_reached');
  await exec('reset role');
  await db.query("insert into game_economy.super_gift_receipts_v1(sender,request_id,recipient,ticket,amount,utc_day) values ($1,$3,$2,$3,600,current_date)",[peer,fresh,nonce(1504)]);
  await actor(peer);
  const beforeGiftClaim=await giftStatus();
  assert.equal(beforeGiftClaim.gift_supercoins_progress,1000);
  assert.equal(beforeGiftClaim.gift_supercoins_reward,27000);
  const rewardGift=await giftClaim();
  assert.equal(rewardGift.reward_coins,27000);
  assert.equal(Number(rewardGift.balance),Number(beforeGiftClaim.balance)+27000);
  assert.equal((await giftClaim()).replayed,true);
  const afterGiftClaim=await giftStatus();
  assert.equal(afterGiftClaim.gift_supercoins_claimed,true);
  assert.equal(Number(afterGiftClaim.balance),Number(rewardGift.balance));
  await exec('reset role');
  assert.equal(await val("select count(*)::integer from game_economy.personal_wallet_bigint_operations where player=$1 and operation_key=game_economy.super_gift_task_key_v1($1)",[peer]),1);
  // Double reward always costs 100 supercoins, even after expiry or rank changes.
  await db.query("insert into game_economy.server_super_coin_wallet_v1(player,balance) values($1,99) on conflict(player) do update set balance=99",[peer]);
  await actor(peer);
  const boostStatus=()=>val('select public.game_personal_energy_status_v1()');
  const boostBuy=id=>val('select public.game_personal_tap_boost_v2($1)',[nonce(id)]);
  assert.equal((await boostStatus()).boost_super_cost,100);
  assert.equal((await boostBuy(1600)).boost_error,'insufficient_supercoins');
  assert.equal((await boostStatus()).balance,Number(rewardGift.balance));
  assert.equal((await val('select public.game_personal_tap_boost_v1($1)',[nonce(1601)])).enabled,false);
  await exec('reset role');
  await db.query('update game_economy.server_super_coin_wallet_v1 set balance=200 where player=$1',[peer]);
  await actor(peer);
  const boughtBoost=await boostBuy(1600);
  assert.equal(boughtBoost.price,100);
  assert.equal(boughtBoost.super_balance,100);
  assert.equal(boughtBoost.balance,Number(rewardGift.balance));
  assert.equal(boughtBoost.boost_active,true);
  assert.equal(boughtBoost.boost_duration_seconds,60);
  assert.equal((await boostBuy(1600)).replayed,true);
  assert.equal((await boostBuy(1602)).boost_error,'already_active');
  await exec('reset role');
  await db.query("update game_economy.personal_tap_boost_state set boost_until=now()-interval '1 second' where player=$1",[peer]);
  await db.query('update game_economy.personal_wallet_reward_rank set attained_rank_index=9 where player=$1',[peer]);
  await actor(peer);
  const boughtAgain=await boostBuy(1602);
  assert.equal(boughtAgain.price,100);
  assert.equal(boughtAgain.super_balance,0);
  assert.equal(boughtAgain.balance,Number(rewardGift.balance));
  await exec('reset role');
  assert.equal(await val("select count(*)::integer from game_economy.personal_tap_boost_requests where player=$1 and price=100 and currency='supercoins'",[peer]),2);
  assert.equal(await val("select has_function_privilege('anon','public.game_personal_tap_boost_v2(uuid)','execute')"),false);
  // Confirm the market retirement only disables its public entry points.
  const materialInventoryBefore = await val('select quantity from game_economy.personal_material_inventory_v1 where player=$1',[fresh]);
  const materialLedgerBefore = await val('select count(*)::int from game_economy.personal_material_requests_v1');
  await apply(lib,marketRetirement);
  await actor(fresh);
  await assert.rejects(val('select public.game_personal_material_market_status_v1()'),e=>e.code==='42501');
  await assert.rejects(val("select public.game_personal_material_market_action_v1('purchase',$1,null,1,null)",[nonce(1700)]),e=>e.code==='42501');
  assert.equal((await val('select public.game_city_super_exchange_status_v1()')).enabled,true);
  await exec('reset role');
  assert.equal(await val('select quantity from game_economy.personal_material_inventory_v1 where player=$1',[fresh]),materialInventoryBefore);
  assert.equal(await val('select count(*)::int from game_economy.personal_material_requests_v1'),materialLedgerBefore);
  // One old cycle, two workshops. The split preserves all seven payable coins and the fractional remainder.
  await db.query("insert into game_economy.personal_workshops_v1(player,levels,settled_at,collected_at,accrued,legacy_due) values($1,array[1,2]::smallint[],now()-interval '30 minutes',now()-interval '25 hours',36288000000123,0)",[peer]);
  await db.query('update game_economy.personal_wallet_bigint set balance=20000000 where player=$1',[peer]);
  await db.query('insert into tycoon.tap_scores(player,taps) values($1,2000) on conflict(player) do update set taps=2000',[peer]);
  await actor(peer);
  const oldWorkshop=()=>val('select public.game_personal_workshops_v1()');
  const workshops=(action='status',id=null,slot=0,expected=0,price=0)=>val('select public.game_personal_workshops_v2($1,$2,$3,$4,$5)',[action,id===null?null:nonce(id),slot,expected,price]);
  assert.equal((await oldWorkshop()).claimable,7);
  const split=await workshops();
  assert.deepEqual(split.cycles.map(c=>[c.slot,c.remaining_seconds,c.claimable]),[[1,0,2],[2,0,5]]);
  assert.equal(split.claimable,7);
  assert.deepEqual(split.daily_base_numerators.map(n=>n/60),[72,76,80,84,88,92,98,102,108,114,120,126]);
  assert.equal(split.daily_numerator/60,224);
  assert.deepEqual(split.cycles.map(c=>c.daily_numerator/60),[72,152]);
  assert.equal(split.daily_base_numerators.reduce((a,b)=>a+b,0)*5/60,5800);
  assert.equal((await oldWorkshop()).error,'workshops_client_update_required');
  await assert.rejects(val('select public.workshop_shared_cycle_v1()'),e=>e.code==='42501');
  await assert.rejects(workshops('collect',1800),e=>e.code==='22023');
  const oneCollected=await workshops('collect',1801,1);
  assert.equal(oneCollected.amount,2);
  assert.equal(Number(oneCollected.super_balance),Number(split.super_balance)+2);
  assert.ok(oneCollected.cycles[0].remaining_seconds>86395);
  assert.deepEqual(oneCollected.cycles[1],split.cycles[1]);
  assert.equal((await workshops('collect',1801,1)).replayed,true);
  await assert.rejects(workshops('collect',1801,2),e=>e.code==='22023');
  assert.equal((await workshops()).super_balance,oneCollected.super_balance);
  assert.equal(oneCollected.next_price,982800);
  assert.equal(oneCollected.upgrade_prices[1],255000);
  await assert.rejects(workshops('open',1810,0,2,900000),e=>e.code==='22023');
  await assert.rejects(workshops('upgrade',1811,2,2,200000),e=>e.code==='22023');
  const afterStaleWorkshopQuote=await workshops();
  assert.equal(afterStaleWorkshopQuote.balance,oneCollected.balance);
  assert.deepEqual(afterStaleWorkshopQuote.levels,oneCollected.levels);
  const upgraded=await workshops('upgrade',1802,2,2,Number(oneCollected.upgrade_prices[1]));
  assert.equal(Number(upgraded.balance),Number(oneCollected.balance)-255000);
  assert.equal((await workshops('upgrade',1802,2,2,255000)).replayed,true);
  assert.equal(upgraded.cycles[1].level,3);
  assert.equal(upgraded.cycles[1].remaining_seconds,0,'upgrading does not restart a stopped workshop');
  assert.equal(upgraded.cycles[1].claimable,5,'upgrading preserves earned coins and cannot backdate the new level');
  const second=await workshops('collect',1803,2);
  assert.equal(second.amount,5);
  assert.equal(Number(second.super_balance),Number(split.super_balance)+7);
  const opened=await workshops('open',1804,0,2,Number(second.next_price));
  assert.equal(opened.cycles.length,3);
  assert.equal(Number(opened.balance),Number(second.balance)-982800);
  assert.equal(opened.cycles[2].claimable,0);
  assert.ok(opened.cycles[2].remaining_seconds>86395);
  assert.equal((await workshops('open',1804,0,2,Number(second.next_price))).cycles.length,3);
  await exec('reset role');
  assert.equal(await val("select accrued::text from game_economy.personal_workshop_cycles_v2 where player=$1 and slot=2",[peer]),'123');
  assert.equal(await val("select has_function_privilege('anon','public.game_personal_workshops_v2(text,uuid,integer,integer,bigint)','execute')"),false);
  await actor(fresh);
  await actor(peer);
  const choose=(action='status',id=null,slot=0,expected=0,price=0)=>val('select public.game_personal_workshops_v3($1,$2,$3,$4,$5)',[action,id===null?null:nonce(id),slot,expected,price]);
  const choices=await choose();
  assert.deepEqual(choices.workshop_types,[1,2,3]);
  assert.deepEqual(choices.opening_offers.map(o=>o.type),[4,5,6,7,8,9,10,11,12]);
  const eighth=choices.opening_offers.find(o=>o.type===8);
  await assert.rejects(choose('open_choice',1820,8,3,eighth.price-1),e=>e.code==='22023');
  assert.equal((await choose()).balance,choices.balance);
  const chosen=await choose('open_choice',1821,8,3,eighth.price);
  assert.deepEqual(chosen.workshop_types,[1,2,3,8]);
  assert.equal(Number(chosen.balance),Number(choices.balance)-Number(eighth.price));
  assert.equal(chosen.cycles[3].daily_numerator/60,102);
  assert.equal(chosen.cycles[3].slot,4);
  assert.equal((await choose('open_choice',1821,8,3,eighth.price)).replayed,true);
  await assert.rejects(choose('open_choice',1822,8,4,eighth.price),e=>e.code==='22023');
  const promotedChoice=await choose('upgrade',1823,4,1,chosen.upgrade_prices[3]);
  assert.equal(promotedChoice.cycles[3].daily_numerator/60,204);
  assert.equal((await workshops()).error,'workshops_client_update_required');
  await exec('reset role');
  assert.equal(await val("select has_function_privilege('anon','public.game_personal_workshops_v3(text,uuid,integer,integer,bigint)','execute')"),false);
  await actor(fresh);
  assert.equal((await oldWorkshop()).enabled,true,'old client retains its old cycle before opting into v2');
  assert.ok((await workshops()).cycles.every(c=>c.claimable===0),'another player cannot see the previous player workshops');
  await exec('reset role');
  assert.equal(await val('select game_economy.workshop_open_base_price_v1(1)::int'),10000);
  assert.equal(await val('select game_economy.workshop_open_base_price_v1(12)::int'),3024000);
  assert.deepEqual(await val('select array_agg(game_economy.workshop_upgrade_base_price_v1(1,l)::int order by l) from generate_series(1,4) l'),[2500,5625,10000,17500]);
  assert.equal(await val("select has_function_privilege('authenticated','game_economy.workshop_upgrade_base_price_v1(integer,integer)','execute')"),false);
  const transition=await val("select game_economy.workshop_cycle_units_v3(t-interval '12 hours',t-interval '1 hour',t+interval '1 hour',1,1::smallint,123)::text from (select game_economy.workshop_rate_cutover_v1() t) x");
  assert.equal(transition,(3600000000n*(5800n+4320n)+123n).toString());
  const capped=await val("select game_economy.workshop_cycle_units_v3(t,t,t+interval '48 hours',12,5::smallint,0)/5184000000000 from (select game_economy.workshop_rate_cutover_v1() t) x");
  assert.equal(Number(capped),630);
  assert.equal(await val("select has_function_privilege('authenticated','game_economy.workshop_rate_cutover_v1()','execute')"),false);

  // Critical quote and wallet settlement: low levels unchanged, late levels use the attained rank.
  const checkWorkshopReceipt = (id) => val("select public.game_personal_workshop_receipt_status_v1($1)",[nonce(id)]);
  await actor(peer);
  assert.equal(await checkWorkshopReceipt(1821),true);
  assert.equal(await checkWorkshopReceipt(9999),false);
  await actor(fresh);
  assert.equal(await checkWorkshopReceipt(1821),false);
  await exec("reset role");
  assert.equal(await val("select has_function_privilege('anon','public.game_personal_workshop_receipt_status_v1(uuid)','execute')"),false);
  const resolveWorkshop = id => val("select public.game_personal_workshop_resolve_v1($1)",[nonce(id)]);
  await actor(peer);
  assert.equal(await resolveWorkshop(1821),"confirmed");
  const beforeCancelled = await choose();
  assert.equal(await resolveWorkshop(8950),"cancelled");
  assert.equal(await resolveWorkshop(8950),"cancelled");
  await assert.rejects(choose('upgrade',8950,4,2,beforeCancelled.upgrade_prices[3]),e=>e.code==='22023');
  await assert.rejects(choose('collect',8950,4,0,0),e=>e.code==='22023');
  const afterCancelled = await choose();
  assert.equal(afterCancelled.balance,beforeCancelled.balance);
  assert.equal(afterCancelled.super_balance,beforeCancelled.super_balance);
  assert.deepEqual(afterCancelled.levels,beforeCancelled.levels);
  await exec("reset role");
  assert.equal(await val("select has_function_privilege('anon','public.game_personal_workshop_resolve_v1(uuid)','execute')"),false);
  const critStatus = () => val('select public.game_personal_critical_v1()');
  const critBuy = (id,level,price) => val('select public.game_personal_critical_v1($1,$2,$3)',[nonce(id),level,price]);
  assert.equal(await val("select has_function_privilege('anon','public.game_personal_critical_v1(uuid,integer,bigint)','execute')"),false);
  assert.equal(await val("select has_table_privilege('authenticated','game_economy.personal_critical_purchases_v1','insert')"),false);
  const curves = await val('select jsonb_agg(prices order by rank) from (select rank,array_agg(game_economy.personal_critical_price_v1(n,rank)::int order by n) prices from generate_series(0,10) rank cross join generate_series(0,14) n group by rank) q');
  const rankBenchmarks = [600,1200,2400,4800,9600,16000,28000,39600,160000,1000000,4000000];
  for(const [rank,prices] of curves.entries()){
    assert.deepEqual(prices.slice(0,3),[2000,2240,2512]);
    assert.equal(prices[14],rankBenchmarks[rank]*72);
    if(rank>0) assert.ok(prices.every((price,level)=>price>=curves[rank-1][level]));
    const growth = (prices[14]/prices[2])**(1/12);
    for(let i=3;i<15;i++){
      assert.ok(prices[i]>prices[i-1],'every upgrade costs more than the previous one');
      assert.ok(Math.abs(prices[i]/prices[i-1]-growth)<0.05,'no extra jump between two levels, including 7→8');
    }
  }
  assert.deepEqual(curves[7].slice(6,9),[26200,47100,84600]);
  assert.equal(await val('select game_economy.personal_critical_price_v1(14,9)::int'),72000000);
  await db.query('update game_economy.personal_wallet_bigint set balance=0 where player=$1',[fresh]);
  await actor(fresh);
  assert.equal((await critStatus()).next_price,'2000');
  assert.equal((await critBuy(8200,0,2000)).error,'insufficient_balance');
  assert.equal((await critBuy(8201,0,1)).error,'stale_quote');
  await exec('reset role');
  await db.query('update game_economy.personal_wallet_bigint set balance=1000000000 where player=$1',[fresh]);
  await actor(fresh);
  const boughtCrit = await critBuy(8200,0,2000);
  assert.equal(boughtCrit.balance,'999998000');
  assert.equal(boughtCrit.level,1);
  assert.equal((await critBuy(8200,0,2000)).replayed,true);
  assert.equal((await critBuy(8202,0,2000)).error,'stale_quote');
  assert.equal((await critStatus()).balance,boughtCrit.balance);
  for(let level=1;level<15;level++){
    const quote = await critStatus();
    assert.equal((await critBuy(8210+level,level,quote.next_price)).level,level+1);
  }
  assert.equal((await critStatus()).next_price,'0');
  assert.equal((await critBuy(8230,14,1000)).error,'max_level');
  await exec('reset role');
  await db.query("update tycoon.tap_scores set day_taps=0,last_tap=clock_timestamp()-interval '5 seconds' where player=$1",[fresh]);
  await db.query("update game_economy.personal_energy_state set energy=400,updated_at=clock_timestamp() where player=$1",[fresh]);
  await db.query("insert into game_economy.personal_tap_boost_state(player,boost_until) values($1,clock_timestamp()+interval '60 seconds') on conflict(player) do update set boost_until=excluded.boost_until",[fresh]);
  const critBase = Number(await val('select game_economy.personal_tap_power_reward_v1($1)',[fresh]));
  await actor(fresh);
  await exec('select setseed(0.42)');
  const critIDs=Array.from({length:50},(_,i)=>nonce(8300+i));
  const critBatch=await batchTap(critIDs);
  assert.equal(critBatch.accepted,50);
  assert.ok(critBatch.tap_critical.length>0 && critBatch.tap_critical.length<50);
  for(const id of critIDs){
    assert.equal(critBatch.tap_rewards[id],critBase*2 + Math.floor(critBase*critBatch.tap_combo[id]/100)+(critBatch.tap_critical.includes(id)?critBase:0));
  }
  assert.equal(Number(critBatch.credited),Object.values(critBatch.tap_rewards).reduce((a,b)=>a+b,0));
  const retryCrit=await batchTap(critIDs);
  assert.equal(retryCrit.credited,'0');
  assert.deepEqual(retryCrit.tap_critical,[]);
  await actor(peer);
  assert.equal((await critStatus()).level,0);
  await exec('reset role');
  console.log('PASS critical: stale and insufficient quotes, one debit, capped levels, rank benchmarks, additive crits, replay, and isolation');
  console.log('PASS individual workshop accrual, independent collection, stopped upgrade, replay, account fence and preserved carry');
  console.log('PASS retired personal materials RPCs, preserved inventory and receipts, and city exchange remains available');
  console.log('PASS ranked prices, stale quote, rank change, five directions, replay, balance, legacy settlement, grants');
  console.log('PASS all ' + names.length + ' migrations: default off, legacy tap, fresh zero snapshot, nonce, rank reward, market, atomic city exchange, and old-write fence after disabling rollout');
}
async function main() {
  const db = new PGlite();
  try { await run(db); } finally { await db.close(); }
}
module.exports = {run, fresh};
if (require.main === module) main().catch(e=>{ console.error(e.message); if(e.cause) console.error({code:e.cause.code, detail:e.cause.detail, where:e.cause.where}); process.exitCode=1; });
