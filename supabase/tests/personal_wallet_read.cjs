const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { PGlite } = require('@electric-sql/pglite');

async function main() {
  const db = new PGlite();
  const first = '00000000-0000-4000-8000-000000000001';
  const second = '00000000-0000-4000-8000-000000000002';
  try {
    await db.exec(`create role anon; create role authenticated;
      create schema auth; create schema tycoon;
      create table auth.users(id uuid primary key);
      create function auth.uid() returns uuid language sql stable as $$ select current_setting('test.actor')::uuid $$;
      create function auth.jwt() returns jsonb language sql stable as $$ select '{"app_metadata":{"provider":"google"}}'::jsonb $$;
      create function public.game_assert_gameplay_allowed() returns void language sql as $$ select $$;
      create table public.cities(id text primary key, display_name text);
      create table public.city_members(user_id uuid, city text);
      insert into public.cities values('city','City');
      insert into public.city_members values('${first}','City'),('${second}','City');
      create table tycoon.wallets(player uuid primary key references auth.users(id), coins integer not null default 0 check(coins>=0), materials integer not null default 0);
      create table tycoon.private_build_specialists(player uuid not null, specialist smallint not null, level smallint not null, primary key(player,specialist));
      create table tycoon.private_build_orders(worker uuid, specialist smallint, status text);
      insert into auth.users values ('${first}'),('${second}');
      insert into tycoon.wallets(player,coins) values ('${first}',5000),('${second}',2147483647);`);
    await db.exec(fs.readFileSync(path.join(__dirname, '../migrations/20261215000000_personal_wallet_read.sql'), 'utf8'));

    const read = async id => {
      await db.exec(`set test.actor='${id}'; set role authenticated`);
      return (await db.query('select public.game_personal_wallet_v1() as wallet')).rows[0].wallet;
    };
    const optedOut = await read(first);
    assert.equal(optedOut.enabled, false);
    assert.equal(optedOut.error, 'server_wallet_not_enabled');

    const disabledPurchase = (await db.query("select public.game_purchase_specialist_v1(gen_random_uuid(),0,false) as result")).rows[0].result;
    assert.equal(disabledPurchase.enabled, false);
    assert.equal(disabledPurchase.error, 'server_wallet_not_enabled');

    await db.exec('reset role; update game_economy.personal_wallet_rollout set enabled=true; update tycoon.wallets set coins=100000 where player=\'' + first + '\'; set role authenticated');
    const nonce = '10000000-0000-4000-8000-000000000001';
    const hired = (await db.query("select public.game_purchase_specialist_v1('" + nonce + "',0,false) as result")).rows[0].result;
    assert.equal(hired.price, 0);
    const replay = (await db.query("select public.game_purchase_specialist_v1('" + nonce + "',0,false) as result")).rows[0].result;
    assert.equal(replay.replayed, true);
    await db.exec('reset role');
    assert.equal((await db.query("select coins from tycoon.wallets where player='" + first + "'")).rows[0].coins, 100000);
    await db.exec("set test.actor='" + first + "'; set role authenticated");
    await assert.rejects(db.query("select public.game_purchase_specialist_v1('" + nonce + "',1,false)"));
    await assert.rejects(db.query("select public.game_purchase_specialist_v1('" + nonce + "',0,true)"));
    const upgradeNonce = '10000000-0000-4000-8000-000000000002';
    const upgraded = (await db.query("select public.game_purchase_specialist_v1('" + upgradeNonce + "',0,true) as result")).rows[0].result;
    assert.equal(upgraded.level, 2);
    await db.exec("reset role; update tycoon.wallets set coins=1 where player='" + first + "'; set role authenticated");
    await assert.rejects(db.query("select public.game_purchase_specialist_v1(gen_random_uuid(),0,true)"));
    await db.exec("reset role; update tycoon.wallets set coins=100000 where player='" + first + "'; set role authenticated");
    const firstWallet = await read(first);
    assert.equal(firstWallet.balance, 100000);
    assert.equal(firstWallet.rank_index, 3);
    assert.equal(firstWallet.rank_cap, 4);
    const secondWallet = await read(second);
    assert.equal(secondWallet.balance, 2147483647);
    assert.equal(secondWallet.rank_index, 9);
    assert.equal(secondWallet.rank_cap, 10);

    await assert.rejects(db.query("insert into tycoon.wallets(player,coins) values ('${first}',999999) on conflict(player) do update set coins=excluded.coins"));
    await assert.rejects(db.query("insert into game_economy.personal_wallet_operations(player,operation_key,operation_kind,amount,balance_after,source) values ('${first}',gen_random_uuid(),'credit',1,5001,'gameplay')"));
    const unchanged = await read(first);
    assert.equal(unchanged.balance, 100000);
    console.log('PASS opt-in, server balance and rank, account isolation, no client mint access');
  } finally {
    await db.close();
  }
}

main().catch(error => { console.error(error); process.exitCode = 1; });
