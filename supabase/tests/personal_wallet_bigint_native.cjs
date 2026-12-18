const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { randomBytes, randomInt } = require('node:crypto');
const { pathToFileURL } = require('node:url');
const { Client } = require('node:module').createRequire(require.resolve('embedded-postgres'))('pg');

const root = path.resolve(__dirname, '..', '..');
const migrationRead = fs.readFileSync(path.join(root, 'supabase/migrations/20261215000000_personal_wallet_read.sql'), 'utf8');
const migrationBigint = fs.readFileSync(path.join(root, 'supabase/migrations/20261216000000_personal_wallet_bigint.sql'), 'utf8');
const delay = ms => new Promise(resolve => setTimeout(resolve, ms));
const ids = {
  oldWins: '00000000-0000-4000-8000-000000000001',
  migrationWins: '00000000-0000-4000-8000-000000000002',
  legacy: '00000000-0000-4000-8000-000000000003'
};

async function waitForBlock(observer, waiterPid, blockerPid) {
  const deadline = Date.now() + 5000;
  while (Date.now() < deadline) {
    const result = await observer.query('select $1 = any(pg_blocking_pids($2::integer)) as blocked', [blockerPid, waiterPid]);
    if (result.rows[0].blocked) return;
    await delay(40);
  }
  throw new Error(`Expected backend ${waiterPid} to wait on ${blockerPid}`);
}

