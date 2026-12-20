'use strict';
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { PGlite } = require('@electric-sql/pglite');

const a = '00000000-0000-4000-8000-000000000141';
const b = '00000000-0000-4000-8000-000000000142';

async function main() {
  const db = new PGlite();
  try {
    await db.exec(`
      create role anon;
      create role authenticated;
      create role service_role;
      create schema auth;
      create schema tycoon;
      create schema game_economy;
      create table auth.users(id uuid primary key);
      create table public.game_player_profiles(player uuid primary key,nickname text);
      create function tycoon.private_build_actor() returns uuid language sql stable as $$
        select current_setting('fixture.actor')::uuid
      $$;
      create function public.game_assert_gameplay_allowed() returns void language plpgsql stable as $$
      begin null; end $$;
      insert into auth.users values ('${a}'),('${b}');
    `);
    for (const migration of ['20270219000500_arcade_weekly_leaderboard','20270219000700_arcade_ice_lights','20270219000800_arcade_history'])
      await db.exec(fs.readFileSync(path.join(__dirname,'../migrations',migration+'.sql'),'utf8'));
    await db.exec(`
      insert into game_economy.arcade_weekly_best_v1
      select date_trunc('week',now(),'UTC')-(v.n * interval '168 hours'),v.game,v.player::uuid,v.score,now()
      from (values
        (0,'snow_pairs','${a}',91),
        (1,'snow_pairs','${a}',92),
        (1,'ice_lights','${a}',88),
        (1,'ice_lights','${b}',100),
        (3,'mountain_route','${a}',76),
        (8,'mountain_route','${a}',80),
        (9,'ice_lights','${a}',96)
      ) as v(n,game,player,score);
      set timezone='America/New_York';
    `);
    const call = async (count) => (await (count===undefined ?
      db.query('select public.game_arcade_history_v1() as v') :
      db.query('select public.game_arcade_history_v1($1) as v',[count]))).rows[0].v;
    for(const role of ['anon','service_role']){
      await db.exec('reset role; set role '+role);
      await assert.rejects(call(),e=>e.code==='42501');
    }
    await db.exec(`reset role; set fixture.actor='${a}'; set role authenticated`);
    const {weeks}=await call();
    assert.equal(weeks.length,4);
    assert.deepEqual(await call(null),{weeks});
    const expected=[
      [180,2,{snow_pairs:92,mountain_route:0,ice_lights:88}],
      [0,0,{snow_pairs:0,mountain_route:0,ice_lights:0}],
      [76,1,{snow_pairs:0,mountain_route:76,ice_lights:0}],
      [0,0,{snow_pairs:0,mountain_route:0,ice_lights:0}],
    ];
    for(let i=0;i<weeks.length;i++){
      const week=weeks[i];
      assert.deepEqual(Object.keys(week).sort(),['played_count','scores','total_score','week_ends_at','week_start']);
      assert.deepEqual([week.total_score,week.played_count,week.scores],expected[i]);
      assert.equal(new Date(week.week_start).getUTCDay(),1);
      assert.equal(new Date(week.week_start).getUTCHours(),0);
      assert.equal(Date.parse(week.week_ends_at)-Date.parse(week.week_start),604800000);
      if(i) assert.equal(Date.parse(week.week_ends_at),Date.parse(weeks[i-1].week_start));
    }
    assert.deepEqual((await call(0)).weeks,[weeks[0]]);
    const extended=(await call(99)).weeks;
    assert.equal(extended.length,8);
    assert.equal(extended[7].total_score,80);
    await db.exec(`reset role; set fixture.actor='${b}'; set role authenticated`);
    const peer=await call(1);
    assert.equal(peer.weeks[0].played_count,1);
    assert.equal(peer.weeks[0].total_score,100);
    assert.deepEqual(peer.weeks[0].scores,{snow_pairs:0,mountain_route:0,ice_lights:100});
    await db.exec('reset role');
    await db.exec(fs.readFileSync(path.join(__dirname,'../migrations/20270219001000_retire_winter_arcade.sql'),'utf8'));
    for (const role of ['anon','authenticated','service_role']) {
      await db.exec('reset role; set role '+role);
      await assert.rejects(call(),e=>e.code==='42501');
      for (const query of [
        "select public.game_arcade_start_v1('snow_pairs')",
        "select public.game_arcade_finish_v1(null::uuid,array[1]::integer[])",
        "select public.game_arcade_ranking_v1('all',10)"
      ]) await assert.rejects(db.exec(query),e=>e.code==='42501');
    }
    await db.exec('reset role');
    assert.equal((await db.query('select count(*)::integer as n from game_economy.arcade_weekly_best_v1')).rows[0].n,7);
    console.log('PASS arcade history: historical behavior, retired RPCs denied, records retained');
  } finally { await db.close(); }
}

main().catch(e=>{ console.error(e); process.exitCode=1; });
