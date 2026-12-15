const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { randomBytes, randomInt } = require('node:crypto');
const { pathToFileURL } = require('node:url');
const { Client } = require('node:module').createRequire(require.resolve('embedded-postgres'))('pg');
const bigintMigration = fs.readFileSync(path.join(__dirname, '../migrations/20261216000000_personal_wallet_bigint.sql'), 'utf8');
const managerMigration = fs.readFileSync(path.join(__dirname, '../migrations/20270102000000_personal_ordinary_managers.sql'), 'utf8');
const player = '00000000-0000-4000-8000-000000000001';
const requestHire = '10000000-0000-4000-8000-000000000021';
const requestClaim = '10000000-0000-4000-8000-000000000022';
const wait = ms => new Promise(resolve => setTimeout(resolve,ms));

async function waitForBlock(observer, waiterPid, blockerPid) {
  const until = Date.now()+7000;
  while(Date.now()<until) {
    if((await observer.query('select $1=any(pg_blocking_pids($2::integer)) blocked',[blockerPid,waiterPid])).rows[0].blocked) return;
    await wait(40);
  }
  throw new Error(`Expected connection ${waiterPid} to wait for ${blockerPid}`);
}

async function main() {
  const {default:Postgres}=await import(pathToFileURL(require.resolve('embedded-postgres')).href);
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'personal-ordinary-manager-race-'));
  const port=randomInt(30000,55000);const password=randomBytes(32).toString('hex');
  const cluster=new Postgres({databaseDir:dir,port,password,persistent:false,postgresFlags:['-h','127.0.0.1'],initdbFlags:['--locale=C','--encoding=UTF8']});
  const ctl=process.platform==='win32'?path.join(path.dirname(require.resolve('@embedded-postgres/windows-x64')),'..','native','bin','pg_ctl.exe'):null;
  let a,b,started=false;
  const client=()=>new Client({host:'127.0.0.1',port,user:'postgres',password,database:'postgres',connectionTimeoutMillis:2500,query_timeout:15000});
  try {
    await cluster.initialise();
    if(ctl)execFileSync(ctl,['-D',dir,'-W','-l',path.join(dir,'server.log'),'-o',`-h 127.0.0.1 -p ${port}`,'start'],{windowsHide:true,timeout:9000,stdio:'ignore'});
    else await cluster.start();
    started=true;
    for(let i=0;i<20;i++){a=client();try{await a.connect();break;}catch(e){await a.end().catch(()=>{});a=null;if(i===19)throw e;await wait(150);}}
    b=client();await b.connect();
    for(const connection of [a,b])await connection.query("set lock_timeout='8s';set statement_timeout='12s'");
    await a.query(`create role anon;create role authenticated;create role service_role;
      create schema auth;create schema tycoon;create schema game_economy;
      create table auth.users(id uuid primary key);insert into auth.users values('${player}');
      create function auth.uid() returns uuid language sql stable as $$select current_setting('test.actor')::uuid$$;
      create function auth.jwt() returns jsonb language sql stable as $$select '{"app_metadata":{"provider":"google"}}'::jsonb$$;
      create function public.game_assert_gameplay_allowed() returns void language plpgsql as $$begin return;end$$;
      create table tycoon.wallets(player uuid primary key references auth.users(id),coins integer not null default 0,materials integer not null default 0);
      insert into tycoon.wallets values('${player}',100000,0);`);
    await a.query(bigintMigration);
    await a.query(`insert into game_economy.personal_wallet_bigint_ready_players(player) values('${player}');set role service_role;
      select game_economy.migrate_personal_wallet_bigint_v1('${player}');reset role;
      update game_economy.personal_wallet_bigint_rollout set enabled=true,legacy_writers_fenced=true;
      create table tycoon.tap_scores(player uuid primary key references auth.users(id),taps bigint not null default 0,earned bigint not null default 0);
      insert into tycoon.tap_scores values('${player}',2000,2000);`);
    await a.query(managerMigration);
    await a.query(`insert into game_economy.personal_ordinary_manager_state_v1(player,manager_count,last_settled_at,last_claim_at)
      values('${player}',1,clock_timestamp()-interval '1 hour',clock_timestamp()-interval '1 hour')`);

    await a.query('begin');
    await a.query(`set test.actor='${player}';set role authenticated`);
    const hire=(await a.query(`select public.game_personal_ordinary_managers_action_v1('hire','${requestHire}') result`)).rows[0].result;
    assert.equal(hire.manager_count,2);assert.equal(hire.price,40000);assert.equal(hire.claimable,120);
    const pidA=(await a.query('select pg_backend_pid() pid')).rows[0].pid;
    await b.query(`set test.actor='${player}';set role authenticated`);
    const pidB=(await b.query('select pg_backend_pid() pid')).rows[0].pid;
    const pending=b.query(`select public.game_personal_ordinary_managers_action_v1('claim','${requestClaim}') result`).then(result=>({result}),error=>({error}));
    await waitForBlock(a,pidB,pidA);
    await a.query('commit');
    const claimed=await pending;if(claimed.error)throw claimed.error;
    const result=claimed.result.rows[0].result;
    assert.equal(result.amount,120);assert.equal(result.manager_count,2);assert.equal(String(result.balance),'60120');
    await a.query('reset role');
    const replay=(await a.query(`select public.game_personal_ordinary_managers_action_v1('claim','${requestClaim}') result`)).rows[0].result;
    assert.equal(replay.replayed,true);assert.equal(replay.amount,120);assert.equal(String(replay.balance),'60120');
    const final=(await a.query(`select balance::text,(select count(*)::int from game_economy.personal_wallet_bigint_operations where player='${player}' and operation_kind='debit' and source='manager') debits,
      (select count(*)::int from game_economy.personal_wallet_bigint_operations where player='${player}' and operation_kind='credit' and source='manager') credits,
      (select manager_count::int from game_economy.personal_ordinary_manager_state_v1 where player='${player}') managers,
      (select pending_coins::text from game_economy.personal_ordinary_manager_state_v1 where player='${player}') pending from game_economy.personal_wallet_bigint where player='${player}'`)).rows[0];
    assert.deepEqual(final,{balance:'60120',debits:1,credits:1,managers:2,pending:'0'});
    console.log('PASS two-session ordinary manager race: PostgreSQL observed advisory-lock wait; hire settled old-count accrual before purchase; concurrent claim credited once and replay stayed idempotent');
  } finally {
    await Promise.allSettled([a?.end(),b?.end()]);
    if(ctl&&started){try{execFileSync(ctl,['-D',dir,'-w','-t','7','-m','fast','stop'],{windowsHide:true,timeout:9500,stdio:'ignore'});}catch(error){console.error('Temporary ordinary-manager PostgreSQL shutdown failed:',error.message);process.exitCode=1;}}
    else if(started)await cluster.stop();
  }
}
main().catch(error=>{console.error(error);process.exitCode=1;});
