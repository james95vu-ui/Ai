const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const {PGlite}=require('@electric-sql/pglite');

const player='00000000-0000-4000-8000-000000000021';
const migration=name=>fs.readFileSync(path.join(__dirname,'../migrations',name),'utf8');
const construction=()=>fs.readFileSync(path.join(__dirname,'../migrations/20261214000000_private_construction.sql'),'utf8');

async function prepare(db){
  const exec=sql=>db.exec?db.exec(sql):db.query(sql);
  await exec(`create role anon;create role authenticated;create role service_role;
    create schema auth;create schema tycoon;
    create table auth.users(id uuid primary key);
    create function auth.uid() returns uuid language sql stable as $$select nullif(current_setting('test.actor',true),'')::uuid$$;
    create function auth.jwt() returns jsonb language sql stable as $$select '{"app_metadata":{"provider":"google"}}'::jsonb$$;
    create table public.cities(id text primary key,display_name text);
    create table public.city_members(user_id uuid,city text);
    create function public.game_assert_gameplay_allowed() returns void language sql as $$select$$;
    create table tycoon.wallets(player uuid primary key references auth.users(id),coins integer not null default 0 check(coins>=0),materials integer not null default 0);
    insert into auth.users values('${player}');insert into public.cities values('income-city','Income City');
    insert into public.city_members values('${player}','Income City');insert into tycoon.wallets(player,coins) values('${player}',123);`);
  await exec(construction());
  await exec(migration('20261215000000_personal_wallet_read.sql'));
  await exec(migration('20261216000000_personal_wallet_bigint.sql'));
  await exec(migration('20261218000000_personal_manager_income.sql'));
  return {exec,query:(sql,args)=>db.query(sql,args)};
}

