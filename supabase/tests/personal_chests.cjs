const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const {PGlite}=require('@electric-sql/pglite');
const {prepare,player}=require('./personal_manager_income.cjs');
const other='00000000-0000-4000-8000-000000000052';
const migration=name=>fs.readFileSync(path.join(__dirname,'../migrations',name),'utf8');
const chestMigration=migration('20261219000000_personal_wallet_chests.sql');
const allowedPrizes=[250,400,800];

async function setup(db){
  const {exec,query}=await prepare(db);
  await exec(`create function tycoon.actor() returns uuid language sql stable as $$select nullif(current_setting('test.actor',true),'')::uuid$$;
    insert into auth.users(id) values('${other}');
    insert into tycoon.wallets(player,coins,materials) values('${other}',77,31);
    update tycoon.wallets set materials=19 where player='${player}';`);
  await exec(migration('../../vozrozhdenie-chr-android/supabase/migrations/031_server_chests.sql'));
  await exec(migration('../../vozrozhdenie-chr-android/supabase/migrations/032_server_chest_status_default.sql'));
  await exec(chestMigration);
  return {exec,query};
}

async function run(){
  const db=new PGlite();
  try{
    const {exec,query}=await setup(db);
    const actor=id=>exec(`set test.actor='${id}';set role authenticated`);
    const scalar=async sql=>Object.values((await query(sql)).rows[0])[0];
    await actor(player);
    const initial= (await query('select * from public.game_chest_status()')).rows[0];
    assert.equal(initial.remaining_seconds,0);assert.equal(initial.total_opened,0);assert.equal(initial.wallet_coins,123);
    const legacyOpen=(await query('select * from public.game_open_chest()')).rows[0];
    assert(allowedPrizes.includes(legacyOpen.reward_coins));
    assert.equal(legacyOpen.wallet_coins,123+legacyOpen.reward_coins);
    assert.equal(legacyOpen.remaining_seconds,14400);
    await exec('reset role');
    const openedBeforeCutover=(await query(`select total_opened from public.game_player_chests where player='${player}'`)).rows[0].total_opened;
    assert.equal(openedBeforeCutover,1);
    await exec(`insert into game_economy.personal_wallet_bigint_ready_players(player) values('${player}');set role service_role;
      select game_economy.migrate_personal_wallet_bigint_v1('${player}');reset role`);
    const migratedBalance=(await query(`select balance from game_economy.personal_wallet_bigint where player='${player}'`)).rows[0].balance;
    assert.equal(Number(migratedBalance),legacyOpen.wallet_coins,'the trusted cutover preserves the exact legacy chest reward');
    await actor(player);
    const status=(await scalar('select public.game_personal_chest_status_v1()'));
    assert.equal(status.enabled,true);assert.equal(status.total_opened,1);assert.equal(status.wallet_balance,migratedBalance);
    assert(status.remaining_seconds>0&&status.remaining_seconds<=14400,'the old and bigint routes share one cooldown row');
    const cooling=await scalar("select public.game_personal_open_chest_v1('60000000-0000-4000-8000-000000000009')");
    assert.equal(cooling.opened,false);assert.equal(cooling.error,'chest_on_cooldown');assert.equal(cooling.total_opened,1);
    assert.equal(cooling.wallet_balance,migratedBalance,'a stale client cannot claim during the shared cooldown');
    await exec(`reset role;update public.game_player_chests set next_open_at=clock_timestamp()-interval '1 second' where player='${player}';`);
    const beforeMaterials=(await query(`select materials from tycoon.wallets where player='${player}'`)).rows[0].materials;
    await actor(player);
    const request='60000000-0000-4000-8000-000000000001';
    const opened=await scalar(`select public.game_personal_open_chest_v1('${request}')`);
    assert.equal(opened.enabled,true);assert.equal(opened.opened,true);assert.equal(opened.replayed,false);
    assert(allowedPrizes.includes(opened.reward_coins));assert.equal(opened.total_opened,2);
    assert.equal(Number(opened.wallet_balance),Number(migratedBalance)+opened.reward_coins);
    const replay=await scalar(`select public.game_personal_open_chest_v1('${request}')`);
    assert.equal(replay.replayed,true);assert.equal(replay.reward_coins,opened.reward_coins);
    assert.equal(replay.wallet_balance,opened.wallet_balance);assert.equal(replay.total_opened,2);
    await exec('reset role');
    assert.equal((await query(`select coins from tycoon.wallets where player='${player}'`)).rows[0].coins,legacyOpen.wallet_coins,
      'the migrated chest never writes the legacy integer wallet');
    assert.equal((await query(`select materials from tycoon.wallets where player='${player}'`)).rows[0].materials,beforeMaterials,
      'chest rewards do not touch materials');
    assert.equal((await query(`select count(*)::int as n from game_economy.personal_wallet_bigint_operations
      where player='${player}' and source='gameplay'`)).rows[0].n,1,'one chest request yields exactly one wallet operation');

    // The old RPC still serves a non-migrated account and keeps its result contract.
    await exec('reset role');await actor(other);
    const oldOther= (await query('select * from public.game_chest_status()')).rows[0];
    assert.equal(oldOther.wallet_coins,77);assert.equal(oldOther.total_opened,0);
    const oldOtherOpen=(await query('select * from public.game_open_chest()')).rows[0];
    assert(allowedPrizes.includes(oldOtherOpen.reward_coins));assert.equal(oldOtherOpen.wallet_coins,77+oldOtherOpen.reward_coins);
    const disabled=await scalar(`select public.game_personal_chest_status_v1()`);
    assert.equal(disabled.enabled,false);assert.equal(disabled.error,'bigint_wallet_not_migrated');
    const disabledOpen=await scalar(`select public.game_personal_open_chest_v1('60000000-0000-4000-8000-000000000002')`);
    assert.equal(disabledOpen.enabled,false);
    await assert.rejects(query(`select balance from game_economy.personal_wallet_bigint where player='${player}'`),e=>e.code==='42501');
    await assert.rejects(query(`select game_economy.apply_personal_wallet_bigint_v1('${player}','60000000-0000-4000-8000-000000000003',
      'credit',250,'gameplay')`),e=>e.code==='42501');

    // An old client cannot bypass the bigint ledger; the legacy transaction rolls back as a whole.
    await exec('reset role;update public.game_player_chests set next_open_at=clock_timestamp()-interval \'1 second\' where player=\''+player+'\';');
    const beforeFenced=(await query(`select total_opened from public.game_player_chests where player='${player}'`)).rows[0].total_opened;
    const beforeBig=(await query(`select balance from game_economy.personal_wallet_bigint where player='${player}'`)).rows[0].balance;
    await actor(player);
    await assert.rejects(query('select * from public.game_open_chest()'),e=>e.code==='55000');
    await exec('reset role');
    assert.equal((await query(`select total_opened from public.game_player_chests where player='${player}'`)).rows[0].total_opened,beforeFenced);
    assert.equal((await query(`select balance from game_economy.personal_wallet_bigint where player='${player}'`)).rows[0].balance,beforeBig);
    assert.equal((await query(`select count(*)::int as n from game_economy.personal_chest_requests where player='${player}'`)).rows[0].n,1);
    console.log('PASS legacy chest contract, exact trusted cutover, bigint chest credit/replay, wallet isolation, cooldown, and materials separation');
  }finally{await db.close();}
}
run().catch(error=>{console.error(error);process.exitCode=1});
