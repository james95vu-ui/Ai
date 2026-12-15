const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { randomBytes, randomInt } = require('node:crypto');
const { pathToFileURL } = require('node:url');
const { prepare, player } = require('./personal_manager_income.cjs');
const { Client } = require('node:module').createRequire(require.resolve('embedded-postgres'))('pg');
const wait = ms => new Promise(resolve => setTimeout(resolve, ms));

async function waitForBlock(observer, waitingPid, blockerPid) {
  const until = Date.now() + 6000;
  while (Date.now() < until) {
    const row = (await observer.query('select $1=any(pg_blocking_pids($2::integer)) as blocked', [blockerPid, waitingPid])).rows[0];
    if (row.blocked) return;
    await wait(40);
  }
  throw new Error(`Backend ${waitingPid} did not block behind ${blockerPid}`);
}

async function main() {
  const { default: Postgres } = await import(pathToFileURL(require.resolve('embedded-postgres')).href);
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'personal-energy-upgrades-'));
  const port = randomInt(30000, 55000);
  const cluster = new Postgres({ databaseDir: directory, port, password: randomBytes(32).toString('hex'),
    persistent: false, postgresFlags: ['-h', '127.0.0.1'], initdbFlags: ['--locale=C', '--encoding=UTF8'] });
  const ctl = process.platform === 'win32' ? path.join(path.dirname(require.resolve('@embedded-postgres/windows-x64')), '..', 'native', 'bin', 'pg_ctl.exe') : null;
  const client = () => new Client({ host: '127.0.0.1', port, user: 'postgres', password: cluster.options.password,
    database: 'postgres', connectionTimeoutMillis: 2500, query_timeout: 15000 });
  let a, b, started = false;
  try {
    console.log('Initializing isolated PostgreSQL');
    await cluster.initialise();
    console.log('Starting temporary cluster on loopback');
    if (ctl) execFileSync(ctl, ['-D', directory, '-W', '-l', path.join(directory, 'server.log'), '-o', `-h 127.0.0.1 -p ${port}`, 'start'], { windowsHide: true, timeout: 8000, stdio: 'ignore' });
    else await cluster.start();
    started = true;
    for (let attempt = 0; attempt < 24; attempt++) {
      a = client();
      try { await a.connect(); break; }
      catch (error) { await a.end().catch(() => {}); a = null; if (attempt === 23) throw error; await wait(125); }
    }
    b = client();
    await b.connect();
    for (const c of [a, b]) await c.query("set lock_timeout='6s'; set statement_timeout='8s'");
    console.log('Two independent PostgreSQL connections ready');

    const { exec } = await prepare(a);
    const migration = fs.readFileSync(path.join(__dirname, '../migrations/20261220000000_personal_energy_upgrades.sql'), 'utf8');
    await exec(migration);
    await exec('create table game_economy.personal_tap_request_receipts(player uuid,request_id uuid,taps bigint,earned bigint,wallet_path text,wallet_balance bigint)');
    const energyStateMigration = fs.readFileSync(path.join(__dirname, '../migrations/20261221000000_personal_energy_state.sql'), 'utf8');
    await exec(energyStateMigration);
    const boostMigration = fs.readFileSync(path.join(__dirname, '../migrations/20261222000000_personal_tap_boost.sql'), 'utf8');
    await exec(boostMigration);
    await exec(`reset role; update tycoon.wallets set coins=1200 where player='${player}';
      insert into game_economy.personal_wallet_bigint_ready_players(player) values('${player}'); set role service_role`);
    await a.query(`select game_economy.migrate_personal_wallet_bigint_v1('${player}')`);
    await a.query('reset role');
    await a.query(`set test.actor='${player}'; set role authenticated`);
    await b.query(`set test.actor='${player}'; set role authenticated`);

    const request = '10000000-0000-4000-8000-000000000011';
    const pidB = (await b.query('select pg_backend_pid() as pid')).rows[0].pid;
    await a.query('begin');
    const accepted = (await a.query(`select public.game_purchase_personal_energy_upgrade_v1('${request}','energy') as result`)).rows[0].result;
    assert.equal(accepted.level, 2);
    const pidA = (await a.query('select pg_backend_pid() as pid')).rows[0].pid;
    console.log('First purchase holds the account locks');
    const pendingReplay = b.query(`select public.game_purchase_personal_energy_upgrade_v1('${request}','energy') as result`)
      .then(result => ({ result }), error => ({ error }));
    await waitForBlock(a, pidB, pidA);
    console.log('Second connection observed blocked behind first');
    await a.query('commit');
    const replay = await pendingReplay;
    if (replay.error) throw replay.error;
    assert.equal(replay.result.rows[0].result.replayed, true);
    assert.equal(replay.result.rows[0].result.balance, 0);

    await a.query('reset role');
    await a.query('update game_economy.personal_wallet_bigint set balance=1200 where player=$1', [player]);
    await a.query(`set test.actor='${player}'; set role authenticated`);
    await b.query(`set test.actor='${player}'; set role authenticated`);
    const secondNonce = '10000000-0000-4000-8000-000000000012';
    const concurrent = await Promise.allSettled([
      a.query(`select public.game_purchase_personal_energy_upgrade_v1('10000000-0000-4000-8000-000000000013','energy') as result`),
      b.query(`select public.game_purchase_personal_energy_upgrade_v1('${secondNonce}','regen') as result`)
    ]);
    assert.equal(concurrent.filter(item => item.status === 'fulfilled').length, 1, 'only one request may spend the exactly sufficient balance');
    assert.equal(concurrent.filter(item => item.status === 'rejected').length, 1);
    await a.query('reset role'); await b.query('reset role');
    const summary = (await a.query(`select w.balance,
      (select count(*)::integer from game_economy.personal_wallet_bigint_operations o where o.player=w.player and o.source='gameplay') as purchases,
      (select count(*)::integer from game_economy.personal_energy_upgrades u where u.player=w.player) as owned_levels
      from game_economy.personal_wallet_bigint w where w.player=$1`, [player])).rows[0];
    assert.equal(String(summary.balance), '300', 'one of energy/regen wins; the lower priced regen purchase leaves 300 coins');
    assert.equal(summary.purchases, 2);
    assert.equal(summary.owned_levels, 2);

    // Exactly enough balance for one refill; two different requests race under the same account locks.
    await a.query('reset role');
    await a.query('update game_economy.personal_wallet_bigint set balance=180 where player=$1', [player]);
    await a.query(`set test.actor='${player}';set role authenticated`);
    await a.query('select public.game_personal_energy_status_v1()');
    await a.query('reset role');
    await a.query("update game_economy.personal_energy_state set energy=0,updated_at=clock_timestamp()+interval '1 minute' where player=$1", [player]);
    await a.query(`set test.actor='${player}';set role authenticated`);
    await b.query(`set test.actor='${player}';set role authenticated`);
    const refillRace=await Promise.allSettled([
      a.query("select public.game_personal_energy_refill_v1('10000000-0000-4000-8000-000000000014') as result"),
      b.query("select public.game_personal_energy_refill_v1('10000000-0000-4000-8000-000000000015') as result")
    ]);
    if(refillRace.some(item=>item.status==='rejected')) console.log('Expected losing refill rejected:', refillRace.find(item=>item.status==='rejected').reason.message);
    assert.equal(refillRace.filter(item=>item.status==='fulfilled').length,1,'exactly one concurrent refill may spend available balance');
    assert.equal(refillRace.filter(item=>item.status==='rejected').length,1,'the second refill observes full energy or no balance');
    const winnerIndex=refillRace.findIndex(item=>item.status==='fulfilled');
    const winnerRequest=winnerIndex===0?'10000000-0000-4000-8000-000000000014':'10000000-0000-4000-8000-000000000015';
    const refillReplay=(await a.query(`select public.game_personal_energy_refill_v1('${winnerRequest}') as result`)).rows[0].result;
    assert.equal(refillReplay.replayed,true,'same refill nonce returns receipt without another debit');
    await a.query('reset role');await b.query('reset role');
    const refillSummary=(await a.query(`select w.balance,s.energy,s.refill_count,
      (select count(*)::integer from game_economy.personal_energy_refill_requests r where r.player=w.player) as refills,
      (select count(*)::integer from game_economy.personal_wallet_bigint_operations o where o.player=w.player and o.source='gameplay') as operations
      from game_economy.personal_wallet_bigint w join game_economy.personal_energy_state s using(player) where w.player=$1`,[player])).rows[0];
    assert.equal(String(refillSummary.balance),'0');assert.equal(Number(refillSummary.energy),450);assert.equal(refillSummary.refill_count,1);
    assert.equal(refillSummary.refills,1);assert.equal(refillSummary.operations,3,'concurrent refill creates exactly one wallet debit');

    await a.query('reset role');await a.query('update game_economy.personal_wallet_bigint set balance=48 where player=$1',[player]);
    await a.query(`set test.actor='${player}';set role authenticated`);await b.query(`set test.actor='${player}';set role authenticated`);
    const boostRace=await Promise.allSettled([
      a.query("select public.game_personal_tap_boost_v1('10000000-0000-4000-8000-000000000041') as result"),
      b.query("select public.game_personal_tap_boost_v1('10000000-0000-4000-8000-000000000042') as result")
    ]);
    assert.equal(boostRace.filter(item=>item.status==='fulfilled').length,1,'only one concurrent boost activation can charge while its 60-second window is active');
    assert.equal(boostRace.filter(item=>item.status==='rejected').length,1);
    const boostWinner=boostRace.find(item=>item.status==='fulfilled').value.rows[0].result;
    assert.equal(boostWinner.price,24);assert.equal(boostWinner.balance,24);assert.equal(boostWinner.boost_active,true);
    const boostWinnerIndex=boostRace.findIndex(item=>item.status==='fulfilled');
    const boostRequest=boostWinnerIndex===0?'10000000-0000-4000-8000-000000000041':'10000000-0000-4000-8000-000000000042';
    const boostReplay=(await a.query(`select public.game_personal_tap_boost_v1('${boostRequest}') as result`)).rows[0].result;
    assert.equal(boostReplay.replayed,true);assert.equal(boostReplay.balance,24,'same nonce replay returns the receipt without another charge');
    await a.query('reset role');
    await a.query("update game_economy.personal_tap_boost_state set boost_until=clock_timestamp() where player=$1",[player]);
    await a.query(`set test.actor='${player}';set role authenticated`);
    const boundary=(await a.query('select public.game_personal_energy_status_v1() as result')).rows[0].result;
    assert.equal(boundary.boost_active,false);assert.equal(boundary.boost_seconds_remaining,0,'boost is inactive at the exact server-time expiry boundary');
    const nextBoost=(await a.query("select public.game_personal_tap_boost_v1('10000000-0000-4000-8000-000000000043') as result")).rows[0].result;
    assert.equal(nextBoost.balance,0);assert.equal(nextBoost.boost_active,true,'a new purchase is allowed after server-time expiry');
    await a.query('reset role');
    const boosts=(await a.query(`select count(*)::integer as n from game_economy.personal_tap_boost_requests where player=$1`,[player])).rows[0].n;
    const balance=(await a.query(`select balance from game_economy.personal_wallet_bigint where player=$1`,[player])).rows[0].balance;
    assert.equal(boosts,2);assert.equal(String(balance),'0');
    await b.query('reset role');
    console.log('PASS independent PostgreSQL races: refill one-winner, boost one-winner, replay-safe charge, and exact expiry boundary');
  } finally {
    await Promise.allSettled([a?.end(), b?.end()]);
    let stopped = !started;
    if (ctl && started) {
      try { execFileSync(ctl, ['-D', directory, '-w', '-t', '15', '-m', 'fast', 'stop'], { windowsHide: true, timeout: 20000, stdio: 'ignore' }); stopped = true; }
      catch (error) { console.error('Temporary PostgreSQL shutdown warning:', error.message); process.exitCode = 1; }
    } else if (started) {
      try { await cluster.stop(); stopped = true; }
      catch (error) { console.error('Temporary PostgreSQL shutdown warning:', error.message); process.exitCode = 1; }
    }
    if (stopped) {
      try { fs.rmSync(directory, { recursive: true, force: true }); }
      catch (error) { console.error('Temporary PostgreSQL cleanup warning:', error.message); process.exitCode = 1; }
    } else console.error('Temporary PostgreSQL directory preserved for safe manual cleanup:', directory);
  }
}

main().catch(error => { console.error(error); process.exitCode = 1; });
