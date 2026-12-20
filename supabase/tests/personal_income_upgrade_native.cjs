const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { randomBytes, randomInt } = require('node:crypto');
const { pathToFileURL } = require('node:url');
const { Client } = require('node:module').createRequire(require.resolve('embedded-postgres'))('pg');
const bigintMigration = fs.readFileSync(path.join(__dirname, '../migrations/20261216000000_personal_wallet_bigint.sql'), 'utf8');
const incomeMigration = fs.readFileSync(path.join(__dirname, '../migrations/20270103000000_personal_income_upgrade.sql'), 'utf8');
const player = '00000000-0000-4000-8000-000000000093';
const purchaseRequest = '10000000-0000-4000-8000-000000000031';
const settleRequest = '10000000-0000-4000-8000-000000000032';
const wait = ms => new Promise(resolve=>setTimeout(resolve,ms));

async function waitForBlock(observer,waiterPid,blockerPid) {
  const until=Date.now()+7000;
  while(Date.now()<until) {
    if((await observer.query('select $1=any(pg_blocking_pids($2::integer)) blocked',[blockerPid,waiterPid])).rows[0].blocked)return;
    await wait(40);
  }
  throw new Error(`Expected connection ${waiterPid} to wait on ${blockerPid}`);
}

async function main() {
  const {default:Postgres}=await import(pathToFileURL(require.resolve('embedded-postgres')).href);
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'personal-income-upgrade-race-'));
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
    for(let i=0;i<20;i++){a=client();try{await a.connect();break;}catch(error){await a.end().catch(()=>{});a=null;if(i===19)throw error;await wait(150);}}
    b=client();await b.connect();
    for(const connection of [a,b])await connection.query("set lock_timeout='8s';set statement_timeout='12s'");
    await a.query(`create role anon;create role authenticated;create role service_role;
      create schema auth;create schema tycoon;create schema game_economy;
      create table auth.users(id uuid primary key);insert into auth.users values('${player}');
      create function auth.uid() returns uuid language sql stable as $$select current_setting('test.actor')::uuid$$;
      create function auth.jwt() returns jsonb language sql stable as $$select '{"app_metadata":{"provider":"google"}}'::jsonb$$;
      create function public.game_assert_gameplay_allowed() returns void language plpgsql as $$begin return;end$$;
      create table tycoon.wallets(player uuid primary key references auth.users(id),coins integer not null default 0,materials integer not null default 0);
      insert into tycoon.wallets values('${player}',5000000,0);`);
    await a.query(bigintMigration);
    await a.query(`insert into game_economy.personal_wallet_bigint_ready_players(player) values('${player}');set role service_role;
      select game_economy.migrate_personal_wallet_bigint_v1('${player}');reset role;
      update game_economy.personal_wallet_bigint_rollout set enabled=true,legacy_writers_fenced=true;`);
    await a.query(incomeMigration);
    await a.query(fs.readFileSync(path.join(__dirname,'../migrations/20270119000000_personal_development_income.sql'),'utf8'));
    await a.query(`insert into game_economy.personal_income_upgrade_state_v1(player,level,last_settled_at)
      values('${player}',1,clock_timestamp()-interval '1 hour')`);

    await a.query('begin');
    await a.query(`set test.actor='${player}';set role authenticated`);
    const bought=(await a.query(`select public.game_personal_income_upgrade_action_v1('purchase','${purchaseRequest}') result`)).rows[0].result;
    assert.equal(bought.level,2);assert.equal(bought.charged,4032);assert.ok(bought.claimable>=3600&&bought.claimable<=3601);
    const pidA=(await a.query('select pg_backend_pid() pid')).rows[0].pid;
    await b.query(`set test.actor='${player}';set role authenticated`);
    const pidB=(await b.query('select pg_backend_pid() pid')).rows[0].pid;
    const pending=b.query(`select public.game_personal_income_upgrade_action_v1('settle','${settleRequest}') result`).then(result=>({result}),error=>({error}));
    await waitForBlock(a,pidB,pidA);
    await a.query('commit');
    const outcome=await pending;if(outcome.error)throw outcome.error;
    const claimed=outcome.result.rows[0].result;
    assert.equal(claimed.level,2);
    assert.ok(claimed.credited>=3600&&claimed.credited<=3700,'settlement includes pre-purchase income and bounded wait after purchase');
    const balance=BigInt(claimed.balance);
    await a.query('reset role');
    const replay=(await a.query(`select public.game_personal_income_upgrade_action_v1('settle','${settleRequest}') result`)).rows[0].result;
    assert.equal(replay.replayed,true);assert.equal(replay.credited,claimed.credited);assert.equal(BigInt(replay.balance),balance);
    const final=(await a.query(`select balance::text,(select count(*)::int from game_economy.personal_wallet_bigint_operations where player='${player}' and operation_kind='debit' and source='gameplay') debits,
      (select count(*)::int from game_economy.personal_wallet_bigint_operations where player='${player}' and operation_kind='credit' and source='gameplay') credits,
      (select level::int from game_economy.personal_income_upgrade_state_v1 where player='${player}') level,
      (select pending_coins::text from game_economy.personal_income_upgrade_state_v1 where player='${player}') pending
      from game_economy.personal_wallet_bigint where player='${player}'`)).rows[0];
    assert.deepEqual(final,{balance:balance.toString(),debits:1,credits:1,level:2,pending:'0'});
    console.log('PASS two-session passive-income race: PostgreSQL observed advisory-lock wait; purchase settled old-level income before price debit; concurrent settle credited once and nonce replay stayed idempotent');
    const action=(conn,kind,id)=>conn.query('select public.game_personal_income_upgrade_action_v1($1,$2) result',
      [kind,'10000000-0000-4000-8000-0000000000'+id]).then(r=>r.rows[0].result);
    await a.query(`update game_economy.personal_income_upgrade_state_v1
      set last_settled_at=clock_timestamp()-interval '1 hour',fractional_numerator=0 where player='${player}'`);
    await a.query('set role authenticated;begin');
    const first=await action(a,'dev:0:0:'+player,41);
    assert.equal(first.charged,320000);
    const concurrent=action(b,'settle',42);
    await waitForBlock(a,pidB,pidA);
    await a.query('commit');
    const paid=await concurrent;
    assert.ok(paid.credited>=7200 && paid.credited<7300);
    assert.equal(paid.balance,Number(balance)-320000+paid.credited);
    assert.equal((await action(a,'settle',42)).balance,paid.balance);
    await a.query('begin');
    const second=await action(a,'dev:1:0:'+player,43);
    const stale=assert.rejects(action(b,'dev:1:0:'+player,44),e=>e.code==='22023');
    await waitForBlock(a,pidB,pidA);
    await a.query('commit');
    await stale;
    const after=await action(b,'dev:1:0:'+player,43);
    assert.equal(after.balance,second.balance);
    assert.deepEqual(after.development.levels,[1,1,0,0]);
    console.log('PASS concurrent development vs settlement and same-level purchase race');
  } finally {
    await Promise.allSettled([a?.end(),b?.end()]);
    if(ctl&&started){try{execFileSync(ctl,['-D',dir,'-w','-t','7','-m','fast','stop'],{windowsHide:true,timeout:9500,stdio:'ignore'});}catch(error){console.error('Temporary passive-income PostgreSQL shutdown failed:',error.message);process.exitCode=1;}}
    else if(started)await cluster.stop();
  }
}
main().catch(error=>{console.error(error);process.exitCode=1;});
