const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { randomBytes, randomInt } = require('node:crypto');
const { pathToFileURL } = require('node:url');
const { Client } = require('node:module').createRequire(require.resolve('embedded-postgres'))('pg');
const { run, fresh } = require('./personal_wallet_migration_chain.cjs');

const wait = ms => new Promise(resolve => setTimeout(resolve, ms));
const nonce = n => '00000000-1000-4000-8000-' + String(n).padStart(12, '0');

async function main() {
  const { default: Postgres } = await import(pathToFileURL(require.resolve('embedded-postgres')).href);
  const dir = fs.mkdtempSync(path.join(os.tmpdir(),'city-coin-exchange-race-'));
  const port = randomInt(30000,55000);
  const password=randomBytes(32).toString('hex');
  const db = new Postgres({databaseDir:dir,port,password,persistent:true,postgresFlags:['-h','127.0.0.1'],
    initdbFlags:['--locale=C','--encoding=UTF8']});
  const ctl = process.platform==='win32' ? path.join(path.dirname(require.resolve('@embedded-postgres/windows-x64')),'..','native','bin','pg_ctl.exe') : null;
  let a,b,started=false;
  const connection=()=>new Client({host:'127.0.0.1',port,user:'postgres',password,database:'postgres',connectionTimeoutMillis:3000,query_timeout:15000});
  const value=async (conn,sql,p)=>Object.values((await conn.query(sql,p)).rows[0])[0];
  const exchange=(conn,units,key)=>value(conn,'select public.game_city_coin_exchange_v1($1,1000,$2)',[units,nonce(key)]);
  try {
    await db.initialise();
    if(ctl) execFileSync(ctl,['-D',dir,'-W','-l',path.join(dir,'server.log'),'-o','-h 127.0.0.1 -p '+port,'start'],{windowsHide:true,timeout:9000,stdio:'ignore'});
    else await db.start();
    started=true;
    for(let i=0;i<20;i++) {
      a=connection();
      try { await a.connect(); break; }
      catch(e) { await a.end().catch(()=>{}); a=null; if(i===19) throw e; await wait(150); }
    }
    b=connection(); await b.connect();
    await run({exec:sql=>a.query(sql),query:(sql,args)=>a.query(sql,args)});
    await a.query('update game_economy.personal_wallet_bigint_rollout set enabled=true');
    await a.query('update game_economy.city_coin_exchange_receipts_v1 set utc_day=utc_day-1');
    await a.query("select game_economy.apply_personal_wallet_bigint_v1($1,$2,'credit',2000000,'gameplay')",[fresh,nonce(91)]);
    const funded=BigInt(await value(a,'select balance::text from game_economy.personal_wallet_bigint where player=$1',[fresh]));
    for (const conn of [a,b]) {
      await conn.query("set lock_timeout='8s'; set statement_timeout='12s'; set test.actor='"+fresh+"'; set role authenticated");
    }
    const pidA=await value(a,'select pg_backend_pid()');
    const pidB=await value(b,'select pg_backend_pid()');
    async function race(units, ids) {
      await a.query('begin');
      const first=await exchange(a,units,ids[0]);
      const pending=exchange(b,units,ids[1]).then(data=>({data}),error=>({error}));
      const until=Date.now()+5000;
      let blocked=false;
      while(Date.now()<until) {
        blocked=await value(a,'select $1=any(pg_blocking_pids($2::integer))',[pidA,pidB]);
        if(blocked) break;
        await wait(35);
      }
      await a.query('commit');
      const second=await pending;
      if(second.error) throw second.error;
      assert.equal(blocked,true,'second request must wait for player lock');
      return [first,second.data];
    }
    let [first,second]=await race(750,[100,100]);
    assert.deepEqual([first.ok,second.ok,second.replayed],[true,true,true]);
    [first,second]=await race(250,[101,102]);
    assert.deepEqual([first.ok,second.ok,second.error],[true,false,'daily_limit']);
    const result=await value(a,'select public.game_city_coin_exchange_status_v1()');
    assert.deepEqual([result.city_balance,result.personal_balance,result.remaining],['2000',String(funded-1000000n),0]);
    console.log('PASS native city exchange: two sessions, shared nonce charged once, daily ceiling enforced under contention');
  } finally {
    await Promise.allSettled([a?.end(),b?.end()]);
    if(ctl&&started) execFileSync(ctl,['-D',dir,'-w','-t','7','-m','fast','stop'],{windowsHide:true,timeout:9500,stdio:'ignore'});
    else if(started) await db.stop();
  }
}
main().catch(e=>{console.error(e);process.exitCode=1;});
