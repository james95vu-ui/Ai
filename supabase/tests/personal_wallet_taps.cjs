const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { PGlite } = require('@electric-sql/pglite');
const delay = ms => new Promise(resolve => setTimeout(resolve, ms));
const towerPoint = (shard, elapsedMs) => {
  const t = Math.max(0, Math.min(1, (elapsedMs - shard.spawn_after_ms) / shard.duration_ms));
  const u = 1 - t;
  return {x:shard.start_x*u*u+2*shard.control_x*u*t+shard.target_x*t*t,
    y:shard.start_y*u*u+2*shard.control_y*u*t+shard.target_y*t*t};
};

async function main() {
  const db = new PGlite();
  const users = {
    legacyV2: '00000000-0000-4000-8000-000000000001',
    migrated: '00000000-0000-4000-8000-000000000002',
    oldApi: '00000000-0000-4000-8000-000000000003',
    banned: '00000000-0000-4000-8000-000000000004',
    capAllowed: '00000000-0000-4000-8000-000000000005',
    capRejected: '00000000-0000-4000-8000-000000000006',
    anonymous: '00000000-0000-4000-8000-000000000007'
  };
  const ids = Object.values(users);
  const migration = name => fs.readFileSync(path.join(__dirname, `../migrations/${name}`), 'utf8');
  const legacyMigration = name => fs.readFileSync(path.join(__dirname, '../../vozrozhdenie-chr-android/supabase/migrations', name), 'utf8');
  const callV2 = async (actor, request) => {
    await db.exec(`set test.actor='${actor}'; set role authenticated`);
    return (await db.query(`select * from public.city_record_confirmed_tap_v2('tap-alpha','${request}')`)).rows[0];
  };
  try {
    await db.exec(`create role anon; create role authenticated; create role service_role;
      create schema auth; create schema tycoon;
      create table auth.users(id uuid primary key,email_confirmed_at timestamptz,is_anonymous boolean not null default false,raw_user_meta_data jsonb not null default '{}');
      create function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('test.actor',true),'')::uuid $$;
      create function auth.jwt() returns jsonb language sql stable as $$ select jsonb_build_object('is_anonymous',coalesce((select u.is_anonymous from auth.users u where u.id=auth.uid()),false),'app_metadata',jsonb_build_object('provider','google')) $$;
      create function tycoon.actor() returns uuid language plpgsql stable set search_path='' as $$
        declare who uuid:=auth.uid(); begin
          if who is null or not exists(select 1 from auth.users u where u.id=who and (u.is_anonymous or u.email_confirmed_at is not null))
          then raise exception 'Valid sign-in required'; end if; return who;
        end $$;
      create table public.game_player_sanctions(id bigint generated always as identity primary key,player uuid not null,scope text not null,starts_at timestamptz not null,ends_at timestamptz not null,revoked_at timestamptz,reason text not null,created_by uuid not null);
      create table public.game_player_chests(player uuid primary key references auth.users(id),next_open_at timestamptz not null default now(),total_opened integer not null default 0);
      create function public.game_assert_gameplay_allowed() returns void language plpgsql stable security definer set search_path='' as $$
        begin
          if auth.uid() is null then raise exception 'Sign-in required'; end if;
          if exists(select 1 from public.game_player_sanctions s where s.player=auth.uid() and s.scope='gameplay' and s.revoked_at is null and s.ends_at>now())
          then raise exception 'Gameplay is blocked by an active sanction'; end if;
        end $$;
      create table tycoon.wallets(player uuid primary key references auth.users(id),coins integer not null default 0 check(coins>=0),materials integer not null default 0);
      create table tycoon.private_build_specialists(player uuid not null,specialist smallint not null,level smallint not null,primary key(player,specialist));
      create table tycoon.private_build_orders(worker uuid,specialist smallint,status text);
      create table public.city_members(user_id uuid not null,city text not null);
      insert into auth.users(id,email_confirmed_at) values ${ids.map(id => `('${id}',now())`).join(',')};
      update auth.users set raw_user_meta_data='{"display_name":"New Tap Player"}' where id='${users.oldApi}';
      update auth.users set is_anonymous=true,email_confirmed_at=null where id='${users.anonymous}';`);

    await db.exec(legacyMigration('003_tap_leaderboard.sql'));
    await db.exec(legacyMigration('004_city_progress_foundation.sql'));
    await db.exec("insert into public.cities(id,display_name) values('tap-alpha','Tap Alpha'),('tap-beta','Tap Beta')");
    await db.exec(`insert into public.city_members(user_id,city) values
      ('${users.legacyV2}','Tap Alpha'),('${users.migrated}','Tap Alpha'),('${users.oldApi}','Tap Beta'),
      ('${users.capAllowed}','Tap Alpha'),('${users.capRejected}','Tap Alpha'),('${users.anonymous}','Tap Beta')`);
    await db.exec(legacyMigration('005_city_tap_contributions.sql'));
    await db.exec(legacyMigration('030_credit_server_wallet_from_taps.sql'));
    await db.exec(migration('20261215000000_personal_wallet_read.sql'));
    await db.exec(`insert into tycoon.wallets(player,coins) values ('${users.legacyV2}',0),('${users.migrated}',700),('${users.oldApi}',0),('${users.banned}',0),('${users.capAllowed}',2147483627),('${users.capRejected}',2147483628),('${users.anonymous}',0)`);
    await db.exec(migration('20261216000000_personal_wallet_bigint.sql'));
    await db.exec(`insert into game_economy.personal_wallet_bigint_ready_players(player) values('${users.migrated}'); set role service_role`);
    await db.query(`select game_economy.migrate_personal_wallet_bigint_v1('${users.migrated}')`);
    await db.exec('reset role');
    await db.exec(migration('20261217000000_personal_wallet_taps.sql'));
    await db.exec(migration('20261219000000_personal_wallet_chests.sql'));
    await db.exec(migration('20261220000000_personal_energy_upgrades.sql'));

    // New version retains the legacy balance path for a not-yet-migrated player.
    const legacyRequest = '10000000-0000-4000-8000-000000000001';
    const acceptedLegacy = await callV2(users.legacyV2, legacyRequest);
    assert.equal(acceptedLegacy.replayed, false);
    assert.equal(acceptedLegacy.wallet_path, 'legacy_integer');
    assert.equal(acceptedLegacy.wallet_balance, 20);
    const repeatedLegacy = await db.query(`select * from public.city_record_confirmed_tap_v2('tap-alpha','${legacyRequest}')`);
    assert.equal(repeatedLegacy.rows[0].replayed, true);
    assert.equal(repeatedLegacy.rows[0].taps, 1);
    await db.exec('reset role');
    assert.equal((await db.query(`select coins from tycoon.wallets where player='${users.legacyV2}'`)).rows[0].coins, 20);

    // No city id is accepted from the client; the existing membership trigger chooses Alpha.
    assert.equal((await db.query("select pg_get_function_identity_arguments('public.city_record_confirmed_tap_v2(text,uuid)'::regprocedure) as args")).rows[0].args, 'p_city_id text, p_request uuid');
    assert.equal((await db.query(`select earned from public.city_contributions where player='${users.legacyV2}' and city_id='tap-alpha'`)).rows[0].earned, 1);
    assert.equal((await db.query(`select count(*)::integer as n from public.city_contributions where player='${users.legacyV2}' and city_id='tap-beta'`)).rows[0].n, 0);
    assert.equal((await db.query("select total_contribution from public.cities where id='tap-alpha'")).rows[0].total_contribution, 1);
    await db.exec(`set test.actor='${users.legacyV2}'; set role authenticated`);
    await assert.rejects(db.query("select * from public.city_record_confirmed_tap_v2('tap-beta','10000000-0000-4000-8000-000000000010')"));
    await db.exec('reset role');

    // Existing limits remain enforced for distinct requests (200 ms and 10,000/day).
    await db.exec(`update tycoon.tap_scores set last_tap=clock_timestamp(),day_taps=1 where player='${users.legacyV2}'`);
    await db.exec(`set test.actor='${users.legacyV2}'; set role authenticated`);
    await assert.rejects(db.query("select * from public.city_record_confirmed_tap_v2('tap-alpha','10000000-0000-4000-8000-000000000002')"));
    await db.exec(`reset role; update tycoon.tap_scores set last_tap=clock_timestamp()-interval '1 second',day=(clock_timestamp() at time zone 'utc')::date,day_taps=9999 where player='${users.legacyV2}'`);
    const lastAllowed = (await callV2(users.legacyV2, '10000000-0000-4000-8000-000000000003'));
    assert.equal(lastAllowed.earned, 2);
    await db.exec(`set test.actor='${users.legacyV2}'; set role authenticated`);
    await assert.rejects(db.query("select * from public.city_record_confirmed_tap_v2('tap-alpha','10000000-0000-4000-8000-000000000004')"));
    await db.exec('reset role');

    // A migrated player's tap enters the bigint ledger exactly once; old RPC is fenced.
    const migratedRequest = '10000000-0000-4000-8000-000000000005';
    const acceptedBigint = await callV2(users.migrated, migratedRequest);
    assert.equal(acceptedBigint.wallet_path, 'bigint');
    assert.equal(acceptedBigint.wallet_balance, 720);
    const repeatedBigint = await db.query(`select * from public.city_record_confirmed_tap_v2('tap-alpha','${migratedRequest}')`);
    assert.equal(repeatedBigint.rows[0].replayed, true);
    await db.exec('reset role');
    assert.equal((await db.query(`select balance from game_economy.personal_wallet_bigint where player='${users.migrated}'`)).rows[0].balance, 720);
    assert.equal((await db.query(`select coins from tycoon.wallets where player='${users.migrated}'`)).rows[0].coins, 700);
    await db.exec(`set test.actor='${users.migrated}'; set role authenticated`);
    await assert.rejects(db.query('select * from public.tycoon_record_tap()'), error => error.code === '55000');
    await db.exec('reset role');
    assert.equal((await db.query(`select earned from public.city_contributions where player='${users.migrated}' and city_id='tap-alpha'`)).rows[0].earned, 1);

    // The old bigint v2 route works before the new energy layer is applied.
    await db.exec(migration('20261221000000_personal_energy_state.sql'));
    await db.exec(migration('20261222000000_personal_tap_boost.sql'));
    await db.exec(migration('20261223000000_personal_tap_achievements.sql'));
    await db.exec(migration('20261224000000_personal_daily_login_task.sql'));
    await db.exec(migration('20261225000000_personal_confirmed_tap_tasks.sql'));

    // Active wallet energy is initialized on the server; local save values are never parameters.
    await db.exec(`set test.actor='${users.migrated}';set role authenticated`);
    const energyStatus=(await db.query('select public.game_personal_energy_status_v1() as result')).rows[0].result;
    assert.equal(energyStatus.enabled,true);assert.equal(Number(energyStatus.capacity),400);assert.equal(Number(energyStatus.energy),400);
    assert.equal(Number(energyStatus.rate),1.5);assert.equal(energyStatus.refill_count,0);
    await db.exec(`reset role;update tycoon.tap_scores set last_tap=clock_timestamp()-interval '1 second' where player='${users.migrated}';set test.actor='${users.migrated}';set role authenticated`);
    await assert.rejects(db.query("select * from public.city_record_confirmed_tap_v2('tap-alpha','10000000-0000-4000-8000-000000000024')"), /Server energy is active/);
    await db.exec('reset role');
    assert.equal((await db.query(`select balance from game_economy.personal_wallet_bigint where player='${users.migrated}'`)).rows[0].balance,720,'legacy v2 tap cannot bypass active server energy');
    await db.exec(`reset role;update game_economy.personal_energy_state set energy=0,updated_at=clock_timestamp()-interval '10 seconds' where player='${users.migrated}';set test.actor='${users.migrated}';set role authenticated`);
    const regenerated=(await db.query('select public.game_personal_energy_status_v1() as result')).rows[0].result;
    assert(Number(regenerated.energy)>=14.9 && Number(regenerated.energy)<=15.1,'server clock applies configured level-one regen');
    await db.exec(`reset role;update game_economy.personal_energy_state set energy=1,updated_at=clock_timestamp() where player='${users.migrated}';
      update tycoon.tap_scores set last_tap=clock_timestamp()-interval '1 second' where player='${users.migrated}';set test.actor='${users.migrated}';set role authenticated`);
    const energyTap= (await db.query("select * from public.city_record_confirmed_tap_v3('tap-alpha','10000000-0000-4000-8000-000000000020')")).rows[0];
    assert.equal(energyTap.wallet_balance,740);assert.equal(energyTap.replayed,false);assert(Number(energyTap.energy)<0.01);
    const energyTapReplay=(await db.query("select * from public.city_record_confirmed_tap_v3('tap-alpha','10000000-0000-4000-8000-000000000020')")).rows[0];
    assert.equal(energyTapReplay.wallet_balance,740);assert.equal(energyTapReplay.replayed,true);assert(Number(energyTapReplay.energy)<1,'replay does not charge another energy unit');
    await db.exec(`reset role;update game_economy.personal_energy_state set energy=0,updated_at=clock_timestamp()+interval '1 minute' where player='${users.migrated}';
      update tycoon.tap_scores set last_tap=clock_timestamp()-interval '1 second' where player='${users.migrated}';set test.actor='${users.migrated}';set role authenticated`);
    await assert.rejects(db.query("select * from public.city_record_confirmed_tap_v3('tap-alpha','10000000-0000-4000-8000-000000000021')"), /Insufficient server energy/);
    await db.exec('reset role');
    assert.equal((await db.query(`select balance from game_economy.personal_wallet_bigint where player='${users.migrated}'`)).rows[0].balance,740,'empty energy rolls back tap credit');
    assert.equal((await db.query(`select count(*)::int from game_economy.personal_tap_request_receipts where player='${users.migrated}'`)).rows[0].count,2,'failed energy tap leaves no receipt');

    await db.exec(`update game_economy.personal_energy_state set energy=0,updated_at=clock_timestamp()+interval '1 minute' where player='${users.migrated}';set test.actor='${users.migrated}';set role authenticated`);
    const refill=(await db.query("select public.game_personal_energy_refill_v1('10000000-0000-4000-8000-000000000022') as result")).rows[0].result;
    assert.equal(refill.price,160,'refill uses existing formula with server-owned baseline power level one');
    assert.equal(refill.balance,580);assert.equal(Number(refill.energy),400);assert.equal(refill.refill_count,1);
    await db.exec(`reset role;update game_economy.personal_energy_state set energy=100,updated_at=clock_timestamp()+interval '1 minute' where player='${users.migrated}';set test.actor='${users.migrated}';set role authenticated`);
    const refillReplay=(await db.query("select public.game_personal_energy_refill_v1('10000000-0000-4000-8000-000000000022') as result")).rows[0].result;
    assert.equal(refillReplay.replayed,true);assert.equal(refillReplay.balance,580);assert.equal(Number(refillReplay.energy),100,'replay does not refill twice');
    await assert.rejects(db.query("select public.game_personal_energy_refill_v1('10000000-0000-4000-8000-000000000020')"), /another action/);
    await assert.rejects(db.query("select public.game_purchase_personal_energy_upgrade_v1('10000000-0000-4000-8000-000000000022','energy')"), /another action/);
    await db.exec(`reset role;update game_economy.personal_wallet_bigint set balance=100 where player='${users.migrated}';
      update game_economy.personal_energy_state set energy=0,updated_at=clock_timestamp()+interval '1 minute' where player='${users.migrated}';set test.actor='${users.migrated}';set role authenticated`);
    await assert.rejects(db.query("select public.game_personal_energy_refill_v1('10000000-0000-4000-8000-000000000023')"), /Insufficient server wallet balance/);
    await db.exec('reset role');
    assert.equal((await db.query(`select count(*)::int from game_economy.personal_energy_refill_requests where player='${users.migrated}'`)).rows[0].count,1);
    assert.equal((await db.query(`select balance from game_economy.personal_wallet_bigint where player='${users.migrated}'`)).rows[0].balance,100,'insufficient funds leaves wallet unchanged');

    await db.exec(`reset role;update game_economy.personal_wallet_bigint set balance=200 where player='${users.migrated}';
      update game_economy.personal_energy_state set energy=20,updated_at=clock_timestamp() where player='${users.migrated}';set test.actor='${users.migrated}';set role authenticated`);
    const boost=(await db.query("select public.game_personal_tap_boost_v1('10000000-0000-4000-8000-000000000030') as result")).rows[0].result;
    assert.equal(boost.price,24,'server boost uses existing baseline Economy.tap_value(1) * 24');
    assert.equal(boost.balance,176);assert.equal(boost.boost_active,true);assert(boost.boost_seconds_remaining>=59 && boost.boost_seconds_remaining<=60);
    const boostReplay=(await db.query("select public.game_personal_tap_boost_v1('10000000-0000-4000-8000-000000000030') as result")).rows[0].result;
    assert.equal(boostReplay.replayed,true);assert.equal(boostReplay.balance,176,'boost replay cannot debit twice');
    await assert.rejects(db.query("select public.game_personal_tap_boost_v1('10000000-0000-4000-8000-000000000031')"),/already active/);
    const cityEarnedBeforeBoost=(await db.query(`select earned from public.city_contributions where player='${users.migrated}' and city_id='tap-alpha'`)).rows[0].earned;
    await db.exec(`reset role;update tycoon.tap_scores set last_tap=clock_timestamp()-interval '1 second' where player='${users.migrated}';set test.actor='${users.migrated}';set role authenticated`);
    const boostedTap=(await db.query("select * from public.city_record_confirmed_tap_v3('tap-alpha','10000000-0000-4000-8000-000000000032')")).rows[0];
    assert.equal(boostedTap.wallet_balance,216,'active boost adds exactly one extra +20 personal coin award');
    assert.equal((await db.query(`select earned from public.city_contributions where player='${users.migrated}' and city_id='tap-alpha'`)).rows[0].earned,cityEarnedBeforeBoost+1,'boost does not double the +1 city point');
    await db.exec(`reset role;update game_economy.personal_tap_boost_state set boost_until=clock_timestamp() where player='${users.migrated}';
      update tycoon.tap_scores set last_tap=clock_timestamp()-interval '1 second' where player='${users.migrated}';set test.actor='${users.migrated}';set role authenticated`);
    const expiredTap=(await db.query("select * from public.city_record_confirmed_tap_v3('tap-alpha','10000000-0000-4000-8000-000000000033')")).rows[0];
    assert.equal(expiredTap.wallet_balance,236,'tap at the expiry boundary receives the base +20 only');

    // Lifetime tap milestones use only the independently confirmed server score.
    await db.exec(`set test.actor='${users.oldApi}';set role authenticated`);
    const legacyAchievementStatus=(await db.query('select public.game_personal_tap_achievements_status_v1() as result')).rows[0].result;
    assert.equal(legacyAchievementStatus.enabled,false,'an unmigrated Google account stays in its legacy mode');
    const legacyAchievementClaim=(await db.query('select public.game_personal_tap_achievement_claim_v1(100) as result')).rows[0].result;
    assert.equal(legacyAchievementClaim.enabled,false,'an unmigrated account cannot receive the bigint achievement payout');
    await db.exec('reset role');
    await db.exec(`reset role;insert into tycoon.tap_scores(player,taps) values('${users.capAllowed}',100) on conflict(player) do update set taps=100;
      update tycoon.tap_scores set taps=99 where player='${users.migrated}';set test.actor='${users.migrated}';set role authenticated`);
    const achievementStatus=(await db.query('select public.game_personal_tap_achievements_status_v1() as result')).rows[0].result;
    assert.equal(achievementStatus.enabled,true);assert.equal(Number(achievementStatus.confirmed_taps),99);
    assert.deepEqual(achievementStatus.claimed_goals,[]);
    await assert.rejects(db.query('select public.game_personal_tap_achievement_claim_v1(100)'),/not reached/,
      'a different account with 100 taps cannot qualify the caller');
    await db.exec(`reset role;update tycoon.tap_scores set taps=100 where player='${users.migrated}';set test.actor='${users.migrated}';set role authenticated`);
    const achievement=(await db.query('select public.game_personal_tap_achievement_claim_v1(100) as result')).rows[0].result;
    assert.equal(achievement.reward_coins,200);assert.equal(achievement.balance,436);
    assert.deepEqual(achievement.claimed_goals,[100]);
    const achievementReplay=(await db.query('select public.game_personal_tap_achievement_claim_v1(100) as result')).rows[0].result;
    assert.equal(achievementReplay.replayed,true);assert.equal(achievementReplay.balance,436,'reclaim cannot credit twice');
    await assert.rejects(db.query('select public.game_personal_tap_achievement_claim_v1(1000)'),/not reached/);
    await assert.rejects(db.query('select * from game_economy.personal_tap_achievement_claims'),error=>error.code==='42501');
    await db.exec('reset role');
    assert.equal((await db.query(`select balance from game_economy.personal_wallet_bigint where player='${users.migrated}'`)).rows[0].balance,436);
    assert.equal((await db.query(`select count(*)::integer from game_economy.personal_tap_achievement_claims where player='${users.migrated}'`)).rows[0].count,1);
    await db.exec(`set test.actor='${users.anonymous}';set role authenticated`);
    await assert.rejects(db.query('select public.game_personal_tap_achievements_status_v1()'),/Google authentication/);
    await db.exec('reset role');

    // The existing daily-login personal reward uses the server UTC day only.
    const utcBoundary=(await db.query(`select
      game_economy.personal_daily_period_v1('2026-12-23 23:59:59+00'::timestamptz)::text as before_midnight,
      game_economy.personal_daily_period_v1('2026-12-24 00:00:00+00'::timestamptz)::text as after_midnight`)).rows[0];
    assert.equal(utcBoundary.before_midnight,'2026-12-23');assert.equal(utcBoundary.after_midnight,'2026-12-24');
    const dailyPeriod=(await db.query('select game_economy.personal_daily_period_v1(clock_timestamp())::text as period')).rows[0].period;
    await db.exec(`reset role;insert into game_economy.personal_daily_task_claims(player,task_id,period_start,reward_coins,balance_after)
      values('${users.migrated}','daily_login','${dailyPeriod}'::date-1,500,0);
      set test.actor='${users.oldApi}';set role authenticated`);
    const unmigratedDaily=(await db.query('select public.game_personal_daily_tasks_status_v1() as result')).rows[0].result;
    assert.equal(unmigratedDaily.enabled,false);
    const unmigratedDailyClaim=(await db.query('select public.game_personal_claim_daily_login_v1() as result')).rows[0].result;
    assert.equal(unmigratedDailyClaim.enabled,false);
    await db.exec(`reset role;set test.actor='${users.migrated}';set role authenticated`);
    const dailyStatus=(await db.query('select public.game_personal_daily_tasks_status_v1() as result')).rows[0].result;
    assert.equal(dailyStatus.enabled,true);assert.equal(dailyStatus.period_start,dailyPeriod);
    assert.equal(dailyStatus.daily_login_claimed,false,'a previous UTC day receipt does not consume the current day');
    const cityEarnedBeforeDaily=(await db.query(`select earned from public.city_contributions where player='${users.migrated}' and city_id='tap-alpha'`)).rows[0].earned;
    const dailyClaim=(await db.query('select public.game_personal_claim_daily_login_v1() as result')).rows[0].result;
    assert.equal(dailyClaim.reward_coins,500);assert.equal(dailyClaim.balance,936);assert.equal(dailyClaim.replayed,false);
    const dailyReplay=(await db.query('select public.game_personal_claim_daily_login_v1() as result')).rows[0].result;
    assert.equal(dailyReplay.replayed,true);assert.equal(dailyReplay.balance,936,'same UTC-day retry does not credit again');
    const dailyStatusAfter=(await db.query('select public.game_personal_daily_tasks_status_v1() as result')).rows[0].result;
    assert.equal(dailyStatusAfter.daily_login_claimed,true);assert.equal(dailyStatusAfter.balance,936);
    await assert.rejects(db.query('select * from game_economy.personal_daily_task_claims'),error=>error.code==='42501');
    await db.exec('reset role');
    assert.equal((await db.query(`select count(*)::integer as n from game_economy.personal_daily_task_claims where player='${users.migrated}' and task_id='daily_login' and period_start='${dailyPeriod}'`)).rows[0].n,1);
    assert.equal((await db.query(`select count(*)::integer as n from game_economy.personal_wallet_bigint_operations where player='${users.migrated}' and source='gameplay' and amount=500`)).rows[0].n,1);
    assert.equal((await db.query(`select earned from public.city_contributions where player='${users.migrated}' and city_id='tap-alpha'`)).rows[0].earned,cityEarnedBeforeDaily);

    // Daily/weekly counters use only unique accepted tap and boost receipts after task rollout.
    const weekBoundary=(await db.query(`select
      game_economy.personal_week_period_v1('2026-12-06 23:59:59+00'::timestamptz)::text as sunday,
      game_economy.personal_week_period_v1('2026-12-07 00:00:00+00'::timestamptz)::text as monday`)).rows[0];
    assert.equal(weekBoundary.sunday,'2026-11-30');assert.equal(weekBoundary.monday,'2026-12-07');
    await db.exec(`set test.actor='${users.migrated}';set role authenticated`);
    const initialTaskStatus=(await db.query('select public.game_personal_periodic_tap_tasks_status_v1() as result')).rows[0].result;
    assert.equal(initialTaskStatus.enabled,true);
    assert.equal(initialTaskStatus.confirmed_taps_today,3,'only three successful post-rollout server taps count; replays and rejected taps add nothing');
    assert.equal(initialTaskStatus.confirmed_taps_week,3);
    assert.equal(initialTaskStatus.boosts_today,1,'the server boost purchase receipt is the progress source');
    await assert.rejects(db.query("select public.game_personal_claim_periodic_tap_task_v1('daily_confirmed_taps_1000')"),/threshold is not reached/);
    await assert.rejects(db.query("select public.game_personal_claim_periodic_tap_task_v1('weekly_confirmed_taps_15000')"),/threshold is not reached/);
    await assert.rejects(db.query('select public.game_personal_claim_periodic_tap_task_v1(null)'),/Unknown server task/);
    await assert.rejects(db.query('select * from game_economy.personal_weekly_task_claims'),error=>error.code==='42501');
    await db.exec('reset role');
    await db.exec(`set game.personal_energy_v3='on';update tycoon.tap_scores set last_tap=clock_timestamp()-interval '1 second' where player='${users.migrated}';
      insert into game_economy.personal_tap_request_receipts(player,request_id,taps,earned,wallet_path,wallet_balance,created_at)
      select '${users.migrated}',md5('daily-task-fixture:'||g::text)::uuid,1000+g,1000+g,'bigint',936,clock_timestamp()
      from generate_series(1,997) g;set game.personal_energy_v3='off';`);
    await db.exec(`set test.actor='${users.migrated}';set role authenticated`);
    const thresholdStatus=(await db.query('select public.game_personal_periodic_tap_tasks_status_v1() as result')).rows[0].result;
    assert.equal(Number(thresholdStatus.confirmed_taps_today),1000,'daily threshold counts unique post-cutover accepted tap receipts');
    assert.equal(Number(thresholdStatus.boosts_today),1);
    const dailyTapTask=(await db.query("select public.game_personal_claim_periodic_tap_task_v1('daily_confirmed_taps_1000') as result")).rows[0].result;
    assert.equal(dailyTapTask.reward_coins,3000);assert.equal(dailyTapTask.balance,3936);assert.equal(dailyTapTask.replayed,false);
    const dailyTapReplay=(await db.query("select public.game_personal_claim_periodic_tap_task_v1('daily_confirmed_taps_1000') as result")).rows[0].result;
    assert.equal(dailyTapReplay.replayed,true);assert.equal(dailyTapReplay.balance,3936,'daily tap task retry does not issue another payout');
    const boostTask=(await db.query("select public.game_personal_claim_periodic_tap_task_v1('daily_boost') as result")).rows[0].result;
    assert.equal(boostTask.reward_coins,750);assert.equal(boostTask.balance,4686);
    assert.equal((await db.query("select public.game_personal_claim_periodic_tap_task_v1('daily_boost') as result")).rows[0].result.replayed,true);
    await db.exec('reset role');
    await db.exec(`set game.personal_energy_v3='on';insert into game_economy.personal_tap_request_receipts(player,request_id,taps,earned,wallet_path,wallet_balance,created_at)
      select '${users.migrated}',md5('weekly-task-fixture:'||g::text)::uuid,3000+g,3000+g,'bigint',4686,clock_timestamp()
      from generate_series(1,13999) g;
      update game_economy.personal_energy_state set energy=400,updated_at=clock_timestamp() where player='${users.migrated}';
      update game_economy.personal_tap_boost_state set boost_until=clock_timestamp() where player='${users.migrated}';
      update tycoon.tap_scores set last_tap=clock_timestamp()-interval '1 second' where player='${users.migrated}';
      set game.personal_energy_v3='off';
      set test.actor='${users.migrated}';set role authenticated`);
    const beforeWeekCrossing=(await db.query('select public.game_personal_periodic_tap_tasks_status_v1() as result')).rows[0].result;
    assert.equal(Number(beforeWeekCrossing.confirmed_taps_week),14999);
    await assert.rejects(db.query("select public.game_personal_claim_periodic_tap_task_v1('weekly_confirmed_taps_15000')"),/threshold is not reached/);
    const acceptedTaskTap=(await db.query("select * from public.city_record_confirmed_tap_v3('tap-alpha','10000000-0000-4000-8000-000000000040')")).rows[0];
    assert.equal(acceptedTaskTap.replayed,false);
    const acceptedTaskTapReplay=(await db.query("select * from public.city_record_confirmed_tap_v3('tap-alpha','10000000-0000-4000-8000-000000000040')")).rows[0];
    assert.equal(acceptedTaskTapReplay.replayed,true);
    const atWeeklyThreshold=(await db.query('select public.game_personal_periodic_tap_tasks_status_v1() as result')).rows[0].result;
    assert.equal(Number(atWeeklyThreshold.confirmed_taps_week),15000,'replaying an accepted nonce does not increment either period counter');
    const weeklyTask=(await db.query("select public.game_personal_claim_periodic_tap_task_v1('weekly_confirmed_taps_15000') as result")).rows[0].result;
    assert.equal(weeklyTask.reward_coins,12000);assert.equal(weeklyTask.balance,16706);assert.equal(weeklyTask.replayed,false);
    assert.equal((await db.query("select public.game_personal_claim_periodic_tap_task_v1('weekly_confirmed_taps_15000') as result")).rows[0].result.replayed,true);
    await assert.rejects(db.query("select public.game_personal_claim_periodic_tap_task_v1('daily_login')"),/Unknown server task/);
    await db.exec('reset role');
    assert.equal((await db.query(`select count(*)::integer from game_economy.personal_wallet_bigint_operations where player='${users.migrated}' and amount=3000 and source='gameplay'`)).rows[0].count,1);
    assert.equal((await db.query(`select count(*)::integer from game_economy.personal_wallet_bigint_operations where player='${users.migrated}' and amount=750 and source='gameplay'`)).rows[0].count,1);
    assert.equal((await db.query(`select count(*)::integer from game_economy.personal_wallet_bigint_operations where player='${users.migrated}' and amount=12000 and source='gameplay'`)).rows[0].count,1);
    assert.equal((await db.query(`select count(*)::integer from game_economy.personal_weekly_task_claims where player='${users.migrated}'`)).rows[0].count,1);
    assert.equal((await db.query(`select count(*)::integer from game_economy.personal_tap_request_receipts where player='${users.migrated}' and request_id='10000000-0000-4000-8000-000000000040'`)).rows[0].count,1);
    await db.exec(`set test.actor='${users.oldApi}';set role authenticated`);
    assert.equal((await db.query('select public.game_personal_periodic_tap_tasks_status_v1() as result')).rows[0].result.enabled,false,
      'an unmigrated account cannot read or claim online task progress');
    assert.equal((await db.query("select public.game_personal_claim_periodic_tap_task_v1('daily_boost') as result")).rows[0].result.enabled,false);
    await db.exec('reset role');

    // An active gameplay sanction blocks both RPC versions without score or wallet writes.
    await db.exec('reset role');
    await db.exec(`insert into public.game_player_sanctions(player,scope,starts_at,ends_at,reason,created_by)
      values('${users.banned}','gameplay',now()-interval '1 minute',now()+interval '1 hour','test sanction','${users.legacyV2}')`);
    await db.exec(`set test.actor='${users.banned}'; set role authenticated`);
    await assert.rejects(db.query("select * from public.city_record_confirmed_tap_v2('tap-alpha','10000000-0000-4000-8000-000000000006')"));
    await assert.rejects(db.query('select * from public.tycoon_record_tap()'));
    await db.exec('reset role');
    assert.equal((await db.query(`select count(*)::integer as n from tycoon.tap_scores where player='${users.banned}'`)).rows[0].n, 0);
    assert.equal((await db.query(`select coins from tycoon.wallets where player='${users.banned}'`)).rows[0].coins, 0);

    // The unchanged legacy endpoint still works for old clients on an unfenced account.
    await db.exec(`set test.actor='${users.oldApi}'; set role authenticated`);
    const legacyRows = await db.query('select * from public.tycoon_record_tap()');
    assert.equal(legacyRows.rows[0].taps, 1);
    await db.exec('reset role');
    assert.equal((await db.query(`select coins from tycoon.wallets where player='${users.oldApi}'`)).rows[0].coins, 20);
    await db.exec(`set test.actor='${users.anonymous}'; set role authenticated`);
    const anonymousRows=await db.query('select * from public.tycoon_record_tap()');
    assert.equal(anonymousRows.rows[0].taps,1,'production legacy endpoint accepts anonymous sessions');
    await assert.rejects(db.query("select * from public.city_record_confirmed_tap_v2('tap-beta','10000000-0000-4000-8000-000000000009')"));
    await db.exec('reset role');
    assert.equal((await db.query(`select coins from tycoon.wallets where player='${users.anonymous}'`)).rows[0].coins,20);
    const ranking = await db.query(`select rank,taps,earned from public.tycoon_tap_ranking(50) where nickname='New Tap Player'`);
    assert.equal(ranking.rows.length, 1);
    assert.equal(ranking.rows[0].taps, 1);
    assert.equal(ranking.rows[0].earned, 1);
    const ceilingTap=await callV2(users.capAllowed,'10000000-0000-4000-8000-000000000007');
    assert.equal(ceilingTap.wallet_balance,2147483647,'production guard permits exactly the final +20 coins');
    await db.exec('reset role');
    await assert.rejects(callV2(users.capRejected,'10000000-0000-4000-8000-000000000008'));
    await db.exec('reset role');
    assert.equal((await db.query(`select coins from tycoon.wallets where player='${users.capRejected}'`)).rows[0].coins,2147483628);
    assert.equal((await db.query(`select count(*)::integer as n from tycoon.tap_scores where player='${users.capRejected}'`)).rows[0].n,0,'wallet overflow rolls back the server score');
    await db.exec(migration('20261226000000_personal_rank_rewards.sql'));
    const rankCases=(await db.query(`select v.balance,game_economy.personal_reward_rank_for_balance_v1(v.balance)::integer as rank
      from (values (0::bigint,0),(4999,0),(5000,1),(99999999,7),(100000000,8),(999999999,8),(1000000000,9),(18000000000,10)) v(balance,expected)
      where game_economy.personal_reward_rank_for_balance_v1(v.balance)::integer<>v.expected`)).rows;
    assert.equal(rankCases.length,0,'rank indices match the exact game catalogue thresholds, including Honored Citizen index 8');
    await db.exec(`
      insert into game_economy.personal_wallet_bigint(player,balance,imported_legacy_coins) values('${users.oldApi}',4999,0);
      insert into game_economy.personal_wallet_bigint(player,balance,imported_legacy_coins) values('${users.capAllowed}',100000000,0);
      select game_economy.apply_personal_wallet_bigint_v1('${users.oldApi}','10000000-0000-4000-8000-000000000051','credit',500,'gameplay');
      select game_economy.apply_personal_wallet_bigint_v1('${users.oldApi}','10000000-0000-4000-8000-000000000052','credit',500,'gameplay');
      select game_economy.apply_personal_wallet_bigint_v1('${users.capAllowed}','10000000-0000-4000-8000-000000000053','credit',500,'gameplay');
      select game_economy.apply_personal_wallet_bigint_v1('${users.migrated}','10000000-0000-4000-8000-000000000054','credit',20,'confirmed_tap');
      select game_economy.apply_personal_wallet_bigint_v1('${users.oldApi}','10000000-0000-4000-8000-000000000055','debit',100,'gameplay');
      `);
    const rankReceipts=(await db.query(`select operation_key::text,amount::text,base_amount::text,reward_rank_index,reward_multiplier
      from game_economy.personal_wallet_bigint_operations where operation_key in
      ('10000000-0000-4000-8000-000000000051','10000000-0000-4000-8000-000000000052','10000000-0000-4000-8000-000000000053','10000000-0000-4000-8000-000000000054','10000000-0000-4000-8000-000000000055') order by operation_key`)).rows;
    assert.equal(rankReceipts.find(r=>r.operation_key.endsWith('0051')).amount,'500','just below rank threshold receives 1x');
    assert.equal(rankReceipts.find(r=>r.operation_key.endsWith('0052')).amount,'1000','crossing rank is paid at pre-credit rank, next reward uses newly attained rank');
    assert.equal(rankReceipts.find(r=>r.operation_key.endsWith('0052')).reward_rank_index,1);
    assert.equal(rankReceipts.find(r=>r.operation_key.endsWith('0053')).amount,'4500','index 8 Honored Citizen receives 9x');
    assert.equal(rankReceipts.find(r=>r.operation_key.endsWith('0053')).reward_rank_index,8);
    assert.equal(rankReceipts.find(r=>r.operation_key.endsWith('0054')).amount,'20','confirmed tap remains fixed at +20');
    assert.equal(rankReceipts.find(r=>r.operation_key.endsWith('0055')).amount,'100','debit is not multiplied');
    await db.exec(`set test.actor='${users.migrated}';set role authenticated`);
    const preMigrationReplay=(await db.query('select public.game_personal_claim_daily_login_v1() as result')).rows[0].result;
    assert.equal(preMigrationReplay.replayed,true);assert.equal(preMigrationReplay.reward_coins,500,'old receipts replay their original actual payout with no rank top-up');
    await db.exec('reset role');
    await assert.rejects(db.query(`select game_economy.apply_personal_wallet_bigint_v1('${users.oldApi}','10000000-0000-4000-8000-000000000052','credit',501,'gameplay')`),error=>error.code==='22023','same nonce cannot be reused with a changed base reward');
    const honoredBeforeSpend=(await db.query(`select attained_rank_index from game_economy.personal_wallet_reward_rank where player='${users.capAllowed}'`)).rows[0].attained_rank_index;
    await db.exec(`select game_economy.apply_personal_wallet_bigint_v1('${users.capAllowed}','10000000-0000-4000-8000-000000000056','debit',1000000,'gameplay')`);
    const honoredAfterSpend=(await db.query(`select attained_rank_index from game_economy.personal_wallet_reward_rank where player='${users.capAllowed}'`)).rows[0].attained_rank_index;
    assert.equal(honoredBeforeSpend,8);assert.equal(honoredAfterSpend,8,'attained rank persists after spending');
    const replay=(await db.query(`select game_economy.apply_personal_wallet_bigint_v1('${users.oldApi}','10000000-0000-4000-8000-000000000052','credit',500,'gameplay') as result`)).rows[0].result;
    assert.equal(replay.replayed,true);assert.equal(replay.amount,1000,'replay returns the original actual amount without top-up');
    assert.equal((await db.query(`select balance from game_economy.personal_wallet_bigint where player='${users.oldApi}'`)).rows[0].balance,6399);
    const ranked='00000000-0000-4000-8000-000000000020';
    await db.exec(`insert into auth.users(id,email_confirmed_at) values('${ranked}',now());
      insert into game_economy.personal_wallet_bigint(player,balance,imported_legacy_coins) values('${ranked}',100000000,0);
      insert into tycoon.tap_scores(player,taps,earned) values('${ranked}',100,100);
      set test.actor='${ranked}';set role authenticated`);
    const rankedStatus=(await db.query('select public.game_personal_periodic_tap_tasks_status_v1() as result')).rows[0].result;
    assert.equal(rankedStatus.attained_rank_index,8);assert.equal(rankedStatus.current_rank_index,8);
    assert.equal(rankedStatus.reward_multiplier,9);assert.equal(rankedStatus.daily_login_reward,4500);
    const rankedChestStatus=(await db.query('select public.game_personal_chest_status_v1() as result')).rows[0].result;
    assert.equal(rankedChestStatus.chest_reward_min,2250);assert.equal(rankedChestStatus.chest_reward_max,7200);
    const rankedLogin=(await db.query('select public.game_personal_claim_daily_login_v1() as result')).rows[0].result;
    assert.equal(rankedLogin.reward_coins,4500);assert.equal(rankedLogin.base_reward_coins,500);
    assert.equal(rankedLogin.reward_rank_index,8);assert.equal(rankedLogin.reward_multiplier,9);
    const rankedLoginReplay=(await db.query('select public.game_personal_claim_daily_login_v1() as result')).rows[0].result;
    assert.equal(rankedLoginReplay.replayed,true);assert.equal(rankedLoginReplay.reward_coins,4500,'claim replay uses its immutable receipt payout');
    await db.exec(`reset role;set game.personal_energy_v3='on';
      insert into game_economy.personal_tap_request_receipts(player,request_id,taps,earned,wallet_path,wallet_balance,created_at)
      select '${ranked}',md5('rank-period-tap:'||g::text)::uuid,g,g,'bigint',100000000,clock_timestamp() from generate_series(1,15000) g;
      insert into game_economy.personal_tap_boost_requests(player,request_id,price,boost_until,balance_after)
      values('${ranked}','10000000-0000-4000-8000-000000000060',24,clock_timestamp()+interval '60 seconds',100000000);
      set test.actor='${ranked}';set role authenticated`);
    const rankedDailyTaps=(await db.query(`select public.game_personal_claim_periodic_tap_task_v1('daily_confirmed_taps_1000') as result`)).rows[0].result;
    assert.equal(rankedDailyTaps.reward_coins,27000);assert.equal(rankedDailyTaps.base_reward_coins,3000);assert.equal(rankedDailyTaps.reward_rank_index,8);
    const rankedDailyBoost=(await db.query(`select public.game_personal_claim_periodic_tap_task_v1('daily_boost') as result`)).rows[0].result;
    assert.equal(rankedDailyBoost.reward_coins,6750);assert.equal(rankedDailyBoost.base_reward_coins,750);
    const rankedWeekly=(await db.query(`select public.game_personal_claim_periodic_tap_task_v1('weekly_confirmed_taps_15000') as result`)).rows[0].result;
    assert.equal(rankedWeekly.reward_coins,108000);assert.equal(rankedWeekly.base_reward_coins,12000);assert.equal(rankedWeekly.reward_rank_index,8);
    await db.exec('reset role');
    const rankedAchievement=(await db.query('select public.game_personal_tap_achievement_claim_v1(100) as result')).rows[0].result;
    assert.equal(rankedAchievement.reward_coins,1800);assert.equal(rankedAchievement.base_reward_coins,200);
    const rankedChest=(await db.query(`select public.game_personal_open_chest_v1('10000000-0000-4000-8000-000000000058') as result`)).rows[0].result;
    assert.equal(rankedChest.reward_coins%9,0);assert.ok([250,400,800].includes(rankedChest.base_reward_coins));
    assert.equal(rankedChest.reward_multiplier,9);
    await db.exec('reset role');
    assert.equal((await db.query(`select reward_coins,base_reward_coins,reward_rank_index,reward_multiplier from game_economy.personal_daily_task_claims where player='${ranked}' and task_id='daily_login'`)).rows[0].reward_coins,4500,'daily receipt stores actual ranked amount');
    assert.equal((await db.query(`select reward_coins,base_reward_coins,reward_rank_index,reward_multiplier from game_economy.personal_tap_achievement_claims where player='${ranked}' and goal=100`)).rows[0].reward_coins,1800,'achievement receipt stores actual ranked amount');
    assert.equal((await db.query(`select reward_coins,base_reward_coins,reward_rank_index,reward_multiplier from game_economy.personal_chest_requests where player='${ranked}'`)).rows[0].reward_rank_index,8,'chest receipt captures rank at payout');
    assert.equal((await db.query(`select reward_category from game_economy.personal_wallet_bigint_operations where player='${ranked}' and operation_key=md5('personal-wallet-chest-v1:'||'${ranked}'||':10000000-0000-4000-8000-000000000058')::uuid`)).rows[0].reward_category,'chest');
    for(const [amount,category] of [[27000,'daily_task'],[6750,'daily_task'],[108000,'weekly_task'],[4500,'daily_task'],[1800,'achievement']])
      assert.equal((await db.query(`select count(*)::integer from game_economy.personal_wallet_bigint_operations where player='${ranked}' and amount=$1 and reward_category=$2`,[amount,category])).rows[0].count,1,`$${amount} receipt must retain its category`);
    await db.query(`select game_economy.apply_personal_wallet_bigint_v1('${ranked}','10000000-0000-4000-8000-000000000059','debit',2000000,'gameplay')`);
    const afterSpend=(await db.query(`select attained_rank_index,game_economy.personal_reward_rank_for_balance_v1((select balance from game_economy.personal_wallet_bigint where player='${ranked}')) as current_rank from game_economy.personal_wallet_reward_rank where player='${ranked}'`)).rows[0];
    assert.equal(afterSpend.attained_rank_index,8);assert.equal(afterSpend.current_rank,7,'public rank may fall with balance while earned rank persists');
    await db.exec('reset role');
    await db.exec(`set test.actor='${users.migrated}';set role authenticated`);
    const isolatedRank=(await db.query('select public.game_personal_tap_achievements_status_v1() as result')).rows[0].result;
    assert.notEqual(isolatedRank.attained_rank_index,8,'reward title is isolated to the authenticated wallet owner');
    await db.exec('reset role');
    await db.exec('set role authenticated');
    await assert.rejects(db.query(`select game_economy.apply_personal_wallet_bigint_v1('${users.oldApi}','10000000-0000-4000-8000-000000000057','credit',500,'gameplay')`),error=>error.code==='42501');
    await db.exec('reset role');
    await db.exec(migration('20261227000000_personal_coin_hunter_runs.sql'));
    const hunterRequest='10000000-0000-4000-8000-000000000081';
    await db.exec(`set test.actor='${ranked}';set role authenticated`);
    const disabledRun=(await db.query(`select public.game_personal_coin_hunter_run_start_v1('${hunterRequest}') as result`)).rows[0].result;
    assert.equal(disabledRun.enabled,false,'proposed minigame rules are disabled by default');
    await db.exec('reset role;update game_economy.personal_coin_hunter_rules_v1 set enabled=true');
    await db.exec(`set test.actor='${ranked}';set role authenticated`);
    const hunterStatus=(await db.query('select public.game_personal_coin_hunter_tasks_status_v1() as result')).rows[0].result;
    assert.equal(hunterStatus.enabled,true);assert.equal(hunterStatus.qualified_runs_today,0);assert.equal(hunterStatus.reward,1800);
    await assert.rejects(db.query('select public.game_personal_claim_coin_hunter_task_v1()'),error=>error.code==='22023','cannot claim without a server-qualified run');
    const run=(await db.query(`select public.game_personal_coin_hunter_run_start_v1('${hunterRequest}') as result`)).rows[0].result;
    assert.equal(run.enabled,true);assert.equal(run.rules_version,1);assert.equal(run.replayed,false);
    assert.equal((await db.query(`select public.game_personal_coin_hunter_run_start_v1('${hunterRequest}') as result`)).rows[0].result.replayed,true,'start nonce replay returns same run');
    await assert.rejects(db.query(`select public.game_personal_coin_hunter_run_action_v1('${run.run_id}',1,'teleport')`),error=>error.code==='22023','malformed action rejected');
    await db.exec(`set test.actor='${users.migrated}';set role authenticated`);
    assert.equal((await db.query('select public.game_personal_coin_hunter_tasks_status_v1() as result')).rows[0].result.qualified_runs_today,0,'task status is player isolated');
    await assert.rejects(db.query(`select public.game_personal_coin_hunter_run_action_v1('${run.run_id}',1,'jump')`),error=>error.code==='22023','another Google player cannot append actions to this run');
    await db.exec(`set test.actor='${ranked}';set role authenticated`);
    const actionOne=(await db.query(`select public.game_personal_coin_hunter_run_action_v1('${run.run_id}',1,'jump') as result`)).rows[0].result;
    assert.equal(actionOne.accepted,true);assert.equal(actionOne.replayed,false);
    assert.equal((await db.query(`select public.game_personal_coin_hunter_run_action_v1('${run.run_id}',1,'jump') as result`)).rows[0].result.replayed,true,'action replay counts once');
    await assert.rejects(db.query(`select public.game_personal_coin_hunter_run_action_v1('${run.run_id}',1,'left')`),error=>error.code==='22023','an event sequence cannot be reused with a different action');
    await delay(110);
    await db.query(`select public.game_personal_coin_hunter_run_action_v1('${run.run_id}',2,'jump')`);
    await delay(110);
    await db.query(`select public.game_personal_coin_hunter_run_action_v1('${run.run_id}',3,'jump')`);
    await db.exec(`reset role;update game_economy.personal_coin_hunter_runs_v1 set started_at=clock_timestamp()-interval '16 seconds' where run_id='${run.run_id}'`);
    await db.exec(`set test.actor='${ranked}';set role authenticated`);
    const finished=(await db.query(`select public.game_personal_coin_hunter_run_finish_v1('${run.run_id}') as result`)).rows[0].result;
    assert.equal(finished.qualified,true);assert.equal(finished.action_count,3);
    assert.equal((await db.query(`select public.game_personal_coin_hunter_run_finish_v1('${run.run_id}') as result`)).rows[0].result.replayed,true,'finish replay preserves qualification');
    const afterQualification=(await db.query('select public.game_personal_coin_hunter_tasks_status_v1() as result')).rows[0].result;
    assert.equal(afterQualification.qualified_runs_today,1);assert.equal(afterQualification.reward,1800);
    const hunterClaim=(await db.query('select public.game_personal_claim_coin_hunter_task_v1() as result')).rows[0].result;
    assert.equal(hunterClaim.claimed,true);assert.equal(hunterClaim.reward_coins,1800);assert.equal(hunterClaim.base_reward_coins,200);
    assert.equal(hunterClaim.reward_rank_index,8);assert.equal(hunterClaim.reward_multiplier,9);
    const hunterClaimReplay=(await db.query('select public.game_personal_claim_coin_hunter_task_v1() as result')).rows[0].result;
    assert.equal(hunterClaimReplay.replayed,true);assert.equal(hunterClaimReplay.reward_coins,1800,'claim replay returns immutable ranked receipt');
    assert.equal((await db.query('select public.game_personal_coin_hunter_tasks_status_v1() as result')).rows[0].result.claimed,true,'status reflects the server-side task receipt');
    const shortRun=(await db.query(`select public.game_personal_coin_hunter_run_start_v1('10000000-0000-4000-8000-000000000082') as result`)).rows[0].result;
    const shortFinish=(await db.query(`select public.game_personal_coin_hunter_run_finish_v1('${shortRun.run_id}') as result`)).rows[0].result;
    assert.equal(shortFinish.qualified,false,'short run does not qualify');assert.equal(shortFinish.status,'unqualified');
    const expiredRun=(await db.query(`select public.game_personal_coin_hunter_run_start_v1('10000000-0000-4000-8000-000000000083') as result`)).rows[0].result;
    await db.exec(`reset role;update game_economy.personal_coin_hunter_runs_v1 set expires_at=clock_timestamp()-interval '1 second' where run_id='${expiredRun.run_id}'`);
    await db.exec(`set test.actor='${ranked}';set role authenticated`);
    await assert.rejects(db.query(`select public.game_personal_coin_hunter_run_action_v1('${expiredRun.run_id}',1,'jump')`),error=>error.code==='22023','expired run rejects late events');
    const expiredFinish=(await db.query(`select public.game_personal_coin_hunter_run_finish_v1('${expiredRun.run_id}') as result`)).rows[0].result;
    assert.equal(expiredFinish.status,'expired');
    await db.exec('reset role');
    await assert.rejects(db.exec('update game_economy.personal_coin_hunter_rules_v1 set base_daily_reward=999'),error=>error.code==='22023','rule changes require a new version');
    await db.exec('reset role;set role authenticated');
    await assert.rejects(db.query(`select * from game_economy.personal_coin_hunter_runs_v1`),error=>error.code==='42501','clients cannot read raw run journal');
    await db.exec('reset role');
    assert.equal((await db.query(`select count(*)::integer from game_economy.personal_wallet_bigint_operations where player='${ranked}' and reward_category='minigame' and amount=1800`)).rows[0].count,1);
    assert.equal((await db.query(`select count(*)::integer from game_economy.personal_coin_hunter_task_claims_v1 where player='${ranked}'`)).rows[0].count,1);
    await db.exec(migration('20261230000000_coin_hunter_verified_coin.sql'));
    await db.exec(`set test.actor='${users.migrated}';set role authenticated`);
    const catchOff=(await db.query(`select public.game_personal_coin_hunter_run_start_v2('10000000-0000-4000-8000-000000000101') as result`)).rows[0].result;
    assert.equal(catchOff.enabled,false,'verified coin task remains off by default');
    await db.exec('reset role;update game_economy.personal_coin_hunter_catch_rules_v2 set enabled=true');
    await db.exec(`set test.actor='${users.migrated}';set role authenticated`);
    const catchBefore=(await db.query('select public.game_personal_coin_hunter_tasks_status_v2() as result')).rows[0].result;
    assert.equal(catchBefore.enabled,true);assert.equal(catchBefore.qualified_runs_today,0);
    const missRun=(await db.query(`select public.game_personal_coin_hunter_run_start_v2('10000000-0000-4000-8000-000000000102') as result`)).rows[0].result;
    assert.equal(missRun.coin_challenge.target_x,674);assert.equal(missRun.coin_challenge.target_y,356);
    for(let sequence=1;sequence<=3;sequence++){
      await db.exec(`reset role;update game_economy.personal_coin_hunter_runs_v1 set started_at=clock_timestamp()-interval '2 seconds' where run_id='${missRun.run_id}';set test.actor='${users.migrated}';set role authenticated`);
      const action=(await db.query(`select public.game_personal_coin_hunter_run_action_v2('${missRun.run_id}',${sequence},'jump') as result`)).rows[0].result;
      assert.equal(action.coin_caught,false,'near-miss jump trajectory does not collect the server coin');
      if(sequence<3)await delay(120);
    }
    await db.exec(`reset role;update game_economy.personal_coin_hunter_runs_v1 set started_at=clock_timestamp()-interval '16 seconds' where run_id='${missRun.run_id}';set test.actor='${users.migrated}';set role authenticated`);
    const missFinish=(await db.query(`select public.game_personal_coin_hunter_run_finish_v2('${missRun.run_id}') as result`)).rows[0].result;
    assert.equal(missFinish.qualified,false);assert.equal(missFinish.coin_caught,false,'a run with no verified pickup cannot qualify');
    await assert.rejects(db.query('select public.game_personal_claim_coin_hunter_task_v1()'),error=>error.code==='22023','daily reward is blocked without a caught-coin run');
    const catchRun=(await db.query(`select public.game_personal_coin_hunter_run_start_v2('10000000-0000-4000-8000-000000000103') as result`)).rows[0].result;
    for(let sequence=1;sequence<=3;sequence++){
      const offset=sequence===1?'3 seconds':(sequence===2?'3.12 seconds':'3.75 seconds');
      await db.exec(`reset role;update game_economy.personal_coin_hunter_runs_v1 set started_at=clock_timestamp()-interval '${offset}' where run_id='${catchRun.run_id}';set test.actor='${users.migrated}';set role authenticated`);
      const action=(await db.query(`select public.game_personal_coin_hunter_run_action_v2('${catchRun.run_id}',${sequence},'jump') as result`)).rows[0].result;
      if(sequence<3){assert.equal(action.coin_caught,false);await delay(120);}else{
        assert.equal(action.coin_caught,true,'server calculates runner/coin overlap from its received jump timestamp');
        assert.equal(action.coin_caught_now,true);assert.equal(action.coin_hit_sequence,3);
        assert.equal((await db.query(`select public.game_personal_coin_hunter_run_action_v2('${catchRun.run_id}',3,'jump') as result`)).rows[0].result.coin_caught,true,'action replay preserves the same server pickup');
      }
    }
    await db.exec(`reset role;update game_economy.personal_coin_hunter_runs_v1 set started_at=clock_timestamp()-interval '16 seconds' where run_id='${catchRun.run_id}';set test.actor='${users.migrated}';set role authenticated`);
    const caughtFinish=(await db.query(`select public.game_personal_coin_hunter_run_finish_v2('${catchRun.run_id}') as result`)).rows[0].result;
    assert.equal(caughtFinish.qualified,true);assert.equal(caughtFinish.coin_caught,true);
    const catchStatus=(await db.query('select public.game_personal_coin_hunter_tasks_status_v2() as result')).rows[0].result;
    assert.equal(catchStatus.qualified_runs_today,1,'task status counts only server-verified catches');
    const catchBalanceBefore=BigInt(catchStatus.balance);
    const catchClaim=(await db.query('select public.game_personal_claim_coin_hunter_task_v1() as result')).rows[0].result;
    assert.equal(catchClaim.reward_coins,catchStatus.reward);assert.equal(catchClaim.base_reward_coins,200);
    assert.equal(BigInt(catchClaim.balance),catchBalanceBefore+BigInt(catchStatus.reward));
    const catchReplay=(await db.query('select public.game_personal_claim_coin_hunter_task_v1() as result')).rows[0].result;
    assert.equal(catchReplay.replayed,true);assert.equal(catchReplay.reward_coins,catchStatus.reward);
    await db.exec('reset role');
    assert.equal(BigInt((await db.query(`select balance from game_economy.personal_wallet_bigint where player='${users.migrated}'`)).rows[0].balance),catchBalanceBefore+BigInt(catchStatus.reward),'verified-catch reward is credited once');
    await db.exec(migration('20261228000000_personal_tower_guard_wave_validator.sql'));
    const towerStartNonce='10000000-0000-4000-8000-000000000084';
    await db.exec(`set test.actor='${ranked}';set role authenticated`);
    const disabledTower=(await db.query(`select public.game_personal_tower_guard_wave_start_v1('${towerStartNonce}') as result`)).rows[0].result;
    assert.equal(disabledTower.enabled,false,'Tower Guard validator starts disabled');
    await db.exec('reset role;update game_economy.personal_tower_guard_rules_v1 set enabled=true');
    await db.exec(`set test.actor='${ranked}';set role authenticated`);
    const tower=(await db.query(`select public.game_personal_tower_guard_wave_start_v1('${towerStartNonce}') as result`)).rows[0].result;
    assert.equal(tower.enabled,true);assert.equal(tower.rules_version,1);assert.equal(tower.wave.length,4);
    assert.equal((await db.query(`select public.game_personal_tower_guard_wave_start_v1('${towerStartNonce}') as result`)).rows[0].result.replayed,true,'same start nonce returns the issued deterministic wave');
    await assert.rejects(db.query(`select public.game_personal_tower_guard_wave_action_v1('${tower.challenge_id}',1,400,120)`),error=>error.code==='22023','out-of-field action is rejected');
    const earlyFinish=(await db.query(`select public.game_personal_tower_guard_wave_finish_v1('${tower.challenge_id}') as result`)).rows[0].result;
    assert.equal(earlyFinish.finished,false);assert.equal(earlyFinish.qualified,false,'client cannot claim a win before server wave end');
    await db.exec(`set test.actor='${users.migrated}';set role authenticated`);
    await assert.rejects(db.query(`select public.game_personal_tower_guard_wave_action_v1('${tower.challenge_id}',1,195,342)`),error=>error.code==='22023','challenge is isolated to its Google owner');
    await db.exec(`set test.actor='${ranked}';set role authenticated`);
    const shardOne=tower.wave[0],pointOne=towerPoint(shardOne,1400);
    await db.exec(`reset role;update game_economy.personal_tower_guard_runs_v1 set started_at=clock_timestamp()-interval '1.4 seconds' where challenge_id='${tower.challenge_id}'`);
    await db.exec(`set test.actor='${ranked}';set role authenticated`);
    const hitOne=(await db.query(`select public.game_personal_tower_guard_wave_action_v1('${tower.challenge_id}',1,${pointOne.x},${pointOne.y}) as result`)).rows[0].result;
    assert.equal(hitOne.hit,true,'server recomputes the current Bézier hit position');
    assert.equal((await db.query(`select public.game_personal_tower_guard_wave_action_v1('${tower.challenge_id}',1,${pointOne.x},${pointOne.y}) as result`)).rows[0].result.replayed,true,'action replay does not destroy another shard');
    await assert.rejects(db.query(`select public.game_personal_tower_guard_wave_action_v1('${tower.challenge_id}',1,${pointOne.x+2},${pointOne.y})`),error=>error.code==='22023','reused sequence cannot change coordinates');
    const shardTwo=tower.wave[1],pointTwo=towerPoint(shardTwo,3400);
    await db.exec(`reset role;update game_economy.personal_tower_guard_runs_v1 set started_at=clock_timestamp()-interval '3.4 seconds' where challenge_id='${tower.challenge_id}'`);
    await db.exec(`set test.actor='${ranked}';set role authenticated`);
    const hitTwo=(await db.query(`select public.game_personal_tower_guard_wave_action_v1('${tower.challenge_id}',2,${pointTwo.x},${pointTwo.y}) as result`)).rows[0].result;
    assert.equal(hitTwo.hit,true);assert.equal(hitTwo.shards_destroyed,2);
    await db.exec(`reset role;update game_economy.personal_tower_guard_runs_v1 set started_at=clock_timestamp()-interval '10 seconds' where challenge_id='${tower.challenge_id}'`);
    await db.exec(`set test.actor='${ranked}';set role authenticated`);
    const towerWin=(await db.query(`select public.game_personal_tower_guard_wave_finish_v1('${tower.challenge_id}') as result`)).rows[0].result;
    assert.equal(towerWin.qualified,true);assert.equal(towerWin.lives,1);assert.equal(towerWin.reward_enabled,false);assert.equal(towerWin.reward,0,'validator produces no wallet reward');
    assert.equal((await db.query(`select public.game_personal_tower_guard_wave_finish_v1('${tower.challenge_id}') as result`)).rows[0].result.replayed,true,'finished result is immutable on replay');
    const falseWin=(await db.query(`select public.game_personal_tower_guard_wave_start_v1('10000000-0000-4000-8000-000000000085') as result`)).rows[0].result;
    await db.exec(`reset role;update game_economy.personal_tower_guard_runs_v1 set started_at=clock_timestamp()-interval '10 seconds' where challenge_id='${falseWin.challenge_id}'`);
    await db.exec(`set test.actor='${ranked}';set role authenticated`);
    const rejectedWin=(await db.query(`select public.game_personal_tower_guard_wave_finish_v1('${falseWin.challenge_id}') as result`)).rows[0].result;
    assert.equal(rejectedWin.qualified,false);assert.equal(rejectedWin.status,'unqualified');assert.equal(rejectedWin.lives,0,'four server-timed impacts defeat a false-win attempt');
    const expiredTower=(await db.query(`select public.game_personal_tower_guard_wave_start_v1('10000000-0000-4000-8000-000000000086') as result`)).rows[0].result;
    await db.exec(`reset role;update game_economy.personal_tower_guard_runs_v1 set expires_at=clock_timestamp()-interval '1 second' where challenge_id='${expiredTower.challenge_id}'`);
    await db.exec(`set test.actor='${ranked}';set role authenticated`);
    const expiredAction=(await db.query(`select public.game_personal_tower_guard_wave_action_v1('${expiredTower.challenge_id}',1,195,342) as result`)).rows[0].result;
    assert.equal(expiredAction.expired,true);
    const expiredResult=(await db.query(`select public.game_personal_tower_guard_wave_finish_v1('${expiredTower.challenge_id}') as result`)).rows[0].result;
    assert.equal(expiredResult.status,'expired');assert.equal(expiredResult.qualified,false);
    await db.exec('reset role;set role authenticated');
    await assert.rejects(db.query(`select * from game_economy.personal_tower_guard_actions_v1`),error=>error.code==='42501','raw wave/action journal is not client-readable');
    await db.exec('reset role');
    assert.equal((await db.query(`select count(*)::integer from game_economy.personal_wallet_bigint_operations where player='${ranked}' and reward_category='minigame'`)).rows[0].count,1,'Tower Guard validation creates no reward credit');
    await db.exec(migration('20261229000000_personal_tower_guard_daily_reward.sql'));
    await db.exec(`set test.actor='${ranked}';set role authenticated`);
    const towerStatusOff=(await db.query(`select public.game_personal_tower_guard_task_status_v2() as result`)).rows[0].result;
    assert.equal(towerStatusOff.enabled,false,'Tower Guard and its payout stay disabled after adding reward support');
    const towerStartOff=(await db.query(`select public.game_personal_tower_guard_wave_start_v2('10000000-0000-4000-8000-000000000087') as result`)).rows[0].result;
    assert.equal(towerStartOff.enabled,false,'disabled test/prod config cannot start a reward wave');
    await db.exec(`reset role;update game_economy.personal_tower_guard_rules_v1 set enabled=true,reward_enabled=true`);
    await db.exec(`set test.actor='${ranked}';set role authenticated`);
    const towerBefore=BigInt(towerStatusOff.balance);
    const paidTower=(await db.query(`select public.game_personal_tower_guard_wave_start_v2('10000000-0000-4000-8000-000000000088') as result`)).rows[0].result;
    assert.equal(paidTower.enabled,true);assert.equal(paidTower.reward_enabled,true);assert.equal(paidTower.wave.length,4);
    const paidTowerRetry=(await db.query(`select public.game_personal_tower_guard_wave_start_v2('10000000-0000-4000-8000-000000000088') as result`)).rows[0].result;
    assert.equal(paidTowerRetry.challenge_id,paidTower.challenge_id);assert.equal(paidTowerRetry.replayed,true,'same start nonce reuses issued schedule');
    const paidPointOne=towerPoint(paidTower.wave[0],1400);
    await db.exec(`reset role;update game_economy.personal_tower_guard_runs_v1 set started_at=clock_timestamp()-interval '1.4 seconds' where challenge_id='${paidTower.challenge_id}'`);
    await db.exec(`set test.actor='${ranked}';set role authenticated`);
    const paidHitOne=(await db.query(`select public.game_personal_tower_guard_wave_action_v2('${paidTower.challenge_id}',1,${paidPointOne.x},${paidPointOne.y}) as result`)).rows[0].result;
    assert.equal(paidHitOne.hit,true);assert.equal(Number.isInteger(paidHitOne.elapsed_ms),true,'action response returns server elapsed time for visual synchronization');
    const paidPointTwo=towerPoint(paidTower.wave[1],3400);
    await db.exec(`reset role;update game_economy.personal_tower_guard_runs_v1 set started_at=clock_timestamp()-interval '3.4 seconds' where challenge_id='${paidTower.challenge_id}'`);
    await db.exec(`set test.actor='${ranked}';set role authenticated`);
    const paidHitTwo=(await db.query(`select public.game_personal_tower_guard_wave_action_v2('${paidTower.challenge_id}',2,${paidPointTwo.x},${paidPointTwo.y}) as result`)).rows[0].result;
    assert.equal(paidHitTwo.hit,true);
    const resumedPaidTower=(await db.query(`select public.game_personal_tower_guard_wave_start_v2('10000000-0000-4000-8000-000000000088') as result`)).rows[0].result;
    assert.equal(resumedPaidTower.replayed,true);
    assert.equal(resumedPaidTower.action_count,2,'resumed run exposes the server-confirmed action sequence');
    assert.equal(resumedPaidTower.shards_destroyed,2);
    assert.equal(resumedPaidTower.lives,3);
    assert.equal(resumedPaidTower.shard_state.filter(shard=>shard.status==='destroyed').length,2,
      'resume snapshot identifies the shards already destroyed on the server');
    assert.equal(resumedPaidTower.action_state.length,2,'resume snapshot includes confirmed action history');
    await db.exec(`reset role;update game_economy.personal_tower_guard_runs_v1 set started_at=clock_timestamp()-interval '10 seconds' where challenge_id='${paidTower.challenge_id}'`);
    await db.exec(`set test.actor='${users.migrated}';set role authenticated`);
    await assert.rejects(db.query(`select public.game_personal_tower_guard_wave_finish_v2('${paidTower.challenge_id}')`),error=>error.code==='22023','another account cannot finish or claim this wave');
    await db.exec(`set test.actor='${ranked}';set role authenticated`);
    const paidFinish=(await db.query(`select public.game_personal_tower_guard_wave_finish_v2('${paidTower.challenge_id}') as result`)).rows[0].result;
    assert.equal(paidFinish.qualified,true);assert.equal(paidFinish.claimed,true);assert.equal(paidFinish.reward_coins,1800);assert.equal(paidFinish.reward_multiplier,9);
    assert.equal(BigInt(paidFinish.balance),towerBefore+1800n,'ranked reward is credited from the server wallet only');
    const paidReplay=(await db.query(`select public.game_personal_tower_guard_wave_finish_v2('${paidTower.challenge_id}') as result`)).rows[0].result;
    assert.equal(paidReplay.replayed,true);assert.equal(paidReplay.reward_coins,1800);assert.equal(BigInt(paidReplay.balance),towerBefore+1800n);
    const towerPaidStatus=(await db.query(`select public.game_personal_tower_guard_task_status_v2() as result`)).rows[0].result;
    assert.equal(towerPaidStatus.claimed,true);assert.equal(towerPaidStatus.qualified_waves_today,2,'status includes the earlier validator-only success but only one wave is paid');
    const secondTowerStart=(await db.query(`select public.game_personal_tower_guard_wave_start_v2('10000000-0000-4000-8000-000000000089') as result`)).rows[0].result;
    assert.equal(secondTowerStart.error,'daily_task_already_claimed','daily award is limited to one completed wave');
    await db.exec('reset role');
    assert.equal((await db.query(`select count(*)::integer from game_economy.personal_tower_guard_daily_claims_v1 where player='${ranked}'`)).rows[0].count,1);
    assert.equal((await db.query(`select count(*)::integer from game_economy.personal_wallet_bigint_operations where player='${ranked}' and reward_category='minigame'`)).rows[0].count,2,'one Coin Hunter and one Tower Guard ledger credit');
    await db.exec(`set test.actor='${users.migrated}';set role authenticated`);
    const losingTower=(await db.query(`select public.game_personal_tower_guard_wave_start_v2('10000000-0000-4000-8000-000000000090') as result`)).rows[0].result;
    const loserStatusBefore=(await db.query(`select public.game_personal_tower_guard_task_status_v2() as result`)).rows[0].result;
    const loserBefore=BigInt(loserStatusBefore.balance);
    await db.exec(`reset role;update game_economy.personal_tower_guard_runs_v1 set started_at=clock_timestamp()-interval '10 seconds' where challenge_id='${losingTower.challenge_id}'`);
    await db.exec(`set test.actor='${users.migrated}';set role authenticated`);
    const losingFinish=(await db.query(`select public.game_personal_tower_guard_wave_finish_v2('${losingTower.challenge_id}') as result`)).rows[0].result;
    assert.equal(losingFinish.qualified,false);assert.equal(losingFinish.reward_coins,0,'a failed wave earns no payout');
    const loserStatusAfter=(await db.query(`select public.game_personal_tower_guard_task_status_v2() as result`)).rows[0].result;
    assert.equal(BigInt(loserStatusAfter.balance),loserBefore);
    const expiredPaidTower=(await db.query(`select public.game_personal_tower_guard_wave_start_v2('10000000-0000-4000-8000-000000000091') as result`)).rows[0].result;
    await db.exec(`reset role;update game_economy.personal_tower_guard_runs_v1 set expires_at=clock_timestamp()-interval '1 second' where challenge_id='${expiredPaidTower.challenge_id}'`);
    await db.exec(`set test.actor='${users.migrated}';set role authenticated`);
    const timedOutTower=(await db.query(`select public.game_personal_tower_guard_wave_finish_v2('${expiredPaidTower.challenge_id}') as result`)).rows[0].result;
    assert.equal(timedOutTower.status,'expired');assert.equal(timedOutTower.reward_coins,0,'expired wave earns no payout');
    await db.exec('reset role');
    assert.equal((await db.query(`select count(*)::integer from game_economy.personal_tower_guard_daily_claims_v1 where player='${users.migrated}'`)).rows[0].count,0);
    await db.exec('set role authenticated');
    await assert.rejects(db.query(`select * from game_economy.personal_tower_guard_daily_claims_v1`),error=>error.code==='42501','daily Tower Guard receipts are private');
    await db.exec('reset role');
    await db.exec("set game.personal_energy_v3='off'");
    await db.exec(migration('20270107000000_personal_tap_batches.sql'));
    const batchPlayer = '00000000-0000-4000-8000-000000000075';
    const batchIds = Array.from({length:10},(_,i)=>'20000000-0000-4000-8000-'+String(i+1).padStart(12,'0'));
    const moreIds = batchIds.map(id=>id.replace('20000000','30000000'));
    await db.exec(`insert into auth.users(id,email_confirmed_at) values('${batchPlayer}',now());
      insert into public.city_members(user_id,city) values('${batchPlayer}','Tap Alpha');
      insert into game_economy.personal_wallet_bigint(player,balance,imported_legacy_coins) values('${batchPlayer}',0,0);
      set test.actor='${batchPlayer}';set role authenticated`);
    const batch = async (city, ids) => (await db.query('select public.city_record_confirmed_taps_v4($1,$2::uuid[]) as result',[city,ids])).rows[0].result;
    await assert.rejects(batch('tap-beta',batchIds),e=>e.code==='42501');
    await assert.rejects(batch('tap-alpha',[...batchIds,moreIds[0]]),e=>e.code==='22023');
    await assert.rejects(batch('tap-alpha',[batchIds[0],batchIds[0]]),e=>e.code==='22023');
    await assert.rejects(batch('tap-alpha',batchIds), /Server energy is active/);
    await db.exec('reset role');
    await db.exec(migration('20270108000000_personal_tap_human_rate.sql'));
    await db.exec(migration('20270109000000_fix_batch_tap_energy_guard.sql'));
    // Install the exact production supercoin wallet and receipt trigger without unrelated exchange setup.
    const superSQL = migration('20270106000000_city_super_exchange.sql');
    await db.exec(superSQL.slice(superSQL.indexOf('create table game_economy.server_super_coin_wallet_v1'),superSQL.indexOf('create table game_economy.city_super_exchange_receipts_v1')));
    await db.exec(superSQL.slice(superSQL.indexOf('create function game_economy.credit_super_coin_for_confirmed_tap_v1'),superSQL.indexOf('create table game_economy.legacy_super_coin_retirements_v1')));
    await db.exec(migration('20270110000000_tap_batch_supercoin_balance.sql'));
    await db.exec('set role authenticated');
    const firstBatch=await batch('tap-alpha',batchIds);
    assert.deepEqual(firstBatch.confirmed,batchIds);
    assert.equal(firstBatch.accepted,10);
    assert.equal(firstBatch.wallet_balance,'200');
    assert.equal(firstBatch.super_balance,'10');
    assert.equal(firstBatch.energy,390);
    assert.equal((await db.query("select current_setting('game.personal_energy_v3',true) as guard")).rows[0].guard,'off','Batch authorization cannot leak into subsequent requests');
    const oldRetry = (await db.query('select * from public.city_record_confirmed_tap_v3($1,$2)', ['tap-alpha',batchIds[0]])).rows[0];
    assert.equal(oldRetry.replayed,true,'legacy RPC must treat a batched receipt as already committed');
    assert.equal(oldRetry.wallet_balance,200);
    const replayBatch=await batch('tap-alpha',batchIds);
    assert.equal(replayBatch.accepted,0);
    assert.deepEqual(replayBatch.confirmed,batchIds);
    assert.equal(replayBatch.wallet_balance,'200');
    assert.equal(replayBatch.super_balance,'10');
    await db.exec(`reset role;update game_economy.personal_tap_batch_budget_v1 set tokens=0,seen_tap=clock_timestamp()+interval '10 seconds' where player='${batchPlayer}';update tycoon.tap_scores set last_tap=(select seen_tap from game_economy.personal_tap_batch_budget_v1 where player='${batchPlayer}') where player='${batchPlayer}';set role authenticated`);
    const limited=await batch('tap-alpha',moreIds);
    assert.equal(limited.accepted,0); assert.equal(limited.reason,'rate');
    await db.exec(`reset role;update tycoon.tap_scores set last_tap=clock_timestamp()-interval '10 seconds' where player='${batchPlayer}';
      update game_economy.personal_energy_state set energy=2,updated_at=clock_timestamp()+interval '10 seconds' where player='${batchPlayer}';set role authenticated`);
    const partial=await batch('tap-alpha',moreIds);
    assert.deepEqual(partial.confirmed,moreIds.slice(0,2)); assert.equal(partial.reason,'energy'); assert.equal(partial.wallet_balance,'240');
    assert.equal(partial.super_balance,'12');
    await db.exec('reset role');
    assert.equal((await db.query('select count(*)::int as n from game_economy.personal_tap_request_receipts where player=$1',[batchPlayer])).rows[0].n,12);
    assert.equal(Number((await db.query('select earned from public.city_contributions where player=$1 and city_id=$2',[batchPlayer,'tap-alpha'])).rows[0].earned),12);
    await db.exec(`update tycoon.tap_scores set day_taps=10000 where player='${batchPlayer}';set role authenticated`);
    const dayLimit=await batch('tap-alpha',moreIds.slice(2));
    assert.equal(dayLimit.reason,'daily_limit'); assert.equal(dayLimit.accepted,0);
    await db.exec(`reset role;set test.actor='${users.migrated}';set role authenticated`);
    const isolation=await batch('tap-alpha',batchIds);
    assert.equal(isolation.confirmed.length,isolation.accepted,'another account cannot replay this player receipts');
    await db.exec('reset role;set role anon');
    await assert.rejects(batch('tap-alpha',batchIds),e=>e.code==='42501');
    await db.exec('reset role');
    console.log('PASS tap batch: ten per call, replay, energy, daily/rate guards, city credit and account isolation');
    // The deployed rate migration permits a brief human-speed run, using only the server clock.
    await db.exec(`reset role;set test.actor='${batchPlayer}';
      update game_economy.personal_tap_batch_budget_v1 set tokens=0,seen_tap=clock_timestamp()-interval '550ms' where player='${batchPlayer}';
      update tycoon.tap_scores set day_taps=12,last_tap=(select seen_tap from game_economy.personal_tap_batch_budget_v1 where player='${batchPlayer}') where player='${batchPlayer}';
      update game_economy.personal_energy_state set energy=100,updated_at=clock_timestamp()+interval '10 seconds' where player='${batchPlayer}';
      set role authenticated`);
    const fast = await batch('tap-alpha',moreIds.slice(2));
    assert(fast.accepted>=5 && fast.accepted<8,'550ms must replenish about five credits, never blindly accept the whole burst: '+JSON.stringify(fast));
    assert.equal(fast.reason,'rate');
    assert.equal(Number(fast.wallet_balance),240+fast.accepted*20);
    await db.exec('reset role');
    console.log('PASS human-rate policy: server clock admits fast taps and withholds excess, with wallet credit only for accepted taps');
    console.log('PASS wallet/rank tasks, Coin Hunter verified one-coin catch/near-miss and payout, Tower Guard win/loss/expiry, rank-scaled one-per-day award, account isolation, replay, and default-off configuration');
  } finally {
    await db.close();
  }
}

main().catch(error => { console.error(error); process.exitCode = 1; });
