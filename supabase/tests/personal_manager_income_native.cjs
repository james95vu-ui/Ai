const assert=require('node:assert/strict');
const fs=require('node:fs');
const os=require('node:os');
const path=require('node:path');
const {execFileSync}=require('node:child_process');
const {randomBytes,randomInt}=require('node:crypto');
const {pathToFileURL}=require('node:url');
const {prepare,player}=require('./personal_manager_income.cjs');
const {Client}=require('node:module').createRequire(require.resolve('embedded-postgres'))('pg');
const wait=ms=>new Promise(resolve=>setTimeout(resolve,ms));

async function waitForBlock(observer,waitingPid,blockerPid){
  const limit=Date.now()+6000;
  while(Date.now()<limit){
    const row=(await observer.query('select $1=any(pg_blocking_pids($2::integer)) as blocked',[blockerPid,waitingPid])).rows[0];
    if(row.blocked)return;
    await wait(40);
  }
  throw new Error(`Expected backend ${waitingPid} to block behind ${blockerPid}`);
}

async function main(){
  const {default:Postgres}=await import(pathToFileURL(require.resolve('embedded-postgres')).href);
  const directory=fs.mkdtempSync(path.join(os.tmpdir(),'manager-income-race-'));
  const port=randomInt(30000,55000);const cluster=new Postgres({databaseDir:directory,port,password:randomBytes(32).toString('hex'),
    persistent:false,postgresFlags:['-h','127.0.0.1'],initdbFlags:['--locale=C','--encoding=UTF8']});
  const ctl=process.platform==='win32'?path.join(path.dirname(require.resolve('@embedded-postgres/windows-x64')),'..','native','bin','pg_ctl.exe'):null;
  const client=()=>new Client({host:'127.0.0.1',port,user:'postgres',password:cluster.options.password,database:'postgres',connectionTimeoutMillis:2500,query_timeout:15000});
  let a,b,started=false;
  try{
    console.log('Initialising isolated PostgreSQL');
    await cluster.initialise();
    console.log('Starting temporary cluster on loopback');
    if(ctl)execFileSync(ctl,['-D',directory,'-W','-l',path.join(directory,'server.log'),'-o','-h 127.0.0.1 -p '+port,'start'],{windowsHide:true,timeout:8000,stdio:'ignore'});
    else await cluster.start();
    started=true;
    for(let attempt=0;attempt<24;attempt++){
      a=client();
      try{await a.connect();break}
      catch(error){await a.end().catch(()=>{});a=null;if(attempt===23)throw error;await wait(125)}
    }
    b=client();await b.connect();
    console.log('Two independent connections opened');
    for(const c of [a,b])await c.query("set lock_timeout='7s';set statement_timeout='12s'");
    await prepare(a);
    console.log('Migrations and RPCs loaded');
    await a.query(`set test.actor='${player}';set role authenticated;select private_build_choose_first_v1(0);reset role;
      insert into game_economy.personal_wallet_bigint_ready_players(player) values('${player}');set role service_role;
      select game_economy.migrate_personal_wallet_bigint_v1('${player}');reset role`);
    console.log('Test player and trusted bigint wallet prepared');
    await a.query(`update game_economy.personal_wallet_bigint set imported_at=clock_timestamp()-interval '2 hours' where player='${player}';
      update game_economy.personal_manager_income_state set settled_at=clock_timestamp()-interval '1 hour',remainder=0,pending_coins=0 where player='${player}';
      set test.actor='${player}';set role authenticated`);
    await b.query(`set test.actor='${player}';set role authenticated`);
    const request='40000000-0000-4000-8000-000000000021';
    const pidB=(await b.query('select pg_backend_pid() as pid')).rows[0].pid;
    await a.query('begin');
    const first=(await a.query(`select public.game_personal_manager_income_v1('${request}') as result`)).rows[0].result;
    assert.equal(first.amount,5);
    console.log('First claim is holding player locks');
    const pending=b.query(`select public.game_personal_manager_income_v1('${request}') as result`).then(result=>({result}),error=>({error}));
    const pidA=(await a.query('select pg_backend_pid() as pid')).rows[0].pid;
    await waitForBlock(a,pidB,pidA);
    console.log('Second claim observed blocked by first');
    await a.query('commit');
    const second=await pending;if(second.error)throw second.error;
    assert.equal(second.result.rows[0].result.replayed,true);
    assert.equal(String(second.result.rows[0].result.balance),'128');
    await a.query('reset role');
    assert.equal(String((await a.query(`select balance from game_economy.personal_wallet_bigint where player='${player}'`)).rows[0].balance),'128');
    assert.equal((await a.query(`select count(*)::int as n from game_economy.personal_wallet_bigint_operations where player='${player}' and source='manager'`)).rows[0].n,1);
    await a.query('reset role');
    await a.query(`set test.actor='${player}';set role authenticated`);
    const home=(await a.query("select private_build_create_v1('50000000-0000-4000-8000-000000000021','Race Home',1,24) as home")).rows[0].home;
    const order=(await a.query(`select private_build_post_v1(${home},'50000000-0000-4000-8000-000000000022',0) as id`)).rows[0].id;
    await a.query(`reset role;update game_economy.personal_manager_income_state set settled_at=clock_timestamp()-interval '1 hour',remainder=0,pending_coins=0 where player='${player}';
      set test.actor='${player}';set role authenticated`);
    await b.query('begin');
    await b.query(`select private_build_accept_v1(${order},0)`);
    const assignPid=(await b.query('select pg_backend_pid() as pid')).rows[0].pid;
    const claimPid=(await a.query('select pg_backend_pid() as pid')).rows[0].pid;
    const pendingClaim=a.query("select public.game_personal_manager_income_v1('40000000-0000-4000-8000-000000000022') as result")
      .then(result=>({result}),error=>({error}));
    await waitForBlock(b,claimPid,assignPid);
    await b.query('commit');
    const assignedClaim=await pendingClaim;if(assignedClaim.error)throw assignedClaim.error;
    assert.equal(assignedClaim.result.rows[0].result.amount,5,'free interval is settled up to the assignment boundary');
    assert.equal(String(assignedClaim.result.rows[0].result.balance),'133');
    await a.query('reset role');
    await a.query(`set test.actor='${player}';set role authenticated`);
    const busyStatus=(await a.query('select public.game_personal_manager_income_status_v1() as result')).rows[0].result;
    assert.equal(busyStatus.hourly_rate,0);assert.equal(busyStatus.specialists[0].busy,true);
    const whileBusy=(await a.query("select public.game_personal_manager_income_v1('40000000-0000-4000-8000-000000000023') as result")).rows[0].result;
    assert.equal(whileBusy.amount,0,'the assignment lock pauses subsequent income');
    await a.query('reset role');
    assert.equal(String((await a.query(`select balance from game_economy.personal_wallet_bigint where player='${player}'`)).rows[0].balance),'133');
    assert.equal((await a.query(`select count(*)::int as n from game_economy.personal_wallet_bigint_operations where player='${player}' and source='manager'`)).rows[0].n,2);
    console.log('PASS same-nonce claims serialize to one credit; assignment race settles before start and pauses income after');
  }finally{
    await Promise.allSettled([a?.end(),b?.end()]);
    let stopped=!started;
    if(ctl&&started){try{execFileSync(ctl,['-D',directory,'-w','-t','6','-m','fast','stop'],{windowsHide:true,timeout:8500,stdio:'ignore'});stopped=true}
      catch(error){console.error('Temporary PostgreSQL shutdown warning:',error.message);process.exitCode=1}}
    else if(started){try{await cluster.stop();stopped=true}catch(error){console.error('Temporary PostgreSQL shutdown warning:',error.message);process.exitCode=1}}
    if(stopped){try{fs.rmSync(directory,{recursive:true,force:true})}catch(error){console.error('Temporary PostgreSQL cleanup warning:',error.message);process.exitCode=1}}
    else console.error('Temporary PostgreSQL directory preserved for safe manual cleanup:',directory);
  }
}
main().catch(error=>{console.error(error);process.exitCode=1});