async function main() {
  const { default: Postgres } = await import(pathToFileURL(require.resolve('embedded-postgres')).href);
  const databaseDir = fs.mkdtempSync(path.join(os.tmpdir(), 'wallet-bigint-race-'));
  const port = randomInt(30000, 55000);
  const cluster = new Postgres({ databaseDir, port, password: randomBytes(32).toString('hex'), persistent: false,
    postgresFlags: ['-h', '127.0.0.1'], initdbFlags: ['--locale=C', '--encoding=UTF8'] });
  const ctl = process.platform === 'win32'
    ? path.join(path.dirname(require.resolve('@embedded-postgres/windows-x64')), '..', 'native', 'bin', 'pg_ctl.exe') : null;
  let a, b, started = false;
  const client = () => new Client({ host: '127.0.0.1', port, user: 'postgres', password: cluster.options.password,
    database: 'postgres', connectionTimeoutMillis: 2000, query_timeout: 15000 });
  try {
    await cluster.initialise();
    if (ctl) {
      execFileSync(ctl, ['-D', databaseDir, '-W', '-l', path.join(databaseDir, 'server.log'),
        '-o', '-h 127.0.0.1 -p ' + port, 'start'], { windowsHide: true, timeout: 8000, stdio: 'ignore' });
    } else await cluster.start();
    started = true;
    for (let attempt = 0; attempt < 20; attempt++) {
      a = client();
      try { await a.connect(); break; }
      catch (error) {
        await a.end().catch(() => {});
        a = null;
        if (attempt === 19) throw error;
        await delay(150);
      }
    }
    b = client();
    await b.connect();
    for (const c of [a,b]) await c.query("set lock_timeout='6s'; set statement_timeout='12s'");

    await a.query(`create role anon; create role authenticated; create role service_role;
      create schema auth; create schema tycoon;
      create table auth.users(id uuid primary key);
      create function auth.uid() returns uuid language sql stable as $$ select null::uuid $$;
      create function auth.jwt() returns jsonb language sql stable as $$ select '{"app_metadata":{"provider":"google"}}'::jsonb $$;
      create function public.game_assert_gameplay_allowed() returns void language sql as $$ select $$;
      create table tycoon.wallets(player uuid primary key references auth.users(id), coins integer not null default 0 check(coins>=0), materials integer not null default 0);
      create table tycoon.private_build_specialists(player uuid not null, specialist smallint not null, level smallint not null, primary key(player,specialist));
      create table tycoon.private_build_orders(worker uuid, specialist smallint, status text);
      insert into auth.users values ('${ids.oldWins}'),('${ids.migrationWins}'),('${ids.legacy}');
      insert into tycoon.wallets(player,coins) values ('${ids.oldWins}',1000),('${ids.migrationWins}',2000),('${ids.legacy}',3000);
      create function public.legacy_credit(p_player uuid,p_amount integer) returns void
        language plpgsql security definer set search_path='' as $$ begin
          update tycoon.wallets set coins=coins+p_amount where player=p_player;
        end $$;
      create function public.legacy_transfer(p_sender uuid,p_recipient uuid,p_amount integer) returns void
        language plpgsql security definer set search_path='' as $$ begin
          update tycoon.wallets set coins=coins-p_amount where player=p_sender and coins>=p_amount;
          update tycoon.wallets set coins=coins+p_amount where player=p_recipient;
        end $$;`);
    await a.query(migrationRead);
    await a.query(migrationBigint);
    await a.query(`insert into game_economy.personal_wallet_bigint_ready_players(player)
      values('${ids.oldWins}'),('${ids.migrationWins}')`);

    // Existing old writer wins the shared per-player lock; snapshot must include its committed credit.
    await a.query('begin');
    await a.query(`select public.legacy_credit('${ids.oldWins}',25)`);
    const aPid = (await a.query('select pg_backend_pid() as pid')).rows[0].pid;
    await b.query('set role service_role');
    const bPid = (await b.query('select pg_backend_pid() as pid')).rows[0].pid;
    const pendingMigration = b.query(`select game_economy.migrate_personal_wallet_bigint_v1('${ids.oldWins}') as result`)
      .then(result => ({ result }), error => ({ error }));
    await waitForBlock(a, bPid, aPid);
    await a.query('commit');
    const migratedFirst = await pendingMigration;
    if (migratedFirst.error) throw migratedFirst.error;
    assert.equal(String(migratedFirst.result.rows[0].result.balance), '1025');

    // Migration wins the lock; a legacy update must block, then fail without touching the old balance.
    await b.query('begin');
    const secondMigration = await b.query(`select game_economy.migrate_personal_wallet_bigint_v1('${ids.migrationWins}') as result`);
    assert.equal(String(secondMigration.rows[0].result.balance), '2000');
    const legacyPid = (await a.query('select pg_backend_pid() as pid')).rows[0].pid;
    const pendingOldUpdate = a.query(`select public.legacy_credit('${ids.migrationWins}',50)`)
      .then(result => ({ result }), error => ({ error }));
    const migrationPid = (await b.query('select pg_backend_pid() as pid')).rows[0].pid;
    await waitForBlock(b, legacyPid, migrationPid);
    await b.query('commit');
    const oldResult = await pendingOldUpdate;
    assert.equal(oldResult.error?.code, '55000', 'legacy writer should be fenced after the snapshot commits');

    // Old cohort unaffected, migrated row rejects direct UPDATE/DELETE/INSERT, service ledger remains sole writer.
    await a.query(`select public.legacy_credit('${ids.legacy}',11)`);
    assert.equal((await a.query(`select coins from tycoon.wallets where player='${ids.legacy}'`)).rows[0].coins, 3011);
    await assert.rejects(a.query(`select public.legacy_transfer('${ids.legacy}','${ids.migrationWins}',10)`), error => error.code === '55000');
    assert.equal((await a.query(`select coins from tycoon.wallets where player='${ids.legacy}'`)).rows[0].coins, 3011,
      'legacy transfer debit must roll back when its migrated recipient is fenced');
    for (const statement of [
      `update tycoon.wallets set coins=coins-1 where player='${ids.oldWins}'`,
      `delete from tycoon.wallets where player='${ids.oldWins}'`,
      `insert into tycoon.wallets(player,coins) values('${ids.oldWins}',1)`
    ]) {
      await assert.rejects(a.query(statement), error => error.code === '55000');
    }
    const request = '10000000-0000-4000-8000-000000000003';
    const debit = await b.query(`select game_economy.apply_personal_wallet_bigint_v1('${ids.oldWins}','${request}','debit',25,'gameplay') as result`);
    assert.equal(String(debit.rows[0].result.balance), '1000');
    const replay = await b.query(`select game_economy.apply_personal_wallet_bigint_v1('${ids.oldWins}','${request}','debit',25,'gameplay') as result`);
    assert.equal(replay.rows[0].result.replayed, true);
    assert.equal((await a.query(`select count(*)::integer as n from game_economy.personal_wallet_bigint_operations where player='${ids.oldWins}' and operation_kind='debit'`)).rows[0].n, 1);
    assert.equal((await a.query('select enabled from game_economy.personal_wallet_bigint_rollout where singleton')).rows[0].enabled, false);
    console.log('PASS two-session writer/snapshot races, per-account old-write fence, legacy cohort, atomic transfer rollback, idempotent bigint journal');
  } finally {
    await Promise.allSettled([a?.end(), b?.end()]);
    if (ctl && started) {
      try {
        execFileSync(ctl, ['-D', databaseDir, '-w', '-t', '6', '-m', 'fast', 'stop'], { windowsHide: true, timeout: 8500, stdio: 'ignore' });
      } catch (error) {
        console.error('Temporary cluster shutdown failed:', error.message);
        const logPath = path.join(databaseDir, 'server.log');
        if (fs.existsSync(logPath)) console.error(fs.readFileSync(logPath, 'utf8'));
        process.exitCode = 1;
      }
    } else if (started) await cluster.stop();
  }
}

main().catch(error => { console.error(error); process.exitCode = 1; });
