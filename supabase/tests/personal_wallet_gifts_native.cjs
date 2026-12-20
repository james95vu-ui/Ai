const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { randomBytes, randomInt } = require('node:crypto');
const { pathToFileURL } = require('node:url');
const { Client } = require('node:module').createRequire(require.resolve('embedded-postgres'))('pg');

const migration = fs.readFileSync(path.join(__dirname, '../migrations/20261231000000_personal_wallet_gifts.sql'), 'utf8');
const ids = ['00000000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000002'];
const reqA = '10000000-0000-4000-8000-000000000001';
const reqB = '10000000-0000-4000-8000-000000000002';
const delay = ms => new Promise(resolve => setTimeout(resolve, ms));

async function waitForBlock(observer, waiterPid, blockerPid) {
  const until = Date.now() + 6000;
  while (Date.now() < until) {
    if ((await observer.query('select $1=any(pg_blocking_pids($2::integer)) blocked',[blockerPid,waiterPid])).rows[0].blocked) return;
    await delay(40);
  }
  throw new Error(`Expected connection ${waiterPid} to wait for ${blockerPid}`);
}

async function main() {
  const { default: Postgres } = await import(pathToFileURL(require.resolve('embedded-postgres')).href);
  const dir = fs.mkdtempSync(path.join(os.tmpdir(),'personal-gift-race-'));
  const port = randomInt(30000,55000);
  const cluster = new Postgres({databaseDir:dir,port,password:randomBytes(32).toString('hex'),persistent:false,
    postgresFlags:['-h','127.0.0.1'],initdbFlags:['--locale=C','--encoding=UTF8']});
  const ctl = process.platform==='win32' ? path.join(path.dirname(require.resolve('@embedded-postgres/windows-x64')),'..','native','bin','pg_ctl.exe') : null;
  let a,b,started=false;
  const client=()=>new Client({host:'127.0.0.1',port,user:'postgres',password:cluster.options.password,database:'postgres',connectionTimeoutMillis:2500,query_timeout:15000});
  try {
    await cluster.initialise();
    if(ctl) execFileSync(ctl,['-D',dir,'-W','-l',path.join(dir,'server.log'),'-o',`-h 127.0.0.1 -p ${port}`,'start'],{windowsHide:true,timeout:9000,stdio:'ignore'});
    else await cluster.start();
    started=true;
    console.log('native gift test: isolated PostgreSQL started');
    for(let attempt=0;attempt<20;attempt++) {
      a=client();
      try { await a.connect(); break; }
      catch(error) { await a.end().catch(()=>{});a=null;if(attempt===19) throw error;await delay(150); }
    }
    b=client();await b.connect();
    console.log('native gift test: both database sessions connected');
    for(const c of [a,b]) await c.query("set lock_timeout='8s'; set statement_timeout='12s'");
    await a.query(`create role anon;create role authenticated;create role service_role;
      create schema auth;create schema tycoon;create schema game_economy;
      create table auth.users(id uuid primary key);
      create function auth.uid() returns uuid language sql stable as $$select current_setting('test.actor')::uuid$$;
      create function auth.jwt() returns jsonb language sql stable as $$select '{"app_metadata":{"provider":"google"}}'::jsonb$$;
      create function public.game_assert_gameplay_allowed() returns void language plpgsql as $$begin return; end$$;
      create table tycoon.wallets(player uuid primary key,coins integer not null default 0);
      create function tycoon.tax_basis(amount integer) returns integer language sql immutable strict as $$
        select least(amount,200)*5+greatest(0,least(amount-200,500))*12+greatest(0,amount-700)*25$$;
      insert into auth.users values('${ids[0]}'),('${ids[1]}');
      create table game_economy.personal_wallet_bigint_rollout(singleton boolean primary key,enabled boolean not null);
      insert into game_economy.personal_wallet_bigint_rollout values(true,true);
      create table game_economy.personal_wallet_bigint_ready_players(player uuid primary key references auth.users(id));
      insert into game_economy.personal_wallet_bigint_ready_players values('${ids[0]}'),('${ids[1]}');
      create table game_economy.personal_wallet_bigint(player uuid primary key references auth.users(id),balance bigint not null,imported_legacy_coins integer not null);
      insert into game_economy.personal_wallet_bigint values('${ids[0]}',10000,10000),('${ids[1]}',10000,10000);
      create table game_economy.personal_wallet_bigint_operations(id bigint generated always as identity primary key,player uuid not null,operation_key uuid not null,
        operation_kind text not null check(operation_kind in('opening_snapshot','credit','debit')),amount bigint not null,balance_after bigint not null,
        source text not null check(source in('legacy_server_wallet','confirmed_tap','manager','gameplay') or source like 'specialist:%'),
        base_amount bigint,reward_rank_index smallint,reward_multiplier smallint,reward_category text,unique(player,operation_key),
        check(reward_rank_index is null or reward_rank_index between 0 and 10),check(reward_multiplier is null or reward_multiplier between 1 and 11),
        check(base_amount is null or amount=base_amount*coalesce(reward_multiplier,1)));
      create table game_economy.personal_wallet_reward_rank(player uuid primary key,attained_rank_index smallint not null,updated_at timestamptz default now());
      create function game_economy.personal_reward_rank_for_balance_v1(bigint) returns smallint language sql immutable as $$select 1::smallint$$;
      create function game_economy.personal_wallet_reward_rank_sync_v1() returns trigger language plpgsql as $$begin
        insert into game_economy.personal_wallet_reward_rank values(new.player,1,now()) on conflict(player) do nothing;return new;end$$;
      create trigger personal_wallet_reward_rank_sync_v1 after insert or update of balance on game_economy.personal_wallet_bigint
        for each row execute function game_economy.personal_wallet_reward_rank_sync_v1();
      insert into game_economy.personal_wallet_reward_rank values('${ids[0]}',1,now()),('${ids[1]}',1,now());`);
    console.log('native gift test: fixture ready');
    await a.query(migration);
    console.log('native gift test: migration applied');

    await a.query('begin');
    await a.query(`set test.actor='${ids[0]}';set role authenticated`);
    const first = await a.query(`select public.game_personal_wallet_gift_v1('${ids[1]}',500,'${reqA}') result`);
    console.log('native gift test: first transfer holds both account locks');
    assert.equal(first.rows[0].result.fee_amount,46);
    const pidA=(await a.query('select pg_backend_pid() pid')).rows[0].pid;
    await b.query(`set test.actor='${ids[1]}';set role authenticated`);
    const pidB=(await b.query('select pg_backend_pid() pid')).rows[0].pid;
    const pending=b.query(`select public.game_personal_wallet_gift_v1('${ids[0]}',500,'${reqB}') result`)
      .then(result=>({result}),error=>({error}));
    await waitForBlock(a,pidB,pidA);
    console.log('native gift test: opposite transfer is confirmed blocked');
    await a.query('commit');
    const second=await pending;
    if(second.error) throw second.error;
    assert.equal(second.result.rows[0].result.fee_amount,46);
    await a.query('reset role');
    const balances=(await a.query(`select player,balance::text from game_economy.personal_wallet_bigint order by player`)).rows;
    assert.deepEqual(balances.map(r=>r.balance),['9954','9954']);
    const counts=await a.query(`select count(*)::int gifts,sum(gross_amount)::int gross,sum(fee_amount)::int fees
      from game_economy.personal_wallet_gifts_v1`);
    assert.deepEqual(counts.rows[0],{gifts:2,gross:1000,fees:92});
    assert.equal((await a.query(`select sent_gross from game_economy.personal_wallet_gift_daily_v1 where player='${ids[0]}' and utc_day=(now() at time zone 'UTC')::date`)).rows[0].sent_gross,500);
    console.log('PASS two-session opposite-direction gifts: observed advisory-lock wait, both transfers committed once, fee and balances reconcile');
  } finally {
    await Promise.allSettled([a?.end(),b?.end()]);
    if(ctl&&started) {
      try { execFileSync(ctl,['-D',dir,'-w','-t','7','-m','fast','stop'],{windowsHide:true,timeout:9500,stdio:'ignore'}); }
      catch(error) { console.error('Temporary gift-test PostgreSQL shutdown failed:',error.message); process.exitCode=1; }
    } else if(started) await cluster.stop();
  }
}
main().catch(error=>{console.error(error);process.exitCode=1;});
