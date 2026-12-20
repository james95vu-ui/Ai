'use strict';
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const { PGlite } = require('@electric-sql/pglite');

async function main() {
  const db = new PGlite();
  try {
    await db.exec(`
      create role anon;
      create role authenticated;
      create role service_role;
      create schema auth;
      create schema tycoon;
      create function auth.uid() returns uuid language sql stable as $$
        select nullif(current_setting('fixture.uid',true),'')::uuid
      $$;
      create table auth.users(id uuid primary key,email_confirmed_at timestamptz,is_anonymous boolean);
      create table public.game_player_profiles(player uuid primary key,nickname text);
      create table public.cities(display_name text primary key);
      create table public.city_members(user_id uuid primary key,city text);
      create table tycoon.tap_scores(player uuid primary key,taps bigint);
      insert into public.cities values ('Грозный'),('Аргун'),('Шали');
      insert into auth.users
        select lpad(i::text,32,'0')::uuid, case when i<>4 then now() end,i=5
        from generate_series(1,7) i;
      insert into public.game_player_profiles
        select id, 'P' || row_number() over(order by id) from auth.users;
      insert into public.city_members select id,case when right(id::text,1) in ('2','6') then 'Аргун' else 'Грозный' end from auth.users;
      insert into tycoon.tap_scores select id,case right(id::text,1)
        when '1' then 50 when '2' then 50 when '3' then 10 when '7' then 0 else 500 end from auth.users
        where right(id::text,1)<>'6';
    `);
    await db.exec(fs.readFileSync(path.join(__dirname,'../migrations/20270219000900_player_city_rankings.sql'),'utf8'));
    const read = async (city,limit=20) => (await db.query('select public.game_player_city_ranking_v1($1,$2) as board',[city,limit])).rows[0].board;
    await db.exec('set role anon');
    await assert.rejects(read(null),e=>e.code==='42501');
    await db.exec('set role authenticated');
    await assert.rejects(read(null),e=>e.code==='28000');
    await db.exec("select set_config('fixture.uid','00000000-0000-0000-0000-000000000003',false)");
    const all = await read(null);
    assert.deepEqual(all.rows.map(r=>[r.nickname,r.rank,r.city,r.taps]),[['P1',1,'Грозный',50],['P2',1,'Аргун',50],['P3',3,'Грозный',10]]);
    assert.equal((await read(null,1)).me.rank,3);
    const city = await read('Грозный');
    assert.deepEqual(city.rows.map(r=>[r.nickname,r.rank]),[['P1',1],['P3',2]]);
    assert.equal((await read('Аргун')).me,null);
    assert.deepEqual((await read('Шали')).rows,[]);
    await assert.rejects(read('нет такого города'),e=>e.code==='22023');
    assert.deepEqual(Object.keys(all.rows[0]).sort(),['city','nickname','rank','taps']);
    await assert.rejects(db.exec('select * from tycoon.tap_scores'),e=>e.code==='42501');
    console.log('PASS player city rankings: global, city, ties, personal rank, no private fields');
  } finally { await db.close(); }
}

main().catch(error=>{console.error(error);process.exitCode=1;});
