const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { PGlite } = require('@electric-sql/pglite');

async function main() {
  const db = new PGlite();
  const a = '00000000-0000-4000-8000-000000000091';
  const b = '00000000-0000-4000-8000-000000000092';
  const request = n => `10000000-0000-4000-8000-${String(n).padStart(12,'0')}`;
  try {
    await db.exec(`create role anon;create role authenticated;create role service_role;
      create schema auth;create schema tycoon;create schema game_economy;
      create table auth.users(id uuid primary key);
      create function auth.uid() returns uuid language sql stable as $$select current_setting('test.actor')::uuid$$;
      create function auth.jwt() returns jsonb language sql stable as $$select '{"app_metadata":{"provider":"google"}}'::jsonb$$;
      create function public.game_assert_gameplay_allowed() returns void language plpgsql as $$begin
        if coalesce(current_setting('test.sanctioned',true),'')='yes' then raise exception 'sanctioned' using errcode='42501';end if;end$$;
      create table tycoon.wallets(player uuid primary key references auth.users(id) on delete cascade,coins integer not null default 0,materials integer not null default 0);
      insert into auth.users values('${a}'),('${b}');
      insert into tycoon.wallets(player,coins) values('${a}',100000),('${b}',1000);`);
    const bigintMigration = fs.readFileSync(path.join(__dirname, '../migrations/20261216000000_personal_wallet_bigint.sql'), 'utf8');
    const migration = fs.readFileSync(path.join(__dirname, '../migrations/20270103000000_personal_income_upgrade.sql'), 'utf8');
    await db.exec(bigintMigration);
    await db.exec(`insert into game_economy.personal_wallet_bigint_ready_players(player) values('${a}'),('${b}');
      set role service_role;select game_economy.migrate_personal_wallet_bigint_v1('${a}');select game_economy.migrate_personal_wallet_bigint_v1('${b}');reset role;`);
    await db.exec(migration);
    await db.exec(fs.readFileSync(path.join(__dirname,'../migrations/20270119000000_personal_development_income.sql'),'utf8'));
    const call = async (actor, action, req) => {
      await db.exec(`reset role;set test.actor='${actor}';set test.sanctioned='no';set role authenticated`);
      return (await db.query(`select public.game_personal_income_upgrade_action_v1('${action}','${req}') result`)).rows[0].result;
    };
    await db.exec(`set test.actor='${a}';set test.sanctioned='no';set role authenticated`);
    const disabled = (await db.query('select public.game_personal_income_upgrade_status_v1() result')).rows[0].result;
    assert.equal(disabled.enabled,false,'opt-in remains off by default');
    assert.equal((await call(a,'purchase',request(1))).enabled,false,'inactive bigint cohort cannot use the new purchase route');
    await db.exec('reset role;update game_economy.personal_wallet_bigint_rollout set enabled=true,legacy_writers_fenced=true');
    await db.exec(`set test.actor='${a}';set test.sanctioned='no';set role authenticated`);
    const clean = (await db.query('select public.game_personal_income_upgrade_status_v1() result')).rows[0].result;
    assert.equal(clean.level,0,'new server profile starts at level zero; no local upgrade is imported');
    assert.equal(clean.income_per_hour,0);
    assert.equal(clean.next_price,3600);
    assert.equal(clean.claimable,0);
    await assert.rejects(db.query(`select * from game_economy.personal_income_upgrade_state_v1`),e=>e.code==='42501','upgrade state remains private');
    const first = await call(a,'purchase',request(2));
    assert.equal(first.level,1);
    assert.equal(first.charged,3600);
    assert.equal(first.income_per_hour,3600,'level one reproduces one coin per second');
    assert.equal(String(first.balance),'96400');
    const replay = await call(a,'purchase',request(2));
    assert.equal(replay.replayed,true);
    assert.equal(String(replay.balance),'96400','purchase replay cannot debit twice');
    await assert.rejects(call(a,'settle',request(2)),e=>e.code==='22023','nonce cannot be reused for another action');
    await assert.rejects(db.query(`select public.game_personal_income_upgrade_action_v1('purchase','${request(3)}',3600,1)`),e=>e.code==='42883','client cannot supply price or level');
    await assert.rejects(call(b,'purchase',request(4)),e=>e.code==='23514','insufficient server balance rejects purchase');
    await db.exec(`reset role;update game_economy.personal_income_upgrade_state_v1 set last_settled_at=clock_timestamp()-interval '1 hour'-interval '5 milliseconds' where player='${a}'`);
    const second = await call(a,'purchase',request(5));
    assert.equal(second.level,2);
    assert.equal(second.charged,4032,'next price follows Economy.price(3600, level)');
    assert.equal(second.income_per_hour,7200);
    assert.ok(second.claimable>=3600 && second.claimable<=3601,'old level accrual is settled before the level changes');
    assert.equal(String(second.balance),'92368');
    await db.exec(`reset role;update game_economy.personal_income_upgrade_state_v1 set last_settled_at=clock_timestamp()-interval '1 hour' where player='${a}'`);
    const claimed = await call(a,'settle',request(6));
    assert.ok(claimed.credited>=10800 && claimed.credited<=10802,'claim combines preserved old-level amount with the new server rate');
    const replayClaim = await call(a,'settle',request(6));
    assert.equal(replayClaim.replayed,true);
    assert.equal(replayClaim.credited,claimed.credited);
    assert.equal(String(replayClaim.balance),String(claimed.balance),'income replay does not credit twice');
    await db.exec("reset role;update game_economy.personal_income_upgrade_state_v1 set fractional_numerator=250000,last_settled_at=clock_timestamp()-interval '1 second' where player='"+a+"'");
    const tick = await call(a,'settle',request(60));
    assert.equal(Number(tick.credited),2);
    assert.equal(Number(tick.balance),Number(claimed.balance)+2);
    assert.equal((await call(a,'settle',request(60))).balance,tick.balance);
    await db.exec('reset role');
    const remainder = await db.query('select fractional_numerator from game_economy.personal_income_upgrade_state_v1 where player=$1',[a]);
    assert.ok(Number(remainder.rows[0].fractional_numerator)>=250000);
    await db.exec(`reset role;update game_economy.personal_income_upgrade_state_v1 set last_settled_at=clock_timestamp()-interval '3 hours' where player='${a}'`);
    const capped = await call(a,'settle',request(7));
    assert.ok(capped.credited>=14400 && capped.credited<=14402,'server settlement preserves the existing two-hour offline cap');
    await db.exec(`reset role;update game_economy.personal_income_upgrade_state_v1 set level=20 where player='${a}'`);
    const maxed = (await db.query('select public.game_personal_income_upgrade_status_v1() result')).rows[0].result;
    assert.equal(maxed.level,20);
    assert.equal(maxed.next_price,0);
    await assert.rejects(call(a,'purchase',request(8)),e=>e.code==='22023','server enforces maximum upgrade level');
    await db.exec(`reset role;set test.actor='${b}';set role authenticated`);
    const other = (await db.query('select public.game_personal_income_upgrade_status_v1() result')).rows[0].result;
    assert.equal(other.level,0,'another player sees only their own new state');
    await assert.rejects(db.query(`update game_economy.personal_income_upgrade_state_v1 set level=20 where player='${b}'`),e=>e.code==='42501','clients cannot change a level directly');
    const dev = (i,n=0,owner=a) => `dev:${i}:${n}:${owner}`;
    assert.deepEqual(other.development.levels,[0,0,0,0]);
    await assert.rejects(call(b,dev(0),request(31)),e=>e.code==='22023');
    await assert.rejects(call(b,dev(0,0,b),request(31)),e=>e.code==='23514');
    await db.exec(`reset role;
      update game_economy.personal_wallet_bigint set balance=100000000 where player='${a}';
      update game_economy.personal_income_upgrade_state_v1 set level=1,pending_coins=0,
        fractional_numerator=0,last_settled_at=clock_timestamp()-interval '1 hour' where player='${a}'`);
    const firstDev = await call(a,dev(0),request(31));
    assert.equal(firstDev.balance,99680000);
    assert.ok(firstDev.claimable>=3600 && firstDev.claimable<=3601);
    assert.equal((await call(a,dev(0),request(31))).balance,firstDev.balance);
    await assert.rejects(call(a,dev(1),request(31)),e=>e.code==='22023');
    await assert.rejects(call(a,dev(0),request(32)),e=>e.code==='22023');
    for (let i=0;i<4;i++) {
      for (let n=i===0?1:0;n<10;n++) {
        const r=await call(a,dev(i,n),request(100+i*10+n));
        assert.equal(r.charged,Math.round([320000,500000,420000,250000][i]*(1+.12*n+.008*n*(n-1))));
        assert.equal(r.development.rates[i],Math.round([8000,12000,10000,6000][i]*(n+1)*(1+.02*n)));
        assert.equal(r.development.levels[i],n+1);
        if(n===9) assert.equal(r.development.prices[i],0);
      }
      await assert.rejects(call(a,dev(i,9),request(150+i)),e=>e.code==='22023');
    }
    await db.exec(`reset role;update game_economy.personal_income_upgrade_state_v1
      set pending_coins=0,fractional_numerator=0,division_remainder=0,last_settled_at=clock_timestamp()-interval '6 hours'
      where player='${a}'`);
    const payout=await call(a,'settle',request(160));
    assert.equal(payout.credited,2*(3600+424800));
    assert.equal((await call(a,'settle',request(160))).balance,payout.balance);
    assert.ok((await call(a,'settle',request(161))).credited<500);
    console.log('PASS development: 4 x 10 levels, owner, stale quote, replay, cap and shared payout');
    console.log('PASS personal income upgrade: disabled rollout, clean level zero, exact Economy price/rate, old-rate settlement, 2-hour cap, insufficient funds, nonce replay/conflict, max level, privacy and player isolation');
  } finally {
    await db.close();
  }
}

main().catch(error=>{console.error(error);process.exitCode=1;});
