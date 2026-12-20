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
    await a.query(`create table game_economy.server_super_coin_wallet_v1(player uuid primary key references auth.users(id),balance bigint not null check(balance>=0));
      create table game_economy.personal_wallet_reward_rank(player uuid primary key,attained_rank_index smallint);`);
    await a.query(fs.readFileSync(path.join(__dirname,'../migrations/20270120000000_personal_workshops.sql'),'utf8'));
    const req=n=>'10000000-0000-4000-8000-'+String(n).padStart(12,'0');
    const workshop=(conn,action='status',nonce=null,slot=0,level=0,price=0)=>conn.query(
      'select public.game_personal_workshops_v1($1,$2,$3,$4,$5) result',[action,nonce,slot,level,price]).then(r=>r.rows[0].result);
    const race=async(first,second,rollback=false)=>{
      await a.query('begin');
      const one=await first();
      const pending=second().then(value=>({value}),error=>({error}));
      await waitForBlock(a,pidB,pidA);
      await a.query(rollback?'rollback':'commit');
      return [one,await pending];
    };
    // A rolled-back activation leaves the old client and wallet usable.
    await a.query('begin');
    assert.deepEqual((await workshop(a)).levels,[1,1]);
    await a.query('rollback');
    assert.equal((await b.query('select public.game_personal_ordinary_managers_status_v1() result')).rows[0].result.enabled,true);
    const [converted,old]=await race(()=>workshop(a),()=>b.query(
      'select public.game_personal_ordinary_managers_action_v1($1,$2) result',['claim',req(40)]));
    assert.deepEqual(converted.levels,[1,1]);
    assert.equal(old.value.rows[0].result.error,'workshops_client_update_required');
    await a.query(`update game_economy.personal_wallet_bigint set balance=1000000 where player='${player}'`);
    const [opened,retry]=await race(()=>workshop(a,'open',req(41),0,2,90000),()=>workshop(b,'open',req(41),0,2,90000));
    assert.equal(opened.balance,'910000');
    assert.equal(retry.value.balance,'910000');
    assert.equal(retry.value.replayed,true);
    const [upgraded,stale]=await race(()=>workshop(a,'upgrade',req(42),1,1,2500),()=>workshop(b,'upgrade',req(43),1,1,2500));
    assert.deepEqual(upgraded.levels,[2,1,1]);
    assert.equal(stale.error.code,'22023');
    await a.query(`update game_economy.personal_workshops_v1 set levels=array_fill(5::smallint,array[12]),accrued=0,
      collected_at=clock_timestamp()-interval '30 hours',settled_at=clock_timestamp()-interval '30 hours' where player='${player}'`);
    const [paid,repeat]=await race(()=>workshop(a,'collect',req(44)),()=>workshop(b,'collect',req(44)));
    assert.equal(paid.amount,5800);
    assert.equal(repeat.value.replayed,true);
    assert.equal(repeat.value.super_balance,'5800');
    assert.equal((await workshop(b,'collect',req(45))).amount,0);
    console.log('PASS native workshop races: rollback, old-client cutover, opening replay, stale upgrade, 5800 and collection replay');

  } finally {
    await Promise.allSettled([a?.end(),b?.end()]);
    if(ctl&&started){try{execFileSync(ctl,['-D',dir,'-w','-t','7','-m','fast','stop'],{windowsHide:true,timeout:9500,stdio:'ignore'});}catch(error){console.error('Temporary ordinary-manager PostgreSQL shutdown failed:',error.message);process.exitCode=1;}}
    else if(started)await cluster.stop();
  }
}
main().catch(error=>{console.error(error);process.exitCode=1;});
