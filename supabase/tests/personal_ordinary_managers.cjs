const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { PGlite } = require('@electric-sql/pglite');

async function main() {
  const db = new PGlite();
  const a = '00000000-0000-4000-8000-000000000001';
  const b = '00000000-0000-4000-8000-000000000002';
  const c = '00000000-0000-4000-8000-000000000003';
  const legacy = '00000000-0000-4000-8000-000000000004';
  const request = n => `10000000-0000-4000-8000-${String(n).padStart(12,'0')}`;
  try {
    await db.exec(`create role anon;create role authenticated;create role service_role;
      create schema auth;create schema tycoon;create schema game_economy;
      create table auth.users(id uuid primary key);
      create function auth.uid() returns uuid language sql stable as $$select current_setting('test.actor')::uuid$$;
      create function auth.jwt() returns jsonb language sql stable as $$select '{"app_metadata":{"provider":"google"}}'::jsonb$$;
      create function public.game_assert_gameplay_allowed() returns void language plpgsql as $$begin
        if coalesce(current_setting('test.sanctioned',true),'')='yes' then raise exception 'sanctioned' using errcode='42501';end if;end$$;
      create table tycoon.wallets(player uuid primary key references auth.users(id),coins integer not null default 0,materials integer not null default 0);
      insert into auth.users values('${a}'),('${b}'),('${c}'),('${legacy}');
      insert into tycoon.wallets(player,coins) values('${a}',1000000),('${b}',5000),('${c}',50000),('${legacy}',1000);`);
    const bigintMigration = fs.readFileSync(path.join(__dirname, '../migrations/20261216000000_personal_wallet_bigint.sql'), 'utf8');
    const managerMigration = fs.readFileSync(path.join(__dirname, '../migrations/20270102000000_personal_ordinary_managers.sql'), 'utf8');
    await db.exec(bigintMigration);
    await db.exec(`insert into game_economy.personal_wallet_bigint_ready_players(player) values('${a}'),('${b}'),('${c}');set role service_role;
      select game_economy.migrate_personal_wallet_bigint_v1('${a}');select game_economy.migrate_personal_wallet_bigint_v1('${b}');select game_economy.migrate_personal_wallet_bigint_v1('${c}');reset role;
      update game_economy.personal_wallet_bigint_rollout set enabled=true,legacy_writers_fenced=true;`);
    await db.exec(`create table tycoon.tap_scores(player uuid primary key references auth.users(id),taps bigint not null default 0,earned bigint not null default 0);
      insert into tycoon.tap_scores values('${a}',999,999),('${b}',1000,1000),('${c}',0,0);`);
    await db.exec(managerMigration);
    const call = async (actor, action, req) => {
      await db.exec(`reset role;set test.actor='${actor}';set test.sanctioned='no';set role authenticated`);
      return (await db.query(`select public.game_personal_ordinary_managers_action_v1('${action}','${req}') result`)).rows[0].result;
    };
    await db.exec(`update game_economy.personal_wallet_bigint_rollout set enabled=false;set test.actor='${a}';set role authenticated`);
    const disabled = (await db.query('select public.game_personal_ordinary_managers_status_v1() result')).rows[0].result;
    assert.equal(disabled.enabled,false,'new manager contour stays off when the wallet rollout is off');
    assert.equal((await call(a,'hire',request(1))).enabled,false);
    await db.exec('reset role;update game_economy.personal_wallet_bigint_rollout set enabled=true');
    await db.exec(`set test.actor='${a}';set role authenticated`);
    const status = (await db.query('select public.game_personal_ordinary_managers_status_v1() result')).rows[0].result;
    assert.equal(status.manager_count,0,'legacy local manager count is never imported');
    assert.equal(status.confirmed_taps,999,'tap gate reads the trusted server score');
    assert.equal(status.next_price,10000);
    await assert.rejects(call(a,'hire',request(2)),e=>e.code==='22023','999 confirmed taps cannot hire');
    await db.exec(`reset role;update tycoon.tap_scores set taps=1000 where player='${a}'`);
    const hired1=await call(a,'hire',request(3));
    assert.equal(hired1.manager_count,1);
    assert.equal(hired1.confirmed_taps,1000);
    assert.equal(hired1.price,10000);
    assert.equal(hired1.charged,10000);
    assert.equal(String(hired1.balance),'990000');
    assert.equal(hired1.hourly_rate,120);
    const replayHire=await call(a,'hire',request(3));
    assert.equal(replayHire.replayed,true);
    assert.equal(String(replayHire.balance),'990000');
    await assert.rejects(call(a,'claim',request(3)),e=>e.code==='22023','a hire nonce cannot be reused for an income claim');
    await assert.rejects(db.query(`select public.game_personal_ordinary_managers_action_v1('hire','${request(4)}',123)`),e=>e.code==='42883','client API accepts no manager count or price');

    await db.exec(`reset role;update game_economy.personal_ordinary_manager_state_v1 set last_settled_at=clock_timestamp()-interval '1 hour',last_claim_at=clock_timestamp()-interval '1 hour' where player='${a}';
      update tycoon.tap_scores set taps=2000 where player='${a}'`);
    const hired2=await call(a,'hire',request(5));
    assert.equal(hired2.manager_count,2);
    assert.equal(hired2.price,40000,'next manager price is next_count squared times 10000');
    assert.equal(hired2.charged,40000);
    assert.equal(hired2.claimable,120,'previous one-hour accrual is settled at the old count before hire');
    const claim=await call(a,'claim',request(6));
    assert.equal(claim.amount,120);
    assert.equal(String(claim.balance),'950120');
    const claimReplay=await call(a,'claim',request(6));
    assert.equal(claimReplay.replayed,true);
    assert.equal(claimReplay.amount,120);
    assert.equal(String(claimReplay.balance),'950120','claim replay does not credit twice');
    const emptyClaim=await call(a,'claim',request(7));
    assert.equal(emptyClaim.amount,0);
    assert.equal(String(emptyClaim.balance),'950120');
    await db.exec(`reset role;update game_economy.personal_ordinary_manager_state_v1 set last_settled_at=clock_timestamp()-interval '1 hour',last_claim_at=clock_timestamp()-interval '1 hour' where player='${a}'`);
    const twoManagers=await call(a,'claim',request(8));
    assert.equal(twoManagers.amount,240,'two managers earn 240 per hour without rank multiplication');
    assert.equal(String(twoManagers.balance),'950360');
    await db.exec(`reset role;update game_economy.personal_ordinary_manager_state_v1 set last_settled_at=clock_timestamp()-interval '30 hours',last_claim_at=clock_timestamp()-interval '30 hours' where player='${a}'`);
    const capped=await call(a,'claim',request(9));
    assert.equal(capped.amount,5760,'income settlement is capped at 24 hours at two managers');
    assert.equal(String(capped.balance),'956120');
    await assert.rejects(call(b,'hire',request(10)),e=>e.code==='23514','server wallet balance is authoritative for hire');
    await assert.rejects(call(c,'hire',request(11)),e=>e.code==='22023','a player without server-confirmed taps cannot hire');
    await db.exec(`reset role;update game_economy.personal_ordinary_manager_state_v1 set manager_count=10 where player='${a}'`);
    await assert.rejects(call(a,'hire',request(12)),e=>e.code==='22023','server enforces maximum of 10 managers');

    await assert.rejects(db.query(`select * from game_economy.personal_ordinary_manager_state_v1`),e=>e.code==='42501','manager count state is private');
    await db.exec('reset role');
    await assert.rejects(db.query(`update tycoon.wallets set coins=coins-1 where player='${a}'`),e=>e.code==='55000','old integer RPC writes are fenced after bigint cutover');
    await db.exec(`reset role;update tycoon.wallets set coins=coins+25 where player='${legacy}'`);
    assert.equal((await db.query(`select coins from tycoon.wallets where player='${legacy}'`)).rows[0].coins,1025,'unmigrated legacy wallet remains writable');
    const ledger=(await db.query(`select operation_kind,amount,source from game_economy.personal_wallet_bigint_operations where player='${a}' order by id`)).rows;
    assert.deepEqual(ledger.map(x=>[x.operation_kind,String(x.amount),x.source]),[
      ['opening_snapshot','1000000','legacy_server_wallet'],['debit','10000','manager'],['debit','40000','manager'],
      ['credit','120','manager'],['credit','240','manager'],['credit','5760','manager']]);
    await db.exec(`create table game_economy.server_super_coin_wallet_v1(player uuid primary key references auth.users(id),balance bigint not null check(balance>=0));
      create table game_economy.personal_wallet_reward_rank(player uuid primary key,attained_rank_index smallint);
      update game_economy.personal_ordinary_manager_state_v1 set pending_coins=73,
        last_settled_at=clock_timestamp(),last_claim_at=clock_timestamp() where player='${a}';`);
    await db.exec(fs.readFileSync(path.join(__dirname,'../migrations/20270120000000_personal_workshops.sql'),'utf8'));
    const workshop=async(actor,action='status',nonce=null,slot=0,expected=0,price=0)=>{
      await db.exec(`reset role;set test.actor='${actor}';set role authenticated`);
      return (await db.query('select public.game_personal_workshops_v1($1,$2,$3,$4,$5) result',[action,nonce,slot,expected,price])).rows[0].result;
    };
    const statusNew=await workshop(a);
    assert.deepEqual(statusNew.levels,Array(10).fill(1));
    assert.equal(statusNew.legacy_due,73);
    assert.equal((await call(a,'claim',request(51))).error,'workshops_client_update_required');
    const legacyPaid=await workshop(a,'legacy',request(52));
    assert.equal(legacyPaid.amount,73);
    assert.equal((await workshop(a,'legacy',request(52))).balance,legacyPaid.balance);
    assert.equal((await workshop(a,'legacy',request(53))).amount,0);
    await assert.rejects(workshop(b,'open',request(54),0,0,10000),e=>e.code==='23514');
    await assert.rejects(workshop(c,'open',request(54),0,0,10000),e=>e.code==='22023');
    await db.exec(`reset role;insert into game_economy.personal_wallet_reward_rank values('${a}',10);
      update game_economy.personal_wallet_bigint set balance=100000000 where player='${a}';`);
    assert.equal((await workshop(a)).next_price,13310000);
    await assert.rejects(workshop(a,'open',request(55),0,10,1210000),e=>e.code==='22023');
    await workshop(a,'open',request(55),0,10,13310000);
    assert.equal((await workshop(a,'open',request(55),0,10,13310000)).replayed,true);
    await workshop(a,'open',request(56),0,11,15840000);
    await db.exec(`reset role;update game_economy.personal_workshops_v1 set levels=array_fill(5::smallint,array[12]), accrued=0,
      collected_at=clock_timestamp()-interval '30 hours',settled_at=clock_timestamp()-interval '30 hours' where player='${a}';`);
    assert.equal((await workshop(a)).daily_numerator,348000);
    assert.equal((await workshop(a,'collect',request(57))).super_balance,'5800');
    assert.equal((await workshop(a,'collect',request(57))).super_balance,'5800');
    assert.equal((await workshop(a,'collect',request(58))).amount,0);
    assert.equal((await workshop(b)).super_balance,'0');
    await db.exec(`reset role;update game_economy.personal_workshops_v1
      set levels=array[1]::smallint[],accrued=0,collected_at=clock_timestamp()-interval '12 hours',
        settled_at=clock_timestamp()-interval '12 hours' where player='${a}'`);
    const upgraded=await workshop(a,'upgrade',request(59),1,1,27500);
    assert.equal(upgraded.claimable,48,'upgrade preserves accrual at the old level');
    assert.deepEqual(upgraded.levels,[2]);
    const split=await workshop(a,'collect',request(60));
    assert.equal(split.amount,48);
    await db.exec(`reset role;update game_economy.personal_workshops_v1
       set collected_at=clock_timestamp()-interval '10 minutes',settled_at=clock_timestamp()-interval '10 minutes'
       where player='${a}'`);
    const followup=await workshop(a,'collect',request(61));
    assert.equal(followup.amount,1,'fractional remainder carries over to the next collection');
    await assert.rejects(db.query('select * from game_economy.personal_workshops_v1'),e=>e.code==='42501');
    await assert.rejects(db.query("select public.workshop_legacy_status_v1()"),e=>e.code==='42501');
    console.log('PASS workshops: lazy legacy transition, quote, rank, balance, owner, 24h cap, 5800, nonce');
    console.log('PASS ordinary managers: rollout gate, server tap threshold, exact hire curve/cap, no client count import, preserved pre-hire accrual, 24h server income cap, replay, privacy, bigint fence and legacy-account lane');
  } finally { await db.close(); }
}
main().catch(error=>{console.error(error);process.exitCode=1;});
