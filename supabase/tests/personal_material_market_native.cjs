const assert=require('node:assert/strict');
const fs=require('node:fs');
const os=require('node:os');
const path=require('node:path');
const {execFileSync}=require('node:child_process');
const {randomBytes,randomInt}=require('node:crypto');
const {pathToFileURL}=require('node:url');
const {Client}=require('node:module').createRequire(require.resolve('embedded-postgres'))('pg');
const giftMigration=fs.readFileSync(path.join(__dirname,'../migrations/20261231000000_personal_wallet_gifts.sql'),'utf8');
const marketMigration=fs.readFileSync(path.join(__dirname,'../migrations/20270104000000_personal_material_market.sql'),'utf8');
const A='00000000-0000-4000-8000-000000000001';
const B='00000000-0000-4000-8000-000000000002';
const offer='20000000-0000-4000-8000-000000000001';
const acceptRequest='30000000-0000-4000-8000-000000000001';
const cancelRequest='30000000-0000-4000-8000-000000000002';
const delay=ms=>new Promise(resolve=>setTimeout(resolve,ms));

async function waitForBlock(observer,waiterPid,blockerPid){
  const until=Date.now()+6000;
  while(Date.now()<until){
    if((await observer.query('select $1=any(pg_blocking_pids($2::integer)) blocked',[blockerPid,waiterPid])).rows[0].blocked)return;
    await delay(40);
  }
  throw new Error(`Expected session ${waiterPid} to wait for ${blockerPid}`);
}

