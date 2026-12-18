const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { PGlite } = require('@electric-sql/pglite');
const { prepare, player } = require('./personal_manager_income.cjs');

async function main() {
  const db = new PGlite();
  try {
    const { exec, query } = await prepare(db);
    const migration = fs.readFileSync(path.join(__dirname, '../migrations/20261220000000_personal_energy_upgrades.sql'), 'utf8');
    await exec(migration);
    await exec('create table game_economy.personal_tap_request_receipts(player uuid,request_id uuid,taps bigint,earned bigint,wallet_path text,wallet_balance bigint)');
    const energyStateMigration = fs.readFileSync(path.join(__dirname, '../migrations/20261221000000_personal_energy_state.sql'), 'utf8');
    await exec(energyStateMigration);
    await exec(`reset role; update tycoon.wallets set coins=4000 where player='${player}';
      insert into game_economy.personal_wallet_bigint_ready_players(player) values('${player}'); set role service_role`);
    await query(`select game_economy.migrate_personal_wallet_bigint_v1('${player}')`);
    await exec('reset role');

    const actor = id => exec(`set test.actor='${id}'; set role authenticated`);
    const purchase = (request, kind) => query(`select public.game_purchase_personal_energy_upgrade_v1('${request}','${kind}') as result`);
    await actor(player);
    const initial = (await query('select public.game_personal_energy_upgrade_status_v1() as result')).rows[0].result;
    assert.deepEqual(initial.levels, { energy: 1, regen: 1 });
    assert.equal(initial.balance, 4000);

    const first = (await purchase('10000000-0000-4000-8000-000000000001', 'energy')).rows[0].result;
    assert.equal(first.price, 1200, 'energy price must match Economy.BASE_PRICES and first step');
    assert.equal(first.level, 2);
    assert.equal(first.balance, 2800);
    const second = (await purchase('10000000-0000-4000-8000-000000000002', 'energy')).rows[0].result;
    assert.equal(second.price, 1344, 'next step must use Economy.price without client price input');
    assert.equal(second.level, 3);
    assert.equal(second.balance, 1456);
    const regen = (await purchase('10000000-0000-4000-8000-000000000003', 'regen')).rows[0].result;
    assert.equal(regen.price, 900);
    assert.equal(regen.level, 2);
    assert.equal(regen.balance, 556);

    const replay = (await purchase('10000000-0000-4000-8000-000000000001', 'energy')).rows[0].result;
    assert.equal(replay.replayed, true);
    assert.equal(replay.balance, 556, 'replay must return the current server balance');
    assert.deepEqual(replay.levels, { energy: 3, regen: 2 });
    await assert.rejects(purchase('10000000-0000-4000-8000-000000000001', 'regen'), /another action/);
    await assert.rejects(purchase('10000000-0000-4000-8000-000000000004', 'energy'), /Insufficient server wallet balance/);
    await assert.rejects(query(`update game_economy.personal_energy_upgrades set level=30 where player='${player}'`), /permission denied/);
    await assert.rejects(query(`insert into game_economy.personal_wallet_bigint_operations(player,operation_key,operation_kind,amount,balance_after,source)
      values('${player}','10000000-0000-4000-8000-000000000005','credit',1,557,'gameplay')`), /permission denied/);
    await exec('reset role');
    const balance = (await query(`select balance from game_economy.personal_wallet_bigint where player='${player}'`)).rows[0].balance;
    assert.equal(balance, 556);
    assert.equal((await query(`select count(*)::int as n from game_economy.personal_wallet_bigint_operations where player='${player}' and source='gameplay'`)).rows[0].n, 3);

    await actor('00000000-0000-4000-8000-000000000099');
    const other = (await query('select public.game_personal_energy_upgrade_status_v1() as result')).rows[0].result;
    assert.equal(other.enabled, false, 'account without trusted bigint wallet must not see another player data');
    assert.equal(other.error, 'bigint_wallet_not_migrated');
    console.log('PASS personal energy upgrades: server formula, ownership, balance isolation, replay, nonce conflict, insufficient funds, and no client writes');
  } finally {
    await db.close();
  }
}

main().catch(error => { console.error(error); process.exitCode = 1; });
