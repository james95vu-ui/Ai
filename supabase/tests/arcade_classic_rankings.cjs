'use strict';
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { PGlite } = require('@electric-sql/pglite');

const a = '00000000-0000-4000-8000-000000000141';
const b = '00000000-0000-4000-8000-000000000142';
const c = '00000000-0000-4000-8000-000000000143';
const d = '00000000-0000-4000-8000-000000000144';

async function main() {
  const db = new PGlite();
  try {
    await db.exec(`
      create role anon;
      create role authenticated;
      create role service_role;
      create schema tycoon;
      create schema game_economy;
      create table public.game_player_profiles(player uuid primary key,nickname text);
      create function tycoon.private_build_actor() returns uuid language plpgsql stable as $$
      begin
        if current_setting('fixture.actor',true) is null then raise exception 'Sign in required' using errcode='28000'; end if;
        return current_setting('fixture.actor')::uuid;
      end $$;
      create table game_economy.personal_coin_hunter_runs_v1(player uuid,status text,coin_caught boolean,completion_day date,finished_at timestamptz);
      create table game_economy.personal_tower_guard_runs_v1(player uuid,status text,shards_destroyed integer,finished_at timestamptz);
      insert into public.game_player_profiles values ('${a}','Снег'),('${b}','Вершина'),('${c}','Ветер'),('${d}','Лёд');
    `);
    await db.exec(fs.readFileSync(path.join(__dirname,'../migrations/20270219000600_arcade_classic_rankings.sql'),'utf8'));
    const week = "(date_trunc('week',now(),'UTC'))";
    const coin = (player,offset,qualified=true,caught=true,day=true) =>
      db.query(`insert into game_economy.personal_coin_hunter_runs_v1
        values ($1,$2,$3,case when $4 then ((${week}+$5::interval) at time zone 'UTC')::date else null end,${week}+$5::interval)`,
        [player,qualified?'qualified':'unqualified',caught,day,offset]);
    const guard = (player,offset,score,qualified=true) =>
      db.query(`insert into game_economy.personal_tower_guard_runs_v1 values ($1,$2,$3,${week}+$4::interval)`,
        [player,qualified?'qualified':'unqualified',score,offset]);
    // A player's catches in a UTC day only count once; nonverified and out-of-week data are ignored.
    await coin(a,'00:00:00');
    await coin(a,'00:00:10');
    await coin(a,'1 day');
    await coin(a,'-1 millisecond');
    await coin(a,'7 days');
    await coin(a,'2 days',false);
    await coin(a,'3 days',true,false);
    await coin(a,'4 days',true,true,false);
    await coin(b,'00:00:01');
    await coin(c,'00:00:02');
    // Tower only takes the largest qualified score, never sums scores.
    await guard(a,'-1 millisecond',80);
    await guard(a,'00:00:01',30);
    await guard(a,'00:00:04',40);
    await guard(a,'00:00:08',20);
    await guard(a,'00:00:10',95,false);
    await guard(a,'7 days',88);
    await guard(b,'00:00:02',70);
    await guard(b,'00:00:07',20);
    await guard(d,'00:00:05',5,false);

    const user = async id => { await db.exec('reset role'); await db.query("select set_config('fixture.actor',$1,false)",[id]); await db.exec('set role authenticated'); };
    const rank = async (game,limit) => (await db.query('select public.game_arcade_classic_ranking_v1($1,$2) as v',[game,limit])).rows[0].v;
    await db.exec('set role anon');
    await assert.rejects(rank('coin_hunter',20),e=>e.code==='42501');
    await db.exec('reset role; set role service_role');
    await assert.rejects(rank('tower_guard',20),e=>e.code==='42501');
    await user(c);
    await assert.rejects(rank('all',20),e=>e.message.includes('arcade_invalid_game'));
    await assert.rejects(rank('mountain_route',20),e=>e.message.includes('arcade_invalid_game'));
    await assert.rejects(rank(null,20),e=>e.message.includes('arcade_invalid_game'));
    const coinBoard = await rank('coin_hunter',70);
    const towerBoard = await rank('tower_guard',1);
    assert.deepEqual(coinBoard.rows,[{rank:1,nickname:'Снег',score:2},{rank:2,nickname:'Вершина',score:1},{rank:2,nickname:'Ветер',score:1}]);
    assert.deepEqual(coinBoard.me,{rank:2,nickname:'Ветер',score:1});
    assert.deepEqual(towerBoard.rows,[{rank:1,nickname:'Вершина',score:70}]);
    assert.equal(towerBoard.me,null);
    assert.equal(coinBoard.week_ends_at,towerBoard.week_ends_at);
    assert.equal(new Date(coinBoard.week_ends_at).getUTCDay(),1);
    assert.equal(new Date(coinBoard.week_ends_at).getUTCHours(),0);
    await user(a);
    const myTower = await rank('tower_guard',0);
    assert.equal(myTower.rows.length,1);
    assert.deepEqual(myTower.me,{rank:2,nickname:'Снег',score:40});
    assert.ok(myTower.rows.every(row=>Object.keys(row).sort().join(',')==='nickname,rank,score'));
    console.log('PASS classic leaderboards: unique UTC days, max verified shards, UTC bounds, ties, capped rows, participant rank and grants');
  } finally { await db.close(); }
}

main().catch(e=>{ console.error(e); process.exitCode=1; });
