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

  const names = fs.readdirSync(lib).filter(s => /^\d{14}_.+\.sql$/.test(s) && s.slice(0,14) >= '20261214000000').sort();
  assert.ok(names.includes('20270104000000_personal_material_market.sql'));
  await apply(lib,'20261206005731_google_account_game_save_sync.sql');
  await apply(lib,'20261213235900_legacy_wallet_status_bridge.sql');
  await actor(legacy);
  assert.deepEqual(await val('select public.game_personal_manager_income_status_v1()'),{enabled:false,source:'legacy_save'});
  await exec('reset role; set role anon');
  await assert.rejects(db.query('select public.game_personal_manager_income_status_v1()'), e=>e.code==='42501');
  await exec('reset role');
  for (const name of names) {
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
  const superExchange = (units,key) =>
    val('select public.game_city_super_exchange_v1($1,10,$2)',[units,nonce(key)]);
  assert.equal((await superExchange(1,110)).error,'invalid_amount');
  assert.equal((await superExchange(10,110)).error,'insufficient_super_balance');
  await exec("reset role; update tycoon.tap_scores set last_tap=now()-interval '2 seconds' where player='"+fresh+"'");
  await actor(fresh);
  await one("select * from public.city_record_confirmed_tap_v3('chain-town',$1)",[nonce(111)]);
  await one("select * from public.city_record_confirmed_tap_v3('chain-town',$1)",[nonce(111)]);
  assert.equal((await val('select public.game_city_super_exchange_status_v1()')).super_balance,'2');
  await exec('reset role');
  await db.query("update game_economy.server_super_coin_wallet_v1 set balance=100 where player=$1",[fresh]);
  await db.query("insert into tycoon.game_saves(player,payload,revision) values($1,'{\"super_coins\":18000,\"coins\":23,\"stage\":5}',1)",[fresh]);
  await db.query('insert into game_economy.legacy_super_coin_retirements_v1(player,prior_save,prior_revision) select player,payload,revision from tycoon.game_saves where player=$1',[fresh]);
  await db.query("update tycoon.game_saves set payload=jsonb_set(payload,'{super_coins}','60000') where player=$1",[fresh]);
  assert.deepEqual(await val('select payload from tycoon.game_saves where player=$1',[fresh]),{super_coins:0,coins:23,stage:5});
  assert.equal((await val('select prior_save from game_economy.legacy_super_coin_retirements_v1 where player=$1',[fresh])).super_coins,18000);
  await actor(fresh);
  const premiumResult = await superExchange(10,110);
  assert.deepEqual([premiumResult.super_spent,premiumResult.city_units,premiumResult.city_balance],['100',10,'1010']);
  assert.equal((await superExchange(10,110)).replayed,true);
  assert.equal((await superExchange(20,110)).error,'request_conflict');
  assert.equal((await val('select public.game_city_super_exchange_status_v1()')).super_balance,'0');
  await exec('reset role');
  console.log('PASS super coins: confirmed tap once, atomic 100 to 10, reset only legacy premium field');

  console.log('PASS all ' + names.length + ' migrations: default off, legacy tap, fresh zero snapshot, nonce, rank reward, market, atomic city exchange, and old-write fence after disabling rollout');
}
async function main() {
  const db = new PGlite();
  try { await run(db); } finally { await db.close(); }
}
module.exports = {run, fresh};
if (require.main === module) main().catch(e=>{ console.error(e.message); if(e.cause) console.error({code:e.cause.code, detail:e.cause.detail, where:e.cause.where}); process.exitCode=1; });
