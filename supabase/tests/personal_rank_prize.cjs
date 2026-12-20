'use strict';
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { PGlite } = require('@electric-sql/pglite');

const a='00000000-0000-4000-8000-000000000311';
const b='00000000-0000-4000-8000-000000000312';
const mig=name=>fs.readFileSync(path.join(__dirname,'../migrations',name+'.sql'),'utf8');
async function main(){
  const db=new PGlite();
  try{
    await db.exec(`
      create role anon; create role authenticated; create role service_role;
      create schema auth; create schema tycoon; create schema game_economy;
      create table auth.users(id uuid primary key);
      create function tycoon.private_build_actor() returns uuid language sql stable as $$
        select current_setting('fixture.uid')::uuid
      $$;
      create function public.game_assert_gameplay_allowed() returns void language plpgsql stable as $$ begin null; end $$;
      create table game_economy.personal_wallet_bigint(player uuid primary key references auth.users(id),balance bigint not null check(balance>=0));
      create table game_economy.personal_wallet_reward_rank(player uuid primary key references auth.users(id),attained_rank_index integer);
      create table game_economy.personal_wallet_bigint_operations(
        player uuid, operation_key uuid, operation_kind text, amount bigint check(amount>0),balance_after bigint,
        source text check(source='gameplay'), base_amount bigint,reward_rank_index integer,reward_multiplier integer,
        reward_category text, primary key(player,operation_key), check(amount=base_amount*reward_multiplier));
      insert into auth.users values ('${a}'),('${b}');
      insert into game_economy.personal_wallet_bigint values ('${a}',20000),('${b}',0);
      insert into game_economy.personal_wallet_reward_rank values ('${a}',2),('${b}',0);
    `);
    const rank = mig('20261226000000_personal_rank_rewards').match(/create function game_economy\.personal_reward_rank_for_balance_v1[\s\S]*?\$\$;/)[0];
    await db.exec(rank);
    await db.exec(mig('20270219001100_personal_rank_prize'));
    const call=async (rankIndex=null)=>(await db.query('select public.game_personal_rank_prize_v1($1) as d',[rankIndex])).rows[0].d;
    const user=async id=>{await db.exec('reset role');await db.query("select set_config('fixture.uid',$1,false)",[id]);await db.exec('set role authenticated');};
    await db.exec('set role anon');
    await assert.rejects(call(),e=>e.code==='42501');
    await user(a);
    assert.deepEqual(await call(),{ok:true,rank_index:2,reward_coins:1250,balance:20000});
    assert.equal((await call(3)).error,'rank_not_attained');
    assert.deepEqual(await call(2),{ok:true,rank_index:2,reward_coins:1250,balance:21250});
    assert.deepEqual(await call(2),{ok:true,rank_index:2,reward_coins:0,balance:21250,replayed:true});
    await assert.rejects(db.exec('select * from game_economy.personal_rank_prize_progress_v1'),e=>e.code==='42501');
    await user(b);
    assert.equal((await call()).reward_coins,0);
    await db.exec(`reset role; update game_economy.personal_wallet_bigint set balance=25000 where player='${b}';`);
    await user(b);
    assert.equal((await call()).reward_coins,1500);
    assert.equal((await call(1)).balance,25250);
    assert.equal((await call(2)).balance,26500);
    assert.equal((await call()).reward_coins,0);
    await db.exec('reset role');
    const receipts=await db.query("select count(*)::int as n,sum(amount)::int as paid from game_economy.personal_wallet_bigint_operations where reward_category='rank_promotion' and reward_multiplier=1");
    assert.deepEqual(receipts.rows,[{n:3,paid:2750}]);
    console.log('PASS rank prize SQL: eligible title only, exact 5%, isolated accounts, safe retry and baseline');
  } finally {await db.close();}
}
main().catch(e=>{console.error(e);process.exitCode=1;});
