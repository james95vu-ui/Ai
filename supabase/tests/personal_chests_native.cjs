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
const migration=name=>fs.readFileSync(path.join(__dirname,'../migrations',name),'utf8');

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
  const directory=fs.mkdtempSync(path.join(os.tmpdir(),'personal-chest-race-'));
  const port=randomInt(30000,55000);const cluster=new Postgres({databaseDir:directory,port,password:randomBytes(32).toString('hex'),
    persistent:false,postgresFlags:['-h','127.0.0.1'],initdbFlags:['--locale=C','--encoding=UTF8']});
  const ctl=process.platform==='win32'?path.join(path.dirname(require.resolve('@embedded-postgres/windows-x64')),'..','native','bin','pg_ctl.exe'):null;
  const client=()=>new Client({host:'127.0.0.1',port,user:'postgres',password:cluster.options.password,database:'postgres',connectionTimeoutMillis:2500,query_timeout:15000});
  let a,b,started=false;
  try{
    console.log('Initialising isolated PostgreSQL');await cluster.initialise();
    console.log('Starting temporary cluster on loopback');
    if(ctl)execFileSync(ctl,['-D',directory,'-W','-l',path.join(directory,'server.log'),'-o','-h 127.0.0.1 -p '+port,'start'],{windowsHide:true,timeout:8000,stdio:'ignore'});
    else await cluster.start();
    started=true;
    for(let attempt=0;attempt<24;attempt++){
      a=client();try{await a.connect();break}catch(error){await a.end().catch(()=>{});a=null;if(attempt===23)throw error;await wait(125)}
    }
    b=client();await b.connect();
    for(const c of [a,b])await c.query("set lock_timeout='7s';set statement_timeout='12s'");
    const {exec}=await prepare(a);
    await exec(`create function tycoon.actor() returns uuid language sql stable as $$select nullif(current_setting('test.actor',true),'')::uuid$$;
      ${migration('../../vozrozhdenie-chr-android/supabase/migrations/031_server_chests.sql')}
      ${migration('../../vozrozhdenie-chr-android/supabase/migrations/032_server_chest_status_default.sql')}
      ${migration('20261219000000_personal_wallet_chests.sql')}
      insert into game_economy.personal_wallet_bigint_ready_players(player) values('${player}');set role service_role;
      select game_economy.migrate_personal_wallet_bigint_v1('${player}');reset role;
      set test.actor='${player}';set role authenticated`);
    await b.query(`set test.actor='${player}';set role authenticated`);
    console.log('Migrations loaded; two independent RPC clients opened');

    const request='70000000-0000-4000-8000-000000000001';
    const pidB=(await b.query('select pg_backend_pid() as pid')).rows[0].pid;
    await a.query('begin');
    const first=(await a.query(`select public.game_personal_open_chest_v1('${request}') as result`)).rows[0].result;
    assert.equal(first.opened,true);assert.equal(first.replayed,false);
    const pidA=(await a.query('select pg_backend_pid() as pid')).rows[0].pid;
    const duplicate=b.query(`select public.game_personal_open_chest_v1('${request}') as result`).then(result=>({result}),error=>({error}));
    await waitForBlock(a,pidB,pidA);
    console.log('Duplicate request blocked on the first chest-row lock');
    await a.query('commit');
    const replay=await duplicate;if(replay.error)throw replay.error;
    assert.equal(replay.result.rows[0].result.replayed,true);
    assert.equal(replay.result.rows[0].result.reward_coins,first.reward_coins);
    assert.equal(replay.result.rows[0].result.wallet_balance,first.wallet_balance);
    await a.query('reset role');
    assert.equal(String((await a.query(`select balance from game_economy.personal_wallet_bigint where player='${player}'`)).rows[0].balance),
      String(123+first.reward_coins));
    assert.equal((await a.query(`select count(*)::int as n from game_economy.personal_wallet_bigint_operations
      where player='${player}' and source='gameplay'`)).rows[0].n,1);
    assert.equal((await a.query(`select total_opened from public.game_player_chests where player='${player}'`)).rows[0].total_opened,1);

    // Force an available window, then prove an old client waits at the wallet fence
    // and rolls back its chest mutation instead of bypassing the bigint ledger.
    await a.query(`update public.game_player_chests set next_open_at=clock_timestamp()-interval '1 second' where player='${player}';
      set test.actor='${player}';set role authenticated`);
    const oldPid=(await b.query('select pg_backend_pid() as pid')).rows[0].pid;
    await a.query('begin');
    await a.query('select pg_advisory_xact_lock(hashtextextended($1::text,239857))',[player]);
    const holderPid=(await a.query('select pg_backend_pid() as pid')).rows[0].pid;
    const oldOpen=b.query('select * from public.game_open_chest()').then(result=>({result}),error=>({error}));
    await waitForBlock(a,oldPid,holderPid);
    console.log('Legacy open observed blocked at the per-player bigint fence');
    await a.query('commit');
    const fenced=await oldOpen;assert(fenced.error);assert.equal(fenced.error.code,'55000');
    await a.query('reset role');
    assert.equal((await a.query(`select total_opened from public.game_player_chests where player='${player}'`)).rows[0].total_opened,1,
      'the failed legacy transaction rolls back its cooldown and count');
    assert.equal((await a.query(`select count(*)::int as n from game_economy.personal_chest_requests where player='${player}'`)).rows[0].n,1);
    await a.query(`update public.game_player_chests set next_open_at=clock_timestamp()-interval '1 second' where player='${player}';
      set test.actor='${player}';set role authenticated`);
    const second=(await a.query("select public.game_personal_open_chest_v1('70000000-0000-4000-8000-000000000002') as result")).rows[0].result;
    assert.equal(second.opened,true);assert.equal(second.total_opened,2);
    await a.query('reset role');
    assert.equal((await a.query(`select count(*)::int as n from game_economy.personal_wallet_bigint_operations
      where player='${player}' and source='gameplay'`)).rows[0].n,2);
    console.log('PASS same-nonce race credits once; legacy transition is fenced atomically without deadlock or lost cooldown');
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
