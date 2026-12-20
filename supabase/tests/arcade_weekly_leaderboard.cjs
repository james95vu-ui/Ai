'use strict';
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { PGlite } = require('@electric-sql/pglite');

const a = '00000000-0000-4000-8000-000000000141';
const b = '00000000-0000-4000-8000-000000000142';

function solveRoute(board, throughBeacons = true) {
  const start = board.indexOf(2), finish = board.indexOf(3);
  const beacons = board.map((v, i) => v === 4 ? i : -1).filter(i => i >= 0);
  const targetMask = (1 << beacons.length) - 1;
  const queue = [[start, 0, []]];
  const seen = new Set([start]);
  for (const [at, mask, path] of queue) {
    if (at === finish && (!throughBeacons || mask === targetMask)) return path;
    const col = at % 5, row = Math.floor(at / 5);
    for (const [x, y] of [[col-1,row],[col+1,row],[col,row-1],[col,row+1]]) {
      if (x < 0 || x > 4 || y < 0 || y > 4) continue;
      const next = y * 5 + x, bit = beacons.indexOf(next);
      if (board[next] === 1) continue;
      const collected = mask | (bit < 0 ? 0 : 1 << bit);
      if (throughBeacons && next === finish && collected !== targetMask) continue;
      const key = next + 25 * collected;
      if (!seen.has(key)) {
        seen.add(key);
        queue.push([next, collected, path.concat(next)]);
      }
    }
  }
  throw Error('Route must be solvable');
}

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
      create function tycoon.private_build_actor() returns uuid language plpgsql stable as $$
      begin
        if current_setting('fixture.actor',true) is null then raise exception 'Sign in required' using errcode='28000'; end if;
        return current_setting('fixture.actor')::uuid;
      end $$;
      create function public.game_assert_gameplay_allowed() returns void language plpgsql stable as $$
      begin
        if current_setting('fixture.paused',true)='yes' then raise exception 'Game paused' using errcode='55000'; end if;
      end $$;
      insert into auth.users values ('${a}'),('${b}');
      insert into public.game_player_profiles values ('${a}','Снег'),('${b}','Вершина');
    `);
    await db.exec(fs.readFileSync(path.join(__dirname,'../migrations/20270219000500_arcade_weekly_leaderboard.sql'),'utf8'));
    const one = async (q,args) => (await db.query(q,args)).rows[0].v;
    const user = async id => { await db.exec('reset role'); await db.query("select set_config('fixture.actor',$1,false)",[id]); await db.exec("set role authenticated"); };
    const age = async (id, interval = '3 seconds') => {
      await db.exec('reset role');
      await db.query('update game_economy.arcade_runs_v1 set created_at=clock_timestamp()-$2::interval where run_id=$1',[id,interval]);
    };
    const start = game => one('select public.game_arcade_start_v1($1) as v',[game]);
    const finish = (id,moves) => one('select public.game_arcade_finish_v1($1,$2::integer[]) as v',[id,moves]);
    const ranking = (game,limit=20) => one('select public.game_arcade_ranking_v1($1,$2) as v',[game,limit]);
    const rejected = async (action,message) => assert.rejects(action,e=>e.message.includes(message));
    const pairs = board => board.map((_,i)=>i).sort((l,r)=>board[l]-board[r]);

    await db.exec('set role anon');
    await assert.rejects(start('snow_pairs'),e=>e.code==='42501');
    await assert.rejects(ranking('all'),e=>e.code==='42501');
    await user(a);
    await rejected(start('all'),'arcade_invalid_game');
    await rejected(ranking('fiction'),'arcade_invalid_game');
    await db.exec("set fixture.paused='yes'");
    await rejected(start('snow_pairs'),'Game paused');
    await db.exec("set fixture.paused='no'");
    const empty = await ranking('all');
    assert.deepEqual(empty.rows,[]);
    assert.equal(empty.me,null);
    assert.equal(new Date(empty.week_ends_at).getUTCDay(),1);
    assert.equal(new Date(empty.week_ends_at).getUTCHours(),0);
    const snow = await start('snow_pairs');
    assert.equal(snow.game,'snow_pairs');
    assert.deepEqual([...snow.board].sort((a,b)=>a-b),[0,0,1,1,2,2,3,3,4,4,5,5]);
    const snowMoves = pairs(snow.board);
    await rejected(start('mountain_route'),'arcade_start_rate_limited');
    await assert.rejects(db.query('select * from game_economy.arcade_runs_v1'),e=>e.code==='42501');
    await assert.rejects(db.query('select * from game_economy.arcade_weekly_best_v1'),e=>e.code==='42501');
    await rejected(finish(snow.run_id,[...snowMoves,0]),'arcade_invalid_moves');
    await rejected(finish(snow.run_id,[...snowMoves,0,1]),'arcade_invalid_moves');
    await rejected(finish(snow.run_id,[...snowMoves.slice(0,10),snowMoves[10],snowMoves[10]]),'arcade_invalid_moves');
    await rejected(finish(snow.run_id,[...snowMoves.slice(0,10),snowMoves[10],snowMoves[0]]),'arcade_invalid_moves');
    await rejected(finish(snow.run_id,[...snowMoves.slice(0,10),snowMoves[10],99]),'arcade_invalid_moves');
    await rejected(finish(snow.run_id,[...snowMoves.slice(0,10),snowMoves[10],null]),'arcade_invalid_moves');
    await rejected(finish(snow.run_id,Array(201).fill(0)),'arcade_invalid_moves');
    await rejected(finish(snow.run_id,Array(200).fill(0).map((_,i)=>i%2===0?snowMoves[0]:snowMoves[2])),'arcade_incomplete');
    await user(b);
    await rejected(finish(snow.run_id,snowMoves),'arcade_run_unavailable');
    const peer = await start('snow_pairs');
    const peerMoves = pairs(peer.board);
    const wrongThenFinish = [peerMoves[0],peerMoves[2],...peerMoves];
    assert.deepEqual(await finish(peer.run_id,wrongThenFinish),{score:92,best:92,improved:true});
    await age(peer.run_id);
    await user(b);
    const harder = await start('snow_pairs');
    const harderMoves = pairs(harder.board);
    assert.deepEqual(await finish(harder.run_id,[harderMoves[0],harderMoves[2],harderMoves[1],harderMoves[3],...harderMoves]),{score:84,best:92,improved:false});
    await age(snow.run_id);
    await user(a);
    const route = await start('mountain_route');
    assert.equal(route.game,'mountain_route');
    assert.equal(route.board.length,25);
    for (const [tile,count] of [[2,1],[3,1],[4,3]]) assert.equal(route.board.filter(v=>v===tile).length,count);
    let routeMoves = solveRoute(route.board);
    const jump = [route.board.indexOf(2),...routeMoves];
    await rejected(finish(route.run_id,jump),'arcade_invalid_moves');
    await rejected(finish(route.run_id,routeMoves.slice(0,-1)),'arcade_incomplete');
    const early = solveRoute(route.board,false);
    if (early.length<routeMoves.length) await rejected(finish(route.run_id,early),'arcade_incomplete');
    assert.deepEqual(await finish(route.run_id,routeMoves),{score:100,best:100,improved:true});
    assert.deepEqual(await finish(route.run_id,routeMoves),{score:100,best:100,improved:true});
    const score = await finish(snow.run_id,snowMoves);
    assert.deepEqual(score,{score:100,best:100,improved:true});
    assert.deepEqual(await finish(snow.run_id,snowMoves),score);
    await rejected(finish(snow.run_id,[...snowMoves.slice(2),...snowMoves.slice(0,2)]),'arcade_run_already_finished');

    const all = await ranking('all');
    assert.deepEqual(all.rows,[{rank:1,nickname:'Снег',score:200},{rank:2,nickname:'Вершина',score:92}]);
    assert.deepEqual(all.me,all.rows[0]);
    assert.deepEqual((await ranking('mountain_route')).rows,[{rank:1,nickname:'Снег',score:100}]);
    await user(b);
    const top = await ranking('all',1);
    assert.deepEqual(top.rows,all.rows.slice(0,1));
    assert.deepEqual(top.me,all.rows[1]);
    // Duplicate/out-of-date rows cannot add current score.
    await db.exec('reset role');
    await db.query("insert into game_economy.arcade_weekly_best_v1 values(date_trunc('week',now(),'UTC')-interval '168 hours','mountain_route',$1,100,now())",[b]);
    await user(b);
    assert.equal((await ranking('all')).me.score,92);
    await age(harder.run_id);
    await user(b);
    const late = await start('mountain_route');
    await age(late.run_id,'11 minutes');
    await user(b);
    await rejected(finish(late.run_id,solveRoute(late.board)),'arcade_run_expired');
    const next = await start('mountain_route');
    await rejected(finish(late.run_id,solveRoute(late.board)),'arcade_run_unavailable');
    const solved = solveRoute(next.board);
    const startTile = next.board.indexOf(2);
    assert.deepEqual(await finish(next.run_id,[solved[0],startTile,...solved]),{score:92,best:92,improved:true});
    const final = await ranking('all');
    assert.equal(final.me.score,184);
    assert.ok(final.rows.every(row=>Object.keys(row).sort().join(',')==='nickname,rank,score'));
    if (process.argv.includes('--ice-lights')) {
      // Apply after two-game rows and receipts already exist, as with a live upgrade.
      await db.exec('reset role');
      await db.exec(fs.readFileSync(path.join(__dirname,'../migrations/20270219000700_arcade_ice_lights.sql'),'utf8'));
      await user(b);
      const old = await ranking('all');
      assert.deepEqual(old.rows, final.rows);
      assert.deepEqual(old.my_bests,{snow_pairs:92,mountain_route:92,ice_lights:0});
      assert.deepEqual((await ranking('ice_lights')).rows,[]);
      await age(next.run_id);
      await user(b);
      const masks = Array.from({length:16},(_,i)=>Array.from({length:16},(_,j)=>
        Math.abs(i%4-j%4)+Math.abs((i>>2)-(j>>2))<=1 ? 1<<j : 0).reduce((a,b)=>a|b));
      // Exhaust all possible subsets (taps commute, two taps cancel); verifies true minimum.
      const solveIce=board=>{
        const target=board.reduce((bits,value,i)=>bits|(value<<i),0);
        let best=Array(17).fill(-1);
        for(let subset=0;subset<65536;subset++){
          let bits=0,moves=[];
          for(let i=0;i<16;i++) if(subset&(1<<i)){ bits^=masks[i]; moves.push(i); }
          if(bits===target&&moves.length<best.length) best=moves;
        }
        assert.ok(best.length>=4&&best.length<=7);
        return best;
      };
      const ice=await start('ice_lights');
      assert.equal(ice.game,'ice_lights');
      assert.equal(ice.board.length,16);
      assert.ok(ice.board.every(v=>v===0||v===1));
      const solve=solveIce(ice.board);
      await user(a);
      await rejected(finish(ice.run_id,solve),'arcade_run_unavailable');
      await user(b);
      await rejected(finish(ice.run_id,[16]),'arcade_invalid_moves');
      await rejected(finish(ice.run_id,[null]),'arcade_invalid_moves');
      await rejected(finish(ice.run_id,solve.slice(0,-1)),'arcade_incomplete');
      await rejected(finish(ice.run_id,[...solve,0]),'arcade_invalid_moves');
      const imperfect=[solve[0],solve[0],...solve];
      const result={score:92,best:92,improved:true};
      assert.deepEqual(await finish(ice.run_id,imperfect),result);
      assert.deepEqual(await finish(ice.run_id,imperfect),result);
      await rejected(finish(ice.run_id,solve),'arcade_run_already_finished');
      await age(ice.run_id);
      await user(b);
      const ice2=await start('ice_lights');
      assert.deepEqual(await finish(ice2.run_id,solveIce(ice2.board)),{score:100,best:100,improved:true});
      const updated=await ranking('all',1);
      assert.equal(updated.me.score,284);
      assert.deepEqual(updated.my_bests,{snow_pairs:92,mountain_route:92,ice_lights:100});
      assert.deepEqual((await ranking('ice_lights')).my_bests,updated.my_bests);
      await user(a);
      assert.deepEqual((await ranking('all')).my_bests,{snow_pairs:100,mountain_route:100,ice_lights:0});
      await db.exec('reset role; set role anon');
      await assert.rejects(start('ice_lights'),e=>e.code==='42501');
      await assert.rejects(ranking('all'),e=>e.code==='42501');
      console.log('PASS ice lights: migration with old data, exact par, malformed/foreign/incomplete attempts, scoring, retries and private checklist');
    }
    console.log('PASS arcade: legal optimal and imperfect moves, ownership, expiry, grants, no double submit, weekly 1..100 and combined ranks');
  } finally { await db.close(); }
}

main().catch(e=>{ console.error(e); process.exitCode=1; });
