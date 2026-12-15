const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { execFileSync } = require('node:child_process');
const { randomBytes, randomInt } = require('node:crypto');
const { pathToFileURL } = require('node:url');
const { Client } = require('node:module').createRequire(require.resolve('embedded-postgres'))('pg');

const repo = path.resolve(__dirname, '..', '..');
const legacyMigrations = path.join(repo, 'vozrozhdenie-chr-android', 'supabase', 'migrations');
const localMigrations = path.join(repo, 'supabase', 'migrations');
const readSql = file => fs.readFileSync(file, 'utf8');
const delay = ms => new Promise(resolve => setTimeout(resolve, ms));
const towerPoint = (shard, elapsedMs) => {
  const t = Math.max(0,Math.min(1,(elapsedMs-shard.spawn_after_ms)/shard.duration_ms));
  const u=1-t;
  return {x:shard.start_x*u*u+2*shard.control_x*u*t+shard.target_x*t*t,
    y:shard.start_y*u*u+2*shard.control_y*u*t+shard.target_y*t*t};
};
const players = {
  tapFirst: '00000000-0000-4000-8000-000000000011',
  migrationFirst: '00000000-0000-4000-8000-000000000012'
};
async function waitForBlock(observer, waitingPid, blockerPid) {
  const until = Date.now() + 6000;
  while (Date.now() < until) {
    const row = (await observer.query('select $1 = any(pg_blocking_pids($2::integer)) as blocked',[blockerPid,waitingPid])).rows[0];
    if (row.blocked) return;
    await delay(40);
  }
  throw new Error(`Expected tap backend ${waitingPid} to block on migration backend ${blockerPid}`);
}
async function main() {
  const { default: Postgres } = await import(pathToFileURL(require.resolve('embedded-postgres')).href);
  const databaseDir=fs.mkdtempSync(path.join(os.tmpdir(),'wallet-tap-cutover-'));
  const port=randomInt(30000,55000);
  const cluster=new Postgres({databaseDir,port,password:randomBytes(32).toString('hex'),persistent:false,
    postgresFlags:['-h','127.0.0.1'],initdbFlags:['--locale=C','--encoding=UTF8']});
  const ctl=process.platform==='win32'?path.join(path.dirname(require.resolve('@embedded-postgres/windows-x64')),'..','native','bin','pg_ctl.exe'):null;
  const client=()=>new Client({host:'127.0.0.1',port,user:'postgres',password:cluster.options.password,database:'postgres',connectionTimeoutMillis:2000,query_timeout:15000});
  let a,b,started=false;
  try {
    await cluster.initialise();
    if(ctl)execFileSync(ctl,['-D',databaseDir,'-W','-l',path.join(databaseDir,'server.log'),'-o','-h 127.0.0.1 -p '+port,'start'],{windowsHide:true,timeout:8000,stdio:'ignore'});
    else await cluster.start();
    started=true;
    for(let attempt=0;attempt<20;attempt++){
      a=client();try{await a.connect();break}catch(error){await a.end().catch(()=>{});a=null;if(attempt===19)throw error;await delay(150)}
    }
    b=client();await b.connect();
    for(const c of [a,b])await c.query("set lock_timeout='7s'; set statement_timeout='12s'");

    const ids=Object.values(players);
    await a.query(`create role anon; create role authenticated; create role service_role;
      create schema auth; create schema tycoon;
      create table auth.users(id uuid primary key,email_confirmed_at timestamptz not null,is_anonymous boolean not null default false,raw_user_meta_data jsonb not null default '{}');
      create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('test.actor',true),'')::uuid $$;
      create function auth.jwt() returns jsonb language sql stable as $$ select '{"app_metadata":{"provider":"google"}}'::jsonb $$;
      create function tycoon.actor() returns uuid language plpgsql stable set search_path='' as $$ declare who uuid:=auth.uid(); begin
        if who is null or not exists(select 1 from auth.users where id=who and email_confirmed_at is not null and not is_anonymous)
        then raise exception 'Confirmed sign-in required'; end if; return who; end $$;
      create table public.game_player_sanctions(id bigint generated always as identity primary key,player uuid,scope text,starts_at timestamptz,ends_at timestamptz,revoked_at timestamptz,reason text,created_by uuid);
      create table public.game_player_chests(player uuid primary key references auth.users(id),next_open_at timestamptz not null default now(),total_opened integer not null default 0);
      create function public.game_assert_gameplay_allowed() returns void language plpgsql stable security definer set search_path='' as $$ begin
        if auth.uid() is null then raise exception 'Sign-in required'; end if;
        if exists(select 1 from public.game_player_sanctions where player=auth.uid() and scope='gameplay' and revoked_at is null and ends_at>now()) then raise exception 'Active gameplay sanction'; end if;
      end $$;
      create table tycoon.wallets(player uuid primary key references auth.users(id),coins integer not null default 0 check(coins>=0),materials integer not null default 0);
      create table tycoon.private_build_specialists(player uuid not null,specialist smallint not null,level smallint not null,primary key(player,specialist));
      create table tycoon.private_build_orders(worker uuid,specialist smallint,status text);
      create table public.city_members(user_id uuid not null,city text not null);
      insert into auth.users(id,email_confirmed_at) values ${ids.map(id=>`('${id}',now())`).join(',')};
      insert into tycoon.wallets(player,coins) values('${players.tapFirst}',1000),('${players.migrationFirst}',2000);`);

    for(const file of ['003_tap_leaderboard.sql','004_city_progress_foundation.sql'])await a.query(readSql(path.join(legacyMigrations,file)));
    await a.query("insert into public.cities(id,display_name) values('race-city','Race City')");
    await a.query(`insert into public.city_members(user_id,city) values('${players.tapFirst}','Race City'),('${players.migrationFirst}','Race City')`);
    for(const file of ['005_city_tap_contributions.sql','030_credit_server_wallet_from_taps.sql'])await a.query(readSql(path.join(legacyMigrations,file)));
    for(const file of ['20261215000000_personal_wallet_read.sql','20261216000000_personal_wallet_bigint.sql','20261217000000_personal_wallet_taps.sql'])
      await a.query(readSql(path.join(localMigrations,file)));
    await a.query(`insert into game_economy.personal_wallet_bigint_ready_players(player) values('${players.tapFirst}'),('${players.migrationFirst}')`);
    await b.query('set role service_role');

    const firstRequest='10000000-0000-4000-8000-000000000011';
    await a.query(`set test.actor='${players.tapFirst}'; set role authenticated; begin`);
    const firstTap=(await a.query(`select * from public.city_record_confirmed_tap_v2('race-city','${firstRequest}')`)).rows[0];
    assert.equal(firstTap.wallet_path,'legacy_integer');
    assert.equal(String(firstTap.wallet_balance),'1020');
    const aPid=(await a.query('select pg_backend_pid() as pid')).rows[0].pid;
    const bPid=(await b.query('select pg_backend_pid() as pid')).rows[0].pid;
    const pendingSnapshot=b.query(`select game_economy.migrate_personal_wallet_bigint_v1('${players.tapFirst}') as result`)
      .then(result=>({result}),error=>({error}));
    await waitForBlock(a,bPid,aPid);
    await a.query('commit');
    const afterTapSnapshot=await pendingSnapshot;
    if(afterTapSnapshot.error)throw afterTapSnapshot.error;
    assert.equal(String(afterTapSnapshot.result.rows[0].result.balance),'1020','snapshot must include the committed tap');
    await a.query('reset role');
    assert.equal((await a.query(`select coins from tycoon.wallets where player='${players.tapFirst}'`)).rows[0].coins,1020);
    assert.equal(String((await a.query(`select balance from game_economy.personal_wallet_bigint where player='${players.tapFirst}'`)).rows[0].balance),'1020');
    await b.query(`set test.actor='${players.tapFirst}'; set role authenticated`);
    const firstReplay=(await b.query(`select * from public.city_record_confirmed_tap_v2('race-city','${firstRequest}')`)).rows[0];
    assert.equal(firstReplay.replayed,true);
    assert.equal(firstReplay.wallet_path,'legacy_integer');
    assert.equal(String((await a.query(`select taps,earned from tycoon.tap_scores where player='${players.tapFirst}'`)).rows[0].earned),'1');
    await b.query('reset role');

    const secondRequest='10000000-0000-4000-8000-000000000012';
    await b.query('begin');
    const beforeTapSnapshot=(await b.query(`select game_economy.migrate_personal_wallet_bigint_v1('${players.migrationFirst}') as result`)).rows[0].result;
    assert.equal(String(beforeTapSnapshot.balance),'2000');
    const secondTapPid=(await a.query('select pg_backend_pid() as pid')).rows[0].pid;
    await a.query(`set test.actor='${players.migrationFirst}'; set role authenticated`);
    const pendingTap=a.query(`select * from public.city_record_confirmed_tap_v2('race-city','${secondRequest}')`)
      .then(result=>({result}),error=>({error}));
    const migrationPid=(await b.query('select pg_backend_pid() as pid')).rows[0].pid;
    await waitForBlock(b,secondTapPid,migrationPid);
    await b.query('commit');
    const afterMigrationTap=await pendingTap;
    if(afterMigrationTap.error)throw afterMigrationTap.error;
    assert.equal(afterMigrationTap.result.rows[0].wallet_path,'bigint');
    assert.equal(String(afterMigrationTap.result.rows[0].wallet_balance),'2020');
    await a.query('reset role');
    assert.equal((await a.query(`select coins from tycoon.wallets where player='${players.migrationFirst}'`)).rows[0].coins,2000);
    assert.equal(String((await a.query(`select balance from game_economy.personal_wallet_bigint where player='${players.migrationFirst}'`)).rows[0].balance),'2020');
    assert.equal(String((await a.query(`select earned from public.city_contributions where player='${players.migrationFirst}' and city_id='race-city'`)).rows[0].earned),'1');
    await a.query(`set test.actor='${players.migrationFirst}'; set role authenticated`);
    const secondReplay=(await a.query(`select * from public.city_record_confirmed_tap_v2('race-city','${secondRequest}')`)).rows[0];
    assert.equal(secondReplay.replayed,true);
    await assert.rejects(a.query('select * from public.tycoon_record_tap()'),error=>error.code==='55000');
    assert.equal((await b.query(`select count(*)::integer as n from game_economy.personal_wallet_bigint_operations where player='${players.migrationFirst}' and source='confirmed_tap'`)).rows[0].n,1);
    assert.equal(String((await b.query(`select taps,earned from tycoon.tap_scores where player='${players.migrationFirst}'`)).rows[0].earned),'1');
    assert.equal((await b.query('select enabled from game_economy.personal_wallet_bigint_rollout where singleton')).rows[0].enabled,false);
    await a.query('reset role'); await b.query('reset role');
    for(const file of ['20261219000000_personal_wallet_chests.sql','20261220000000_personal_energy_upgrades.sql','20261221000000_personal_energy_state.sql',
      '20261222000000_personal_tap_boost.sql','20261223000000_personal_tap_achievements.sql',
      '20261224000000_personal_daily_login_task.sql','20261225000000_personal_confirmed_tap_tasks.sql'])
      await a.query(readSql(path.join(localMigrations,file)));
    await a.query(`update tycoon.tap_scores set taps=100 where player='${players.migrationFirst}'`);
    await a.query(`set test.actor='${players.tapFirst}';set role authenticated`);
    await assert.rejects(a.query('select public.game_personal_tap_achievement_claim_v1(100)'),error=>error.code==='22023',
      'another account with only one confirmed tap cannot claim the 100-tap milestone');
    await a.query('reset role');
    await a.query(`set test.actor='${players.migrationFirst}';set role authenticated;begin`);
    await b.query(`set test.actor='${players.migrationFirst}';set role authenticated`);
    const firstAchievement=(await a.query('select public.game_personal_tap_achievement_claim_v1(100) as result')).rows[0].result;
    assert.equal(firstAchievement.reward_coins,200);assert.equal(firstAchievement.replayed,false);
    const achievementPid=(await a.query('select pg_backend_pid() as pid')).rows[0].pid;
    const contenderPid=(await b.query('select pg_backend_pid() as pid')).rows[0].pid;
    const contender=b.query('select public.game_personal_tap_achievement_claim_v1(100) as result')
      .then(result=>({result}),error=>({error}));
    await waitForBlock(a,contenderPid,achievementPid);
    await a.query('commit');
    const contenderResult=await contender;
    if(contenderResult.error)throw contenderResult.error;
    assert.equal(contenderResult.result.rows[0].result.replayed,true,'racing claim sees the first receipt after lock release');
    await a.query('reset role');await b.query('reset role');
    const achievementBalance=(await a.query(`select balance from game_economy.personal_wallet_bigint where player='${players.migrationFirst}'`)).rows[0].balance;
    assert.equal(String(achievementBalance),'2220','two simultaneous claims credit the exact 200-coin reward once');
    assert.equal((await a.query(`select count(*)::integer as n from game_economy.personal_tap_achievement_claims where player='${players.migrationFirst}' and goal=100`)).rows[0].n,1);
    assert.equal((await a.query(`select count(*)::integer as n from game_economy.personal_wallet_bigint_operations where player='${players.migrationFirst}' and source='gameplay' and amount=200`)).rows[0].n,1);
    await a.query(`set test.actor='${players.migrationFirst}';set role authenticated`);
    const achievementStatus=(await a.query('select public.game_personal_tap_achievements_status_v1() as result')).rows[0].result;
    assert.equal(achievementStatus.confirmed_taps,100);assert.deepEqual(achievementStatus.claimed_goals,[100]);
    await a.query('reset role');
    const boundary=(await a.query(`select game_economy.personal_daily_period_v1('2026-12-23 23:59:59+00'::timestamptz)::text as d0,
      game_economy.personal_daily_period_v1('2026-12-24 00:00:00+00'::timestamptz)::text as d1`)).rows[0];
    assert.equal(boundary.d0,'2026-12-23');assert.equal(boundary.d1,'2026-12-24','daily period rolls over at UTC midnight');
    const currentPeriod=(await a.query('select game_economy.personal_daily_period_v1(clock_timestamp())::text as d')).rows[0].d;
    await a.query(`insert into game_economy.personal_daily_task_claims(player,task_id,period_start,reward_coins,balance_after)
      values($1,'daily_login',$2::date-1,500,0)`,[players.migrationFirst,currentPeriod]);
    await a.query(`set test.actor='${players.migrationFirst}';set role authenticated;begin`);
    await b.query(`set test.actor='${players.migrationFirst}';set role authenticated`);
    const firstDaily=(await a.query('select public.game_personal_claim_daily_login_v1() as result')).rows[0].result;
    assert.equal(firstDaily.reward_coins,500);assert.equal(firstDaily.replayed,false);
    const dailyPid=(await a.query('select pg_backend_pid() as pid')).rows[0].pid;
    const dailyContenderPid=(await b.query('select pg_backend_pid() as pid')).rows[0].pid;
    const dailyContender=b.query('select public.game_personal_claim_daily_login_v1() as result')
      .then(result=>({result}),error=>({error}));
    await waitForBlock(a,dailyContenderPid,dailyPid);
    await a.query('commit');
    const secondDaily=await dailyContender;
    if(secondDaily.error)throw secondDaily.error;
    assert.equal(secondDaily.result.rows[0].result.replayed,true,'concurrent daily claim observes the first UTC-day receipt');
    await a.query('reset role');await b.query('reset role');
    assert.equal(String((await a.query(`select balance from game_economy.personal_wallet_bigint where player='${players.migrationFirst}'`)).rows[0].balance),'2720');
    assert.equal((await a.query(`select count(*)::integer as n from game_economy.personal_daily_task_claims where player='${players.migrationFirst}' and task_id='daily_login' and period_start=$1::date`,[currentPeriod])).rows[0].n,1);
    assert.equal((await a.query(`select count(*)::integer as n from game_economy.personal_wallet_bigint_operations where player='${players.migrationFirst}' and source='gameplay' and amount=500`)).rows[0].n,1);
    await a.query(`set test.actor='${players.tapFirst}';set role authenticated`);
    const otherDaily=(await a.query('select public.game_personal_daily_tasks_status_v1() as result')).rows[0].result;
    assert.equal(otherDaily.daily_login_claimed,false,'another account has an independent daily period receipt');
    const otherPeriodic=(await a.query('select public.game_personal_periodic_tap_tasks_status_v1() as result')).rows[0].result;
    assert.equal(otherPeriodic.confirmed_taps_today,0,'one migrated account cannot read another account task progress');
    assert.equal(otherPeriodic.confirmed_taps_week,0);
    await a.query('reset role');

    const weeklyBoundary=(await a.query(`select
      game_economy.personal_week_period_v1('2026-12-06 23:59:59+00'::timestamptz)::text as sunday,
      game_economy.personal_week_period_v1('2026-12-07 00:00:00+00'::timestamptz)::text as monday`)).rows[0];
    assert.equal(weeklyBoundary.sunday,'2026-11-30');assert.equal(weeklyBoundary.monday,'2026-12-07');
    const freshTapRequest='10000000-0000-4000-8000-000000000041';
    await a.query(`update tycoon.tap_scores set last_tap=clock_timestamp()-interval '1 second' where player='${players.migrationFirst}'`);
    await a.query(`set test.actor='${players.migrationFirst}';set role authenticated`);
    const freshTap=(await a.query(`select * from public.city_record_confirmed_tap_v3('race-city','${freshTapRequest}')`)).rows[0];
    assert.equal(freshTap.replayed,false);
    const freshTapReplay=(await a.query(`select * from public.city_record_confirmed_tap_v3('race-city','${freshTapRequest}')`)).rows[0];
    assert.equal(freshTapReplay.replayed,true);
    const tapTaskStatus=(await a.query('select public.game_personal_periodic_tap_tasks_status_v1() as result')).rows[0].result;
    assert.equal(tapTaskStatus.confirmed_taps_today,1);assert.equal(tapTaskStatus.confirmed_taps_week,1,
      'the accepted nonce creates one period event; replay creates none');
    await assert.rejects(a.query("select public.game_personal_claim_periodic_tap_task_v1('daily_confirmed_taps_1000')"),
      error=>error.code==='22023','below-threshold daily task pays nothing');
    const boostRequest='10000000-0000-4000-8000-000000000042';
    const boost=(await a.query(`select public.game_personal_tap_boost_v1('${boostRequest}') as result`)).rows[0].result;
    assert.equal(boost.price,24);assert.equal(boost.replayed,false);
    assert.equal((await a.query(`select public.game_personal_tap_boost_v1('${boostRequest}') as result`)).rows[0].result.replayed,true);
    const afterBoost=(await a.query('select public.game_personal_periodic_tap_tasks_status_v1() as result')).rows[0].result;
    assert.equal(afterBoost.boosts_today,1,'boost request replay does not create a second boost event');
    const taskA='daily_boost';
    await a.query('begin');
    const paidTask=(await a.query('select public.game_personal_claim_periodic_tap_task_v1($1) as result',[taskA])).rows[0].result;
    assert.equal(paidTask.reward_coins,750);assert.equal(paidTask.replayed,false);
    const taskPid=(await a.query('select pg_backend_pid() as pid')).rows[0].pid;
    const taskContenderPid=(await b.query('select pg_backend_pid() as pid')).rows[0].pid;
    await b.query(`set test.actor='${players.migrationFirst}';set role authenticated`);
    const taskContender=b.query('select public.game_personal_claim_periodic_tap_task_v1($1) as result',[taskA])
      .then(result=>({result}),error=>({error}));
    await waitForBlock(a,taskContenderPid,taskPid);
    await a.query('commit');
    const concurrentTask=await taskContender;
    if(concurrentTask.error)throw concurrentTask.error;
    assert.equal(concurrentTask.result.rows[0].result.replayed,true,'concurrent claim reads the one task receipt');
    await a.query('reset role');await b.query('reset role');
    assert.equal(String((await a.query(`select balance from game_economy.personal_wallet_bigint where player='${players.migrationFirst}'`)).rows[0].balance),'3466');
    assert.equal((await a.query(`select count(*)::integer from game_economy.personal_daily_task_claims where player='${players.migrationFirst}' and task_id='daily_boost'`)).rows[0].count,1);
    assert.equal((await a.query(`select count(*)::integer from game_economy.personal_wallet_bigint_operations where player='${players.migrationFirst}' and amount=750 and source='gameplay'`)).rows[0].count,1);
    assert.equal((await a.query(`select count(*)::integer from game_economy.personal_tap_request_receipts where player='${players.migrationFirst}' and request_id='${freshTapRequest}'`)).rows[0].count,1);
    assert.equal((await a.query(`select count(*)::integer from game_economy.personal_tap_boost_requests where player='${players.migrationFirst}' and request_id='${boostRequest}'`)).rows[0].count,1);
    await a.query(readSql(path.join(localMigrations,'20261226000000_personal_rank_rewards.sql')));
    await a.query(`update game_economy.personal_wallet_bigint set balance=100000000 where player='${players.migrationFirst}'`);
    assert.equal((await a.query(`select attained_rank_index from game_economy.personal_wallet_reward_rank where player='${players.migrationFirst}'`)).rows[0].attained_rank_index,8);
    const rankRewardRequest='10000000-0000-4000-8000-000000000071';
    await a.query('begin');
    const firstRankReward=(await a.query(`select game_economy.apply_personal_wallet_bigint_v1('${players.migrationFirst}','${rankRewardRequest}','credit',500,'gameplay') as result`)).rows[0].result;
    assert.equal(firstRankReward.amount,4500);assert.equal(firstRankReward.reward_multiplier,9);
    const rankBlockerPid=(await a.query('select pg_backend_pid() as pid')).rows[0].pid;
    const rankWaiterPid=(await b.query('select pg_backend_pid() as pid')).rows[0].pid;
    const rankReplayPromise=b.query(`select game_economy.apply_personal_wallet_bigint_v1('${players.migrationFirst}','${rankRewardRequest}','credit',500,'gameplay') as result`)
      .then(result=>({result}),error=>({error}));
    await waitForBlock(a,rankWaiterPid,rankBlockerPid);
    await a.query('commit');
    const rankReplay=await rankReplayPromise;if(rankReplay.error)throw rankReplay.error;
    assert.equal(rankReplay.result.rows[0].result.replayed,true);
    assert.equal(rankReplay.result.rows[0].result.amount,4500,'concurrent replay returns original actual payout and never tops up');
    assert.equal((await a.query(`select count(*)::integer from game_economy.personal_wallet_bigint_operations where player='${players.migrationFirst}' and operation_key='${rankRewardRequest}' and amount=4500`)).rows[0].count,1);
    await a.query('reset role');await b.query('reset role');
    await a.query(readSql(path.join(localMigrations,'20261227000000_personal_coin_hunter_runs.sql')));
    await a.query('update game_economy.personal_coin_hunter_rules_v1 set enabled=true');
    await a.query(`set test.actor='${players.migrationFirst}';set role authenticated`);
    const run=(await a.query("select public.game_personal_coin_hunter_run_start_v1('10000000-0000-4000-8000-000000000082') as result")).rows[0].result;
    assert.equal(run.enabled,true);
    for(let sequence=1;sequence<=3;sequence++){
      const action=(await a.query('select public.game_personal_coin_hunter_run_action_v1($1,$2,$3) as result',[run.run_id,sequence,'jump'])).rows[0].result;
      assert.equal(action.action_count,sequence);
      if(sequence<3)await delay(120);
    }
    await a.query(`reset role;update game_economy.personal_coin_hunter_runs_v1 set started_at=clock_timestamp()-interval '16 seconds' where run_id='${run.run_id}'`);
    await a.query(`set test.actor='${players.migrationFirst}';set role authenticated`);
    assert.equal((await a.query('select public.game_personal_coin_hunter_run_finish_v1($1) as result',[run.run_id])).rows[0].result.qualified,true);
    await a.query('begin');
    const hunterFirst=(await a.query('select public.game_personal_claim_coin_hunter_task_v1() as result')).rows[0].result;
    assert.equal(hunterFirst.reward_coins,1800);assert.equal(hunterFirst.reward_multiplier,9);
    const hunterBlockerPid=(await a.query('select pg_backend_pid() as pid')).rows[0].pid;
    const hunterWaiterPid=(await b.query('select pg_backend_pid() as pid')).rows[0].pid;
    await b.query(`set test.actor='${players.migrationFirst}';set role authenticated`);
    const hunterContender=b.query('select public.game_personal_claim_coin_hunter_task_v1() as result')
      .then(result=>({result}),error=>({error}));
    await waitForBlock(a,hunterWaiterPid,hunterBlockerPid);
    await a.query('commit');
    const hunterReplay=await hunterContender;if(hunterReplay.error)throw hunterReplay.error;
    const replayData=hunterReplay.result.rows[0].result;
    assert.equal(replayData.replayed,true,'concurrent contender reads the single receipt');
    assert.equal(replayData.reward_coins,1800);
    await a.query('reset role');await b.query('reset role');
    assert.equal((await a.query(`select count(*)::integer from game_economy.personal_coin_hunter_task_claims_v1 where player='${players.migrationFirst}'`)).rows[0].count,1);
    assert.equal((await a.query(`select count(*)::integer from game_economy.personal_wallet_bigint_operations where player='${players.migrationFirst}' and reward_category='minigame' and amount=1800`)).rows[0].count,1);
    await a.query(readSql(path.join(localMigrations,'20261230000000_coin_hunter_verified_coin.sql')));
    await a.query('update game_economy.personal_coin_hunter_catch_rules_v2 set enabled=true');
    const coinBalanceBefore=(await a.query(`select balance from game_economy.personal_wallet_bigint where player='${players.migrationFirst}'`)).rows[0].balance;
    await a.query(`set test.actor='${players.migrationFirst}';set role authenticated`);
    const catchRun=(await a.query("select public.game_personal_coin_hunter_run_start_v2('10000000-0000-4000-8000-000000000085') as result")).rows[0].result;
    assert.equal(catchRun.coin_challenge.elapsed_ms,4000);assert.equal(catchRun.coin_challenge.target_x,674);
    for(let sequence=1;sequence<=2;sequence++){
      const offset=sequence===1?'3 seconds':'3.12 seconds';
      await a.query(`reset role;update game_economy.personal_coin_hunter_runs_v1 set started_at=clock_timestamp()-interval '${offset}' where run_id='${catchRun.run_id}';set test.actor='${players.migrationFirst}';set role authenticated`);
      const action=(await a.query('select public.game_personal_coin_hunter_run_action_v2($1,$2,$3) as result',[catchRun.run_id,sequence,'jump'])).rows[0].result;
      assert.equal(action.coin_caught,false);
      await delay(120);
    }
    await a.query(`reset role;update game_economy.personal_coin_hunter_runs_v1 set started_at=clock_timestamp()-interval '3.75 seconds' where run_id='${catchRun.run_id}';set test.actor='${players.migrationFirst}';set role authenticated;begin`);
    const caughtAction=(await a.query('select public.game_personal_coin_hunter_run_action_v2($1,3,$2) as result',[catchRun.run_id,'jump'])).rows[0].result;
    assert.equal(caughtAction.coin_caught_now,true,'server independently calculates the one-coin jump overlap');
    const catchBlockerPid=(await a.query('select pg_backend_pid() as pid')).rows[0].pid;
    const catchWaiterPid=(await b.query('select pg_backend_pid() as pid')).rows[0].pid;
    await b.query(`set test.actor='${players.migrationFirst}';set role authenticated`);
    const catchReplayPromise=b.query('select public.game_personal_coin_hunter_run_action_v2($1,3,$2) as result',[catchRun.run_id,'jump'])
      .then(result=>({result}),error=>({error}));
    await waitForBlock(a,catchWaiterPid,catchBlockerPid);
    await a.query('commit');
    const catchReplayResult=await catchReplayPromise;if(catchReplayResult.error)throw catchReplayResult.error;
    assert.equal(catchReplayResult.result.rows[0].result.replayed,true);
    assert.equal(catchReplayResult.result.rows[0].result.coin_caught,true,'concurrent same-sequence replay preserves the single catch');
    await a.query(`reset role;update game_economy.personal_coin_hunter_runs_v1 set started_at=clock_timestamp()-interval '16 seconds' where run_id='${catchRun.run_id}';set test.actor='${players.migrationFirst}';set role authenticated`);
    assert.equal((await a.query('select public.game_personal_coin_hunter_run_finish_v2($1) as result',[catchRun.run_id])).rows[0].result.qualified,true);
    const caughtClaimReplay=(await a.query('select public.game_personal_claim_coin_hunter_task_v1() as result')).rows[0].result;
    assert.equal(caughtClaimReplay.replayed,true,'same UTC day does not pay a second catch reward');
    await a.query('reset role');await b.query('reset role');
    assert.equal(String((await a.query(`select balance from game_economy.personal_wallet_bigint where player='${players.migrationFirst}'`)).rows[0].balance),String(coinBalanceBefore));
    await a.query(readSql(path.join(localMigrations,'20261228000000_personal_tower_guard_wave_validator.sql')));
    await a.query('update game_economy.personal_tower_guard_rules_v1 set enabled=true');
    await a.query(`set test.actor='${players.migrationFirst}';set role authenticated`);
    const towerRun=(await a.query("select public.game_personal_tower_guard_wave_start_v1('10000000-0000-4000-8000-000000000083') as result")).rows[0].result;
    assert.equal(towerRun.enabled,true);assert.equal(towerRun.wave.length,4);
    const towerPointOne=towerPoint(towerRun.wave[0],1400);
    await a.query(`reset role;update game_economy.personal_tower_guard_runs_v1 set started_at=clock_timestamp()-interval '1.4 seconds' where challenge_id='${towerRun.challenge_id}'`);
    await a.query(`set test.actor='${players.migrationFirst}';set role authenticated`);
    await a.query('begin');
    const towerFirstTap=(await a.query('select public.game_personal_tower_guard_wave_action_v1($1,1,$2,$3) as result',
      [towerRun.challenge_id,towerPointOne.x,towerPointOne.y])).rows[0].result;
    assert.equal(towerFirstTap.hit,true);
    const towerBlockerPid=(await a.query('select pg_backend_pid() as pid')).rows[0].pid;
    const towerWaiterPid=(await b.query('select pg_backend_pid() as pid')).rows[0].pid;
    await b.query(`set test.actor='${players.migrationFirst}';set role authenticated`);
    const towerReplayPromise=b.query('select public.game_personal_tower_guard_wave_action_v1($1,1,$2,$3) as result',
      [towerRun.challenge_id,towerPointOne.x,towerPointOne.y]).then(result=>({result}),error=>({error}));
    await waitForBlock(a,towerWaiterPid,towerBlockerPid);
    await a.query('commit');
    const towerReplay=await towerReplayPromise;if(towerReplay.error)throw towerReplay.error;
    assert.equal(towerReplay.result.rows[0].result.replayed,true,'second connection reuses the persisted action outcome');
    assert.equal(towerReplay.result.rows[0].result.hit_shard_id,towerFirstTap.hit_shard_id);
    await a.query('reset role');await b.query('reset role');
    assert.equal((await a.query(`select count(*)::integer from game_economy.personal_tower_guard_actions_v1 where player='${players.migrationFirst}' and challenge_id='${towerRun.challenge_id}' and sequence=1`)).rows[0].count,1);
    assert.equal((await a.query(`select shards_destroyed from game_economy.personal_tower_guard_runs_v1 where player='${players.migrationFirst}' and challenge_id='${towerRun.challenge_id}'`)).rows[0].shards_destroyed,1);
    await a.query(`reset role;update game_economy.personal_tower_guard_runs_v1 set status='expired',finished_at=clock_timestamp() where player='${players.migrationFirst}' and challenge_id='${towerRun.challenge_id}'`);
    await a.query(readSql(path.join(localMigrations,'20261229000000_personal_tower_guard_daily_reward.sql')));
    await a.query(`set test.actor='${players.migrationFirst}';set role authenticated`);
    const towerTaskOff=(await a.query('select public.game_personal_tower_guard_task_status_v2() as result')).rows[0].result;
    assert.equal(towerTaskOff.enabled,false,'Tower Guard activity and reward switches are both off by default');
    await a.query('reset role;update game_economy.personal_tower_guard_rules_v1 set enabled=true,reward_enabled=true');
    await a.query(`set test.actor='${players.migrationFirst}';set role authenticated`);
    const towerBalanceBefore=BigInt(towerTaskOff.balance);
    const paidTower=(await a.query("select public.game_personal_tower_guard_wave_start_v2('10000000-0000-4000-8000-000000000092') as result")).rows[0].result;
    assert.equal(paidTower.enabled,true);assert.equal(paidTower.wave.length,4);
    const paidTowerPoint1=towerPoint(paidTower.wave[0],1400);
    await a.query(`reset role;update game_economy.personal_tower_guard_runs_v1 set started_at=clock_timestamp()-interval '1.4 seconds' where challenge_id='${paidTower.challenge_id}'`);
    await a.query(`set test.actor='${players.migrationFirst}';set role authenticated`);
    const paidTap1=(await a.query('select public.game_personal_tower_guard_wave_action_v2($1,1,$2,$3) as result',[paidTower.challenge_id,paidTowerPoint1.x,paidTowerPoint1.y])).rows[0].result;
    assert.equal(paidTap1.hit,true);
    const paidTowerPoint2=towerPoint(paidTower.wave[1],3400);
    await a.query(`reset role;update game_economy.personal_tower_guard_runs_v1 set started_at=clock_timestamp()-interval '3.4 seconds' where challenge_id='${paidTower.challenge_id}'`);
    await a.query(`set test.actor='${players.migrationFirst}';set role authenticated`);
    assert.equal((await a.query('select public.game_personal_tower_guard_wave_action_v2($1,2,$2,$3) as result',[paidTower.challenge_id,paidTowerPoint2.x,paidTowerPoint2.y])).rows[0].result.hit,true);
    await a.query(`reset role;update game_economy.personal_tower_guard_runs_v1 set started_at=clock_timestamp()-interval '10 seconds' where challenge_id='${paidTower.challenge_id}'`);
    await a.query(`set test.actor='${players.migrationFirst}';set role authenticated`);
    await a.query('begin');
    const awardFirst=(await a.query('select public.game_personal_tower_guard_wave_finish_v2($1) as result',[paidTower.challenge_id])).rows[0].result;
    assert.equal(awardFirst.claimed,true);assert.equal(awardFirst.reward_coins,1800);assert.equal(awardFirst.reward_multiplier,9);
    const awardBlockerPid=(await a.query('select pg_backend_pid() as pid')).rows[0].pid;
    const awardWaiterPid=(await b.query('select pg_backend_pid() as pid')).rows[0].pid;
    await b.query(`set test.actor='${players.migrationFirst}';set role authenticated`);
    const concurrentAwardPromise=b.query('select public.game_personal_tower_guard_wave_finish_v2($1) as result',[paidTower.challenge_id])
      .then(result=>({result}),error=>({error}));
    await waitForBlock(a,awardWaiterPid,awardBlockerPid);
    await a.query('commit');
    const concurrentAward=await concurrentAwardPromise;if(concurrentAward.error)throw concurrentAward.error;
    const awardReplay=concurrentAward.result.rows[0].result;
    assert.equal(awardReplay.claimed,true);assert.equal(awardReplay.replayed,true);assert.equal(awardReplay.reward_coins,1800);
    assert.equal(BigInt(awardReplay.balance),towerBalanceBefore+1800n,'concurrent finish replay does not credit a second reward');
    await a.query('reset role');await b.query('reset role');
    assert.equal((await a.query(`select count(*)::integer from game_economy.personal_tower_guard_daily_claims_v1 where player='${players.migrationFirst}'`)).rows[0].count,1);
    assert.equal(BigInt((await a.query(`select balance from game_economy.personal_wallet_bigint where player='${players.migrationFirst}'`)).rows[0].balance),towerBalanceBefore+1800n);
    console.log('PASS server wallet/tasks, Coin Hunter server catch and concurrent action replay, Tower Guard deterministic wave and rank-scaled award, concurrent reward replay on two PostgreSQL connections');
  } finally {
    await Promise.allSettled([a?.end(),b?.end()]);
    if(ctl&&started){
      try{execFileSync(ctl,['-D',databaseDir,'-w','-t','6','-m','fast','stop'],{windowsHide:true,timeout:8500,stdio:'ignore'})}
      catch(error){console.error('Temporary cluster shutdown warning:',error.message);process.exitCode=1}
    }else if(started)await cluster.stop();
    let cleanupError;
    for(let attempt=0;attempt<8;attempt++){
      try{fs.rmSync(databaseDir,{recursive:true,force:true,maxRetries:2,retryDelay:250});cleanupError=null;break}
      catch(error){cleanupError=error;await delay(250)}
    }
    if(cleanupError)throw cleanupError;
  }
}
main().catch(error=>{console.error(error);process.exitCode=1});
