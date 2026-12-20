const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { randomBytes, randomInt } = require('node:crypto');
const { pathToFileURL } = require('node:url');
const { Client } = require('node:module').createRequire(require.resolve('embedded-postgres'))('pg');
const migration = fs.readFileSync(path.join(__dirname, '../migrations/20270101000000_personal_coin_cosmetics.sql'), 'utf8');
const ids = ['00000000-0000-4000-8000-000000000001'];
const wait = ms => new Promise(resolve => setTimeout(resolve, ms));

async function waitForBlock(observer, waiterPid, blockerPid) {
  const until = Date.now() + 6000;
  while (Date.now() < until) {
    if ((await observer.query('select $1=any(pg_blocking_pids($2::integer)) blocked', [blockerPid, waiterPid])).rows[0].blocked) return;
    await wait(40);
  }
  throw new Error(`Expected connection ${waiterPid} to wait for ${blockerPid}`);
}

async function main() {
  const { default: Postgres } = await import(pathToFileURL(require.resolve('embedded-postgres')).href);
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'personal-cosmetic-race-'));
  const port = randomInt(30000, 55000);
  const password = randomBytes(32).toString('hex');
  const cluster = new Postgres({ databaseDir: dir, port, password, persistent: false,
    postgresFlags: ['-h', '127.0.0.1'], initdbFlags: ['--locale=C', '--encoding=UTF8'] });
  const ctl = process.platform === 'win32' ? path.join(path.dirname(require.resolve('@embedded-postgres/windows-x64')), '..', 'native', 'bin', 'pg_ctl.exe') : null;
  let a, b, started = false;
  const client = () => new Client({ host: '127.0.0.1', port, user: 'postgres', password, database: 'postgres', connectionTimeoutMillis: 2500, query_timeout: 15000 });
  try {
    await cluster.initialise();
    if (ctl) execFileSync(ctl, ['-D', dir, '-W', '-l', path.join(dir, 'server.log'), '-o', `-h 127.0.0.1 -p ${port}`, 'start'], { windowsHide: true, timeout: 9000, stdio: 'ignore' });
    else await cluster.start();
    started = true;
    for (let i = 0; i < 20; i++) { a = client(); try { await a.connect(); break; } catch (e) { await a.end().catch(() => {}); a = null; if (i === 19) throw e; await wait(150); } }
    b = client(); await b.connect();
    for (const c of [a, b]) await c.query("set lock_timeout='8s';set statement_timeout='12s'");
    await a.query(`create role anon;create role authenticated;create role service_role;
      create schema auth;create schema tycoon;create schema game_economy;
      create table auth.users(id uuid primary key);create function auth.uid() returns uuid language sql stable as $$select current_setting('test.actor')::uuid$$;
      create function auth.jwt() returns jsonb language sql stable as $$select '{"app_metadata":{"provider":"google"}}'::jsonb$$;
      create function public.game_assert_gameplay_allowed() returns void language plpgsql as $$begin return;end$$;
      create table tycoon.wallets(player uuid primary key,coins integer not null default 0);
      create function tycoon.tax_basis(amount integer) returns integer language sql immutable strict as $$select amount$$;
      insert into auth.users values('${ids[0]}');
      create table game_economy.personal_wallet_bigint_rollout(singleton boolean primary key,enabled boolean not null);insert into game_economy.personal_wallet_bigint_rollout values(true,true);
      create table game_economy.personal_wallet_bigint_ready_players(player uuid primary key references auth.users(id));insert into game_economy.personal_wallet_bigint_ready_players values('${ids[0]}');
      create table game_economy.personal_wallet_bigint(player uuid primary key references auth.users(id),balance bigint not null,imported_legacy_coins integer not null);
      alter table game_economy.personal_wallet_bigint enable row level security;revoke all on game_economy.personal_wallet_bigint from public,anon,authenticated;
      insert into game_economy.personal_wallet_bigint values('${ids[0]}',2000000,2000000);
      create table game_economy.personal_wallet_bigint_operations(id bigint generated always as identity primary key,player uuid not null,operation_key uuid not null,
        operation_kind text not null check(operation_kind in('opening_snapshot','credit','debit')),amount bigint not null,balance_after bigint not null,
        source text not null check(source in('legacy_server_wallet','confirmed_tap','manager','gameplay','personal_transfer') or source like 'specialist:%'),
        base_amount bigint,reward_rank_index smallint,reward_multiplier smallint,reward_category text,unique(player,operation_key),
        check(reward_rank_index is null or reward_rank_index between 0 and 10),check(reward_multiplier is null or reward_multiplier between 1 and 11),
        check(base_amount is null or amount=base_amount*coalesce(reward_multiplier,1)));
      alter table game_economy.personal_wallet_bigint_operations enable row level security;revoke all on game_economy.personal_wallet_bigint_operations from public,anon,authenticated;
      create table game_economy.personal_wallet_reward_rank(player uuid primary key,attained_rank_index smallint not null,updated_at timestamptz default now());
      create function game_economy.personal_reward_rank_for_balance_v1(bigint) returns smallint language sql immutable as $$select 0::smallint$$;
      create function game_economy.personal_wallet_reward_rank_sync_v1() returns trigger language plpgsql as $$begin return new;end$$;
      create trigger personal_wallet_reward_rank_sync_v1 after insert or update of balance on game_economy.personal_wallet_bigint for each row execute function game_economy.personal_wallet_reward_rank_sync_v1();
      insert into game_economy.personal_wallet_reward_rank values('${ids[0]}',0,now());`);
    await a.query(migration);
    const requestA = '10000000-0000-4000-8000-000000000001';
    const requestB = '10000000-0000-4000-8000-000000000002';
    await a.query('begin');
    await a.query(`set test.actor='${ids[0]}';set role authenticated`);
    const first = (await a.query(`select public.game_personal_coin_cosmetic_action_v1('purchase','night_grozny','${requestA}') result`)).rows[0].result;
    assert.equal(first.charged, 1000000);
    const pidA = (await a.query('select pg_backend_pid() pid')).rows[0].pid;
    await b.query(`set test.actor='${ids[0]}';set role authenticated`);
    const pidB = (await b.query('select pg_backend_pid() pid')).rows[0].pid;
    const pending = b.query(`select public.game_personal_coin_cosmetic_action_v1('purchase','night_grozny','${requestB}') result`).then(result => ({ result }), error => ({ error }));
    await waitForBlock(a, pidB, pidA);
    await a.query('commit');
    const second = await pending;
    if (second.error) throw second.error;
    assert.equal(second.result.rows[0].result.charged, 0);
    assert.deepEqual(second.result.rows[0].result.owned, ['night_grozny']);
    await a.query('reset role');
    const summary = (await a.query(`select balance::text,(select count(*)::int from game_economy.personal_wallet_bigint_operations where source='cosmetic_purchase') purchases,
      (select count(*)::int from game_economy.personal_coin_cosmetic_ownership_v1) ownership,
      (select count(*)::int from game_economy.personal_coin_cosmetic_requests_v1) requests from game_economy.personal_wallet_bigint where player='${ids[0]}'`)).rows[0];
    assert.deepEqual(summary, { balance: '1000000', purchases: 1, ownership: 1, requests: 2 });
    console.log('PASS two-session cosmetic purchase race: PostgreSQL observed advisory-lock wait; concurrent purchase charged once and recorded both request receipts');
  } finally {
    await Promise.allSettled([a?.end(), b?.end()]);
    if (ctl && started) { try { execFileSync(ctl, ['-D', dir, '-w', '-t', '7', '-m', 'fast', 'stop'], { windowsHide: true, timeout: 9500, stdio: 'ignore' }); } catch (error) { console.error('Temporary cosmetic-test PostgreSQL shutdown failed:', error.message); process.exitCode = 1; } }
    else if (started) await cluster.stop();
  }
}
main().catch(error => { console.error(error); process.exitCode = 1; });