async function pglite(){
  const db=new PGlite();
  try{
    const {exec,query}=await prepare(db);
    const actor=()=>exec(`set test.actor='${player}';set role authenticated`);
    const scalar=async sql=>Object.values((await query(sql)).rows[0])[0];
    const claim=id=>scalar(`select public.game_personal_manager_income_v1('${id}')`);
    const rates=[];for(const level of [1,2,10,11])rates.push(Number(await scalar(`select game_economy.personal_manager_rate_v1(${level})`)));
    assert.deepEqual(rates,[5,10,50,55]);
    await actor();
    const home=await scalar("select public.private_build_create_v1('10000000-0000-4000-8000-000000000021','Income Home',1,24)");
    await scalar('select public.private_build_choose_first_v1(0)');
    await exec(`reset role;insert into game_economy.personal_wallet_bigint_ready_players(player) values('${player}');set role service_role`);
    await query(`select game_economy.migrate_personal_wallet_bigint_v1('${player}')`);
    await exec('reset role');
    const importedAt=(await scalar(`select imported_at from game_economy.personal_wallet_bigint where player='${player}'`)).toISOString();
    await actor();
    const initialStatus=await scalar('select public.game_personal_manager_income_status_v1()');
    assert.equal(initialStatus.enabled,true);assert.equal(initialStatus.balance,123);
    assert.equal(initialStatus.hourly_rate,5);assert.equal(initialStatus.claimable,0);
    assert.equal(initialStatus.specialists[0].busy,false);
    await exec(`reset role;update game_economy.personal_manager_income_state set settled_at='${importedAt}'::timestamptz-interval '1 hour' where player='${player}'`);
    await actor();
    const preexisting=await claim('20000000-0000-4000-8000-000000000021');
    assert.equal(preexisting.amount,0,'no pay before trusted bigint import');

    await exec(`reset role;update game_economy.personal_wallet_bigint set imported_at=clock_timestamp()-interval '2 hours' where player='${player}';
      update game_economy.personal_manager_income_state set settled_at=clock_timestamp()-interval '1 hour',remainder=0,pending_coins=0 where player='${player}';set role authenticated`);
    const first=await claim('20000000-0000-4000-8000-000000000022');
    assert.equal(first.amount,5,'level one matches Godot Economy.manager_rate(1) per hour');
    const balanceAfterFirst=first.balance;
    await exec(`reset role;update game_economy.personal_manager_income_state set settled_at=clock_timestamp()-interval '1 hour' where player='${player}';set role authenticated`);
    const replay=await claim('20000000-0000-4000-8000-000000000022');
    assert.equal(replay.replayed,true);assert.equal(replay.balance,balanceAfterFirst);
    const next=await claim('20000000-0000-4000-8000-000000000023');
    assert.equal(next.amount,5,'a distinct claim settles the later free interval');

    const post=await scalar(`select public.private_build_post_v1(${home},'30000000-0000-4000-8000-000000000021',0)`);
    await exec(`reset role;update game_economy.personal_manager_income_state set settled_at=clock_timestamp()-interval '1 hour',remainder=0,pending_coins=0 where player='${player}';set role authenticated`);
    await scalar(`select public.private_build_accept_v1(${post},0)`);
    const beforeBusyClaim=await claim('20000000-0000-4000-8000-000000000024');
    assert.equal(beforeBusyClaim.amount,5,'income up to the exact assignment time is retained');
    await exec(`reset role;update game_economy.personal_manager_income_state set settled_at=clock_timestamp()-interval '2 hours',remainder=0,pending_coins=0 where player='${player}';set role authenticated`);
    const busyClaim=await claim('20000000-0000-4000-8000-000000000025');
    assert.equal(busyClaim.amount,0,'active assignments pause income');
    const busyStatus=await scalar('select public.game_personal_manager_income_status_v1()');
    assert.equal(busyStatus.hourly_rate,0);assert.equal(busyStatus.specialists[0].busy,true);
    await scalar(`select public.private_build_work_v1(${post},0,true,false)`);
    const afterCancel=await claim('20000000-0000-4000-8000-000000000026');
    assert.equal(afterCancel.amount,0,'cancellation resumes from now, without pay for busy time');
    await exec(`reset role;update game_economy.personal_manager_income_state set settled_at=clock_timestamp()-interval '1 hour' where player='${player}';set role authenticated`);
    assert.equal((await claim('20000000-0000-4000-8000-000000000027')).amount,5,'free income resumes after cancellation');

    const finishOrder=await scalar(`select public.private_build_post_v1(${home},'30000000-0000-4000-8000-000000000022',0)`);
    await scalar(`select public.private_build_accept_v1(${finishOrder},0)`);
    await exec(`reset role;update game_economy.personal_manager_income_state set settled_at=clock_timestamp()-interval '1 hour',remainder=0,pending_coins=0 where player='${player}';
      update tycoon.private_build_orders set last_beat=clock_timestamp()-interval '10000 seconds' where id=${finishOrder};set role authenticated`);
    const completed=await scalar(`select public.private_build_work_v1(${finishOrder},1,false,false)`);
    assert.equal(completed.status,'finished');
    assert.equal((await claim('20000000-0000-4000-8000-000000000028')).amount,0,'completion resumes at finish time without busy pay');
    await exec(`reset role;update game_economy.personal_manager_income_state set settled_at=clock_timestamp()-interval '1 hour',remainder=0,pending_coins=0 where player='${player}';
      update tycoon.private_build_specialists set level=2 where player='${player}' and specialist=0;set role authenticated`);
    const oldLevel=await claim('20000000-0000-4000-8000-000000000029');
    assert.equal(oldLevel.amount,5,'upgrade settles the preceding interval at the old level');
    await exec(`reset role;update game_economy.personal_manager_income_state set settled_at=clock_timestamp()-interval '1 hour',remainder=0 where player='${player}';set role authenticated`);
    const newLevel=await claim('20000000-0000-4000-8000-000000000030');
    assert.equal(newLevel.amount,10,'only the new interval uses level two rate');
    await exec('reset role');
    assert.equal(await scalar(`select balance from game_economy.personal_wallet_bigint where player='${player}'`),123+5+5+5+5+5+10);
    assert.equal(await scalar(`select count(*)::int from game_economy.personal_wallet_bigint_operations where player='${player}' and source='manager'`),6);
    console.log('PASS manager rate formula, import boundary, free/busy/released intervals, level change and idempotent claims');
  }finally{await db.close()}
}

if(require.main===module)pglite().catch(error=>{console.error(error);process.exitCode=1});
module.exports={prepare,player};
