// Run with node and @electric-sql/pglite 0.3.14 on NODE_PATH.
const { PGlite } = require('@electric-sql/pglite');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { setTimeout: delay } = require('node:timers/promises');

// Prove the second statement waits before releasing the first transaction.
async function overlap(db, peer, first, second) {
  const pid = Number((await peer.query('select pg_backend_pid()')).rows[0].pg_backend_pid);
  let pending;
  let left;
  await db.exec('begin');
  try {
    left = await first();
    pending = second().then(value => ({ value }), error => ({ error }));
    let waited = false;
    for (let attempt = 0; attempt < 30; attempt++) {
      const row = (await db.query('select pg_backend_pid() = any(pg_blocking_pids(' + pid + ')) as waiting')).rows[0];
      if (row.waiting) { waited = true; break; }
      await delay(50);
    }
    assert.equal(waited, true, 'Expected peer to wait on the first transaction');
    await db.exec('commit');
  } catch (error) {
    await db.exec('rollback').catch(() => {});
    if (pending) await pending;
    throw error;
  }
  return [left, await pending];
}

async function run(db = new PGlite(), peer = null) {
  const owner = '00000000-0000-4000-8000-000000000001';
  const helper = '00000000-0000-4000-8000-000000000002';
  const other = '00000000-0000-4000-8000-000000000003';
  const sql = statement => db.exec(statement);
  const actor = id => sql("set test.actor='" + id + "';set role authenticated");
  const value = async statement => Object.values((await db.query(statement)).rows[0])[0];
  const beat = (order, seq, resume = false) => value(`select private_build_work_v1(${order},${seq},false,${resume})`);
  const age = (order, seconds) => sql(`reset role;update tycoon.private_build_orders set last_beat=clock_timestamp()-interval '${seconds} seconds' where id=${order};set role authenticated`);
  try {
    await sql(`create role anon;create role authenticated;create schema auth;create schema tycoon;
      create table auth.users(id uuid primary key);create table public.cities(id text primary key,display_name text);
      create table public.city_members(user_id uuid,city text);
      create function auth.uid() returns uuid language sql stable as $$select current_setting('test.actor')::uuid$$;
      create function auth.jwt() returns jsonb language sql stable as $$select '{"app_metadata":{"provider":"google"}}'::jsonb$$;
      create function public.game_assert_gameplay_allowed() returns void language sql as $$select$$;
      insert into auth.users values ('${owner}'),('${helper}'),('${other}');insert into cities values ('c','City');
      insert into city_members values ('${owner}','City'),('${helper}','City'),('${other}','City')`);
    await sql(fs.readFileSync(path.join(__dirname,'../migrations/20261214000000_private_construction.sql'),'utf8'));
    await actor(owner);
    const home = await value("select private_build_create_v1(gen_random_uuid(),'Test',1,24)");
    await value('select private_build_choose_first_v1(0)');
    await value('select private_build_choose_first_v1(0)');
    await assert.rejects(value('select private_build_choose_first_v1(1)'));
    await sql(`reset role;insert into tycoon.private_build_accounts values ('${owner}',528);set role authenticated`);
    const post = rate => value(`select private_build_post_v1(${home},gen_random_uuid(),${rate})`);
    let order;
    if (peer) {
      await peer.query("set test.actor='" + owner + "';set role authenticated");
      const request = require('node:crypto').randomUUID();
      const statement = "select private_build_post_v1(" + home + ",'" + request + "',528)";
      const [left, right] = await overlap(db, peer, () => value(statement), () => peer.query(statement));
      assert.ifError(right.error);
      order = left;
      assert.equal(String(order), String(Object.values(right.value.rows[0])[0]));
      console.log('PASS concurrent duplicate posting');
    } else {
      order = await post(528);
    }
    await assert.rejects(post(0));
    await actor(helper);
    await value('select private_build_choose_first_v1(0)');
    if (peer) {
      await peer.query("set test.actor='" + other + "'");
      await peer.query('select private_build_choose_first_v1(0)');
      const statement = `select private_build_accept_v1(${order},0)`;
      const [, right] = await overlap(db, peer, () => value(statement), () => peer.query(statement));
      assert.match(right.error?.message ?? '', /Заказ уже недоступен/);
      await sql('reset role');
      assert.equal(await value(`select worker from tycoon.private_build_orders where id=${order}`), helper);
      await sql('set role authenticated');
      console.log('PASS two distinct helpers competing for one order');
    } else {
      await value(`select private_build_accept_v1(${order},0)`);
    }
    await age(order,60);
    assert.equal((await beat(order,1)).work,0);
    await age(order,8);
    assert.equal((await beat(order,2,true)).work,0);
    await age(order,10);
    const work = (await beat(order,3)).work;
    assert(work >= 10 && work < 11);
    assert.equal((await beat(order,3)).work,work);
    const cancel = () => value(`select private_build_work_v1(${order},0,true)`);
    if (peer) {
      await peer.query("set test.actor='" + helper + "'");
      const [left, right] = await overlap(db, peer, cancel, () => peer.query("select private_build_work_v1(" + order + ",0,true)"));
      assert.ifError(right.error);
      assert.equal(left.payout,10);
      assert.equal(Object.values(right.value.rows[0])[0].payout,10);
      console.log('PASS concurrent duplicate cancellation; balances checked below');
    }
    assert.equal((await cancel()).payout,10);
    assert.equal((await cancel()).payout,10);
    const view = () => value('select private_build_view_v1()');
    assert.equal((await view()).city_balance,10);
    await actor(owner);
    assert.equal((await view()).city_balance,518);
    await value('select private_build_collect_v1()');
    assert.equal((await view()).city_balance,518);
    for (let i = 0; i < 10; i++) {
      const own = await post(0);
      await value(`select private_build_accept_v1(${own},0)`);
      await age(own,100000);
      assert.equal((await beat(own,1)).status,'finished');
    }
    assert.equal((await view()).completion_reports[0].spent,10);
    await value('select private_build_collect_v1()');
    assert.equal((await view()).city_balance,518);
    await sql(`reset role;update tycoon.private_build_homes set completed_at=clock_timestamp()-interval '100 seconds';
      update tycoon.private_build_income set accounted_to=clock_timestamp()-interval '100 seconds';
      insert into tycoon.private_build_tariffs values(clock_timestamp()-interval '20 seconds',10,4,1);set role authenticated`);
    await value('select private_build_collect_v1()');
    await value('select private_build_collect_v1()');
    assert.equal((await view()).city_balance,526);
    await sql('reset role');
    assert.equal(Number(await value('select balance from tycoon.private_build_treasuries')),2);
    console.log('PASS construction RPC, assignment, presence, refund, commissioning, tariff and treasury');
  } finally {
    await db.close();
  }
}
async function nativeTest() {
  const { pathToFileURL } = require('node:url');
  const { execFileSync } = require('node:child_process');
  const { randomBytes, randomInt } = require('node:crypto');
  const os = require('node:os');
  const { default: Postgres } = await import(pathToFileURL(require.resolve('embedded-postgres')).href);
  const databaseDir = fs.mkdtempSync(path.join(os.tmpdir(),'private-build-suite-'));
  const port = randomInt(30000,55000);
  const cluster = new Postgres({
    databaseDir, port, password: randomBytes(32).toString('hex'),
    persistent: false, postgresFlags: ['-h','127.0.0.1'], initdbFlags: ['--locale=C','--encoding=UTF8'], onLog: console.log
  });
  const ctl = process.platform === 'win32' ? path.join(path.dirname(require.resolve('@embedded-postgres/windows-x64')), '..','native','bin','pg_ctl.exe') : null;
  let first, second, started = false;
  function client() {
    const { Client } = require('node:module').createRequire(require.resolve('embedded-postgres'))('pg');
    return new Client({ host: '127.0.0.1', port, user: 'postgres', password: cluster.options.password,
      database: 'postgres', connectionTimeoutMillis: 1200, query_timeout: 12000 });
  }
  try {
    console.log('Initialising isolated PostgreSQL');
    await cluster.initialise();
    if (ctl) {
      // pg_ctl uses a restricted token on Windows, unlike launching postgres.exe directly.
      execFileSync(ctl, ['-D', databaseDir, '-W', '-l', path.join(databaseDir, 'server.log'),
        '-o', '-h 127.0.0.1 -p ' + port, 'start'], { windowsHide: true, timeout: 8000, stdio: 'ignore' });
    } else {
      await cluster.start();
    }
    started = true;
    console.log('Connecting to local temporary cluster');
    for (let tries = 0; tries < 12; tries++) {
      first = client();
      try {
        await first.connect();
        break;
      } catch (error) {
        await first.end().catch(() => {});
        first = null;
        if (tries === 11) throw error;
        await delay(200);
      }
    }
    second = client();
    await second.connect();
    for (const connection of [first, second]) {
      await connection.query("set lock_timeout = '6s'; set statement_timeout = '8s'");
    }
    console.log('Two independent connections opened');
    await run({
      exec: statement => first.query(statement),
      query: statement => first.query(statement),
      close: async () => {}
    }, second);
  } finally {
    await Promise.allSettled([first?.end(), second?.end()]);
    if (ctl && started) {
      try {
        execFileSync(ctl, ['-D', databaseDir, '-w', '-t', '6', '-m', 'fast', 'stop'],
          { windowsHide: true, timeout: 8500, stdio: 'ignore' });
      } catch (error) {
        console.error('Temporary cluster teardown warning:', error.message);
        process.exitCode = 1;
      }
    } else if (!ctl && started) {
      await cluster.stop();
    }
  }
}

(process.argv.includes("--native") ? nativeTest() : run()).catch(error => { console.error(error); process.exitCode = 1 });
