const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { PGlite } = require('@electric-sql/pglite');

async function main() {
  const db = new PGlite();
  const player = '00000000-0000-4000-8000-000000000001';
  const other = '00000000-0000-4000-8000-000000000002';
  const recipient = '00000000-0000-4000-8000-000000000003';
  try {
    await db.exec(`create role anon; create role authenticated; create role service_role;
      create schema auth; create schema tycoon;
      create table auth.users(id uuid primary key);
      create function auth.uid() returns uuid language sql stable as $$ select current_setting('test.actor')::uuid $$;
      create function auth.jwt() returns jsonb language sql stable as $$ select '{"app_metadata":{"provider":"google"}}'::jsonb $$;
      create function public.game_assert_gameplay_allowed() returns void language sql as $$ select $$;
      create table tycoon.wallets(player uuid primary key references auth.users(id), coins integer not null default 0 check(coins>=0), materials integer not null default 0);
      create table tycoon.private_build_specialists(player uuid not null, specialist smallint not null, level smallint not null, primary key(player,specialist));
      create table tycoon.private_build_orders(worker uuid, specialist smallint, status text);
      insert into auth.users values ('${player}'),('${other}'),('${recipient}');
      insert into tycoon.wallets(player,coins) values ('${player}',2147483647),('${other}',5000),('${recipient}',1000);`);
    const readMigration = fs.readFileSync(path.join(__dirname, '../migrations/20261215000000_personal_wallet_read.sql'), 'utf8');
    const bigintMigration = fs.readFileSync(path.join(__dirname, '../migrations/20261216000000_personal_wallet_bigint.sql'), 'utf8');
    await db.exec(readMigration);
    await db.exec(bigintMigration);

    assert.equal((await db.query('select count(*)::integer as count from game_economy.personal_wallet_bigint')).rows[0].count, 0,
      'migration must not switch every real account automatically');
    await db.exec('set role service_role');
    await assert.rejects(db.query(`select game_economy.migrate_personal_wallet_bigint_v1('${player}')`), e => e.code === '55000');
    await assert.rejects(db.query(`insert into game_economy.personal_wallet_bigint_ready_players(player) values('${player}')`), e => e.code === '42501');
    await db.exec(`reset role; insert into game_economy.personal_wallet_bigint_ready_players(player) values('${player}'),('${recipient}'); set role service_role`);
    const migrated = (await db.query(`select game_economy.migrate_personal_wallet_bigint_v1('${player}') as result`)).rows[0].result;
    assert.equal(migrated.migrated, true);
    assert.equal(String(migrated.balance), '2147483647');
    const replayMigration = (await db.query(`select game_economy.migrate_personal_wallet_bigint_v1('${player}') as result`)).rows[0].result;
    assert.equal(replayMigration.already_migrated, true);
    const importedLow = (await db.query(`select game_economy.migrate_personal_wallet_bigint_v1('${recipient}') as result`)).rows[0].result;
    assert.equal(String(importedLow.balance), '1000');
    await db.exec('reset role');

    const imported = await db.query(`select player, balance, imported_legacy_coins from game_economy.personal_wallet_bigint order by player`);
    assert.equal(imported.rows.length, 2);
    assert.equal(String(imported.rows[0].balance), '2147483647');
    assert.equal(imported.rows[0].imported_legacy_coins, 2147483647);
    assert.equal(imported.rows[0].player, player);
    const snapshots = await db.query(`select amount,balance_after,source from game_economy.personal_wallet_bigint_operations where player='${player}'`);
    assert.deepEqual(snapshots.rows.map(row => [String(row.amount), String(row.balance_after), row.source]), [['2147483647', '2147483647', 'legacy_server_wallet']]);
    assert.equal((await db.query(`select count(*)::integer as count from game_economy.personal_wallet_bigint_operations where player='${player}'`)).rows[0].count, 1);
    assert.equal((await db.query(`select count(*)::integer as count from game_economy.personal_wallet_bigint where player='${other}'`)).rows[0].count, 0);

    await db.exec(`create function public.legacy_wallet_credit(p_player uuid,p_amount integer) returns void
      language plpgsql security definer set search_path='' as $$
      begin update tycoon.wallets set coins=coins+p_amount where player=p_player; end $$;
      create function public.legacy_wallet_transfer(p_sender uuid,p_recipient uuid,p_amount integer) returns void
      language plpgsql security definer set search_path='' as $$
      begin
        update tycoon.wallets set coins=coins-p_amount where player=p_sender and coins>=p_amount;
        update tycoon.wallets set coins=coins+p_amount where player=p_recipient;
      end $$;
      grant execute on function public.legacy_wallet_credit(uuid,integer),public.legacy_wallet_transfer(uuid,uuid,integer) to authenticated;`);

    await db.exec(`set test.actor='${player}'; set role authenticated`);
    let response = (await db.query('select public.game_personal_wallet_bigint_v1() as wallet')).rows[0].wallet;
    assert.equal(response.enabled, false);
    assert.equal(response.error, 'bigint_wallet_not_enabled');
    await db.exec('reset role');
    await assert.rejects(db.exec('update game_economy.personal_wallet_bigint_rollout set enabled=true'), /check constraint/i);

    // The untouched legacy cohort keeps using the integer RPC path.
    await db.exec(`set role authenticated; select public.legacy_wallet_credit('${other}',17); reset role`);
    assert.equal((await db.query(`select coins from tycoon.wallets where player='${other}'`)).rows[0].coins, 5017);

    // A migrated account is fenced at the table boundary, including old RPCs.
    await assert.rejects(db.query(`update tycoon.wallets set coins=coins-1 where player='${player}'`), e => e.code === '55000');
    await assert.rejects(db.query(`delete from tycoon.wallets where player='${player}'`), e => e.code === '55000');
    await assert.rejects(db.query(`insert into tycoon.wallets(player,coins) values('${player}',1)`), e => e.code === '55000');
    await db.exec("set role authenticated");
    await assert.rejects(db.query(`select public.legacy_wallet_credit('${player}',-1)`), e => e.code === '55000');
    await assert.rejects(db.query(`select public.legacy_wallet_transfer('${other}','${recipient}',25)`), e => e.code === '55000');
    await db.exec('reset role');
    assert.equal((await db.query(`select coins from tycoon.wallets where player='${other}'`)).rows[0].coins, 5017,
      'a failed transfer to a migrated account must roll back the sender debit');
    assert.equal(String((await db.query(`select balance from game_economy.personal_wallet_bigint where player='${recipient}'`)).rows[0].balance), '1000');

    // Bigint balance changes are atomic with their journal and request replay.
    const request = '10000000-0000-4000-8000-000000000001';
    await db.exec('set role service_role');
    const credit = (await db.query(`select game_economy.apply_personal_wallet_bigint_v1('${player}','${request}','credit',15852516353,'gameplay') as result`)).rows[0].result;
    assert.equal(String(credit.balance), '18000000000');
    const replay = (await db.query(`select game_economy.apply_personal_wallet_bigint_v1('${player}','${request}','credit',15852516353,'gameplay') as result`)).rows[0].result;
    assert.equal(replay.replayed, true);
    await assert.rejects(db.query(`select game_economy.apply_personal_wallet_bigint_v1('${player}','${request}','credit',1,'gameplay')`));
    await assert.rejects(db.query(`update game_economy.personal_wallet_bigint set balance=1 where player='${player}'`), e => e.code === '42501');
    await assert.rejects(db.query(`insert into game_economy.personal_wallet_bigint_operations(player,operation_key,operation_kind,amount,balance_after,source) values('${player}',gen_random_uuid(),'credit',1,1,'gameplay')`), e => e.code === '42501');
    await db.exec('reset role; update game_economy.personal_wallet_bigint_rollout set legacy_writers_fenced=true,enabled=true; set test.actor=\'' + player + '\'; set role authenticated');
    response = (await db.query('select public.game_personal_wallet_bigint_v1() as wallet')).rows[0].wallet;
    assert.equal(response.enabled, true);
    assert.equal(response.balance, 18000000000);
    assert.equal(response.rank_index, 10);
    assert.equal(response.rank_cap, 11);
    await db.exec('reset role');
    const isolated = await db.query(`select balance from game_economy.personal_wallet_bigint where player='${other}'`);
    assert.equal(isolated.rows.length, 0);
    const legacy = await db.query(`select coins from tycoon.wallets where player='${player}'`);
    assert.equal(legacy.rows[0].coins, 2147483647);
    await db.exec('reset role; update game_economy.personal_wallet_bigint_rollout set enabled=false,legacy_writers_fenced=false');
    const flag = await db.query('select enabled,legacy_writers_fenced from game_economy.personal_wallet_bigint_rollout where singleton');
    assert.deepEqual(flag.rows[0], { enabled: false, legacy_writers_fenced: false });
    console.log('PASS explicit per-account cutover, write fencing, atomic legacy transfer rollback, idempotent bigint journal, 18B rank');
  } finally {
    await db.close();
  }
}

main().catch(error => { console.error(error); process.exitCode = 1; });