async function main(){
  const {default:Postgres}=await import(pathToFileURL(require.resolve('embedded-postgres')).href);
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'personal-material-market-race-'));
  const port=randomInt(30000,55000);
  const cluster=new Postgres({databaseDir:dir,port,password:randomBytes(32).toString('hex'),persistent:false,postgresFlags:['-h','127.0.0.1'],initdbFlags:['--locale=C','--encoding=UTF8']});
  const ctl=process.platform==='win32'?path.join(path.dirname(require.resolve('@embedded-postgres/windows-x64')),'..','native','bin','pg_ctl.exe'):null;
  let first,second,started=false;
  const client=()=>new Client({host:'127.0.0.1',port,user:'postgres',password:cluster.options.password,database:'postgres',connectionTimeoutMillis:2500,query_timeout:15000});
  try{
    await cluster.initialise();
    if(ctl)execFileSync(ctl,['-D',dir,'-W','-l',path.join(dir,'server.log'),'-o',`-h 127.0.0.1 -p ${port}`,'start'],{windowsHide:true,timeout:9000,stdio:'ignore'});
    else await cluster.start();
    started=true;
    console.log('material market native test: isolated PostgreSQL started');
    for(let attempt=0;attempt<20;attempt++){
      first=client();
      try{await first.connect();break;}
      catch(error){await first.end().catch(()=>{});first=null;if(attempt===19)throw error;await delay(150);}
    }
    for(let attempt=0;attempt<20;attempt++){
      second=client();
      try{await second.connect();break;}
      catch(error){await second.end().catch(()=>{});second=null;if(attempt===19)throw error;await delay(150);}
    }
    console.log('material market native test: both database sessions connected');
    for(const c of [first,second])await c.query("set lock_timeout='8s';set statement_timeout='12s'");
    await first.query(`create role anon;create role authenticated;create role service_role;create schema auth;create schema tycoon;create schema game_economy;
      create table auth.users(id uuid primary key);create function auth.uid() returns uuid language sql stable as $$select current_setting('test.actor')::uuid$$;
      create function auth.jwt() returns jsonb language sql stable as $$select '{"app_metadata":{"provider":"google"}}'::jsonb$$;
      create function public.game_assert_gameplay_allowed() returns void language plpgsql as $$begin return;end$$;
      create table tycoon.wallets(player uuid primary key,coins integer not null default 0);
      create function tycoon.tax_basis(amount integer) returns integer language sql immutable strict as $$select least(amount,200)*5+greatest(0,least(amount-200,500))*12+greatest(0,amount-700)*25$$;
      insert into auth.users values('${A}'),('${B}');
      create table game_economy.personal_wallet_bigint_rollout(singleton boolean primary key,enabled boolean not null);insert into game_economy.personal_wallet_bigint_rollout values(true,true);
      create table game_economy.personal_wallet_bigint_ready_players(player uuid primary key references auth.users(id));insert into game_economy.personal_wallet_bigint_ready_players values('${A}'),('${B}');
      create table game_economy.personal_wallet_bigint(player uuid primary key references auth.users(id),balance bigint not null,imported_legacy_coins integer not null);
      insert into game_economy.personal_wallet_bigint values('${A}',1000,1000),('${B}',1000,1000);
      create table game_economy.personal_wallet_bigint_operations(id bigint generated always as identity primary key,player uuid not null,operation_key uuid not null,
        operation_kind text not null check(operation_kind in('opening_snapshot','credit','debit')),amount bigint not null,balance_after bigint not null,
        source text not null check(source in('legacy_server_wallet','confirmed_tap','manager','gameplay') or source like 'specialist:%'),base_amount bigint,
        reward_rank_index smallint,reward_multiplier smallint,reward_category text,unique(player,operation_key),
        check(reward_rank_index is null or reward_rank_index between 0 and 10),check(reward_multiplier is null or reward_multiplier between 1 and 11),
        check(base_amount is null or amount=base_amount*coalesce(reward_multiplier,1)));
      create table game_economy.personal_wallet_reward_rank(player uuid primary key,attained_rank_index smallint not null,updated_at timestamptz default now());
      create function game_economy.personal_reward_rank_for_balance_v1(bigint) returns smallint language sql immutable as $$select 0::smallint$$;
      create function game_economy.personal_wallet_reward_rank_sync_v1() returns trigger language plpgsql as $$begin
        insert into game_economy.personal_wallet_reward_rank values(new.player,0,now()) on conflict(player) do nothing;return new;end$$;
      create trigger personal_wallet_reward_rank_sync_v1 after insert or update of balance on game_economy.personal_wallet_bigint for each row execute function game_economy.personal_wallet_reward_rank_sync_v1();
      insert into game_economy.personal_wallet_reward_rank values('${A}',0,now()),('${B}',0,now());`);
    await first.query(giftMigration);
    console.log('material market native test: gift base applied');
    await first.query(`create function game_economy.apply_personal_wallet_bigint_v1(p_player uuid,p_request uuid,p_kind text,p_amount bigint,p_source text)
      returns jsonb language plpgsql security definer as $$declare prior game_economy.personal_wallet_bigint_operations%rowtype; old_balance bigint; next_balance bigint;
      begin perform pg_advisory_xact_lock(hashtextextended(p_player::text,239857));select * into prior from game_economy.personal_wallet_bigint_operations where player=p_player and operation_key=p_request;
      if found then if prior.operation_kind<>p_kind or prior.amount<>p_amount or prior.source<>p_source then raise exception 'nonce conflict' using errcode='22023';end if;return jsonb_build_object('replayed',true,'balance',prior.balance_after);end if;
      select balance into old_balance from game_economy.personal_wallet_bigint where player=p_player for update;
      next_balance:=case when p_kind='debit' then old_balance-p_amount else old_balance+p_amount end;
      if next_balance<0 then raise exception 'insufficient' using errcode='23514';end if;
      update game_economy.personal_wallet_bigint set balance=next_balance where player=p_player;
      insert into game_economy.personal_wallet_bigint_operations(player,operation_key,operation_kind,amount,balance_after,source,base_amount)
      values(p_player,p_request,p_kind,p_amount,next_balance,p_source,p_amount);return jsonb_build_object('balance',next_balance);end$$;`);
    await first.query(marketMigration);
    console.log('material market native test: market migration applied');
    await first.query(`insert into game_economy.personal_material_offers_v1(id,buyer,seller,material_quantity,gross_amount)
      values('${offer}','${A}','${B}',2,200);
      insert into game_economy.personal_material_inventory_v1(player,quantity) values('${A}',0),('${B}',5);
      insert into game_economy.personal_wallet_gift_daily_v1(player,utc_day) values('${A}',(now() at time zone 'UTC')::date),('${B}',(now() at time zone 'UTC')::date);`);
    await first.query('begin');
    await first.query(`set test.actor='${B}';set role authenticated`);
    const accepted=await first.query(`select public.game_personal_material_market_action_v1('accept','${acceptRequest}','${offer}',null,null) result`);
    assert.equal(accepted.rows[0].result.fee,10);
    const blocker=(await first.query('select pg_backend_pid() pid')).rows[0].pid;
    await second.query(`set test.actor='${A}';set role authenticated`);
    const waiter=(await second.query('select pg_backend_pid() pid')).rows[0].pid;
    const cancel=second.query(`select public.game_personal_material_market_action_v1('cancel','${cancelRequest}','${offer}',null,null) result`).then(result=>({result}),error=>({error}));
    await waitForBlock(first,waiter,blocker);
    console.log('material market native test: cancellation waited on the same sorted player locks as acceptance');
    await first.query('commit');
    const cancelled=await cancel;
    assert.ok(cancelled.error,'cancel must not overwrite a committed acceptance');
    assert.equal(cancelled.error.code,'55000');
    await first.query('reset role');
    const check=await first.query(`select
      (select state from game_economy.personal_material_offers_v1 where id='${offer}') state,
      (select balance from game_economy.personal_wallet_bigint where player='${A}') buyer_balance,
      (select balance from game_economy.personal_wallet_bigint where player='${B}') seller_balance,
      (select quantity from game_economy.personal_material_inventory_v1 where player='${A}') buyer_materials,
      (select quantity from game_economy.personal_material_inventory_v1 where player='${B}') seller_materials,
      (select count(*) from game_economy.personal_material_fees_v1 where offer_id='${offer}') fees,
      (select count(*) from game_economy.personal_material_requests_v1 where action='accept') accepted_receipts`);
    assert.deepEqual(Object.values(check.rows[0]).map(String),['accepted','800','1190','2','3','1','1']);
    console.log('PASS two-session material race: one acceptance, cancel observes terminal offer, balances/materials and fee reconcile');
  }finally{
    await Promise.allSettled([first?.end(),second?.end()]);
    if(ctl&&started){try{execFileSync(ctl,['-D',dir,'-w','-t','7','-m','fast','stop'],{windowsHide:true,timeout:9500,stdio:'ignore'});}catch(error){console.error('Temporary material market PostgreSQL shutdown failed:',error.message);process.exitCode=1;}}
    else if(started)await cluster.stop();
  }
}
main().catch(error=>{console.error('material market native test failed:',error);process.exitCode=1;});
