const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { PGlite } = require('@electric-sql/pglite');

async function main() {
  const db = new PGlite();
  const a = '00000000-0000-4000-8000-000000000001';
  const b = '00000000-0000-4000-8000-000000000002';
  try {
    await db.exec(`create role anon;create role authenticated;create role service_role;
      create schema auth;create schema tycoon;create schema game_economy;
      create table auth.users(id uuid primary key);
      create function auth.uid() returns uuid language sql stable as $$select current_setting('test.actor')::uuid$$;
      create function auth.jwt() returns jsonb language sql stable as $$select '{"app_metadata":{"provider":"google"}}'::jsonb$$;
      create function public.game_assert_gameplay_allowed() returns void language plpgsql as $$begin
        if coalesce(current_setting('test.sanctioned',true),'')='yes' then raise exception 'sanctioned' using errcode='42501';end if;end$$;
      create table tycoon.wallets(player uuid primary key,coins integer not null default 0);
      create function tycoon.tax_basis(amount integer) returns integer language sql immutable strict as $$select amount$$;
      insert into auth.users values('${a}'),('${b}');
      create table game_economy.personal_wallet_bigint_rollout(singleton boolean primary key,enabled boolean not null);
      insert into game_economy.personal_wallet_bigint_rollout values(true,false);
      create table game_economy.personal_wallet_bigint_ready_players(player uuid primary key references auth.users(id));
      insert into game_economy.personal_wallet_bigint_ready_players values('${a}'),('${b}');
      create table game_economy.personal_wallet_bigint(player uuid primary key references auth.users(id),balance bigint not null,imported_legacy_coins integer not null);
      alter table game_economy.personal_wallet_bigint enable row level security;
      revoke all on game_economy.personal_wallet_bigint from public,anon,authenticated;
      insert into game_economy.personal_wallet_bigint values('${a}',1800000,1800000),('${b}',1000000,1000000);
      create table game_economy.personal_wallet_bigint_operations(id bigint generated always as identity primary key,player uuid not null,operation_key uuid not null,
        operation_kind text not null check(operation_kind in('opening_snapshot','credit','debit')),amount bigint not null,balance_after bigint not null,
        source text not null check(source in('legacy_server_wallet','confirmed_tap','manager','gameplay','personal_transfer') or source like 'specialist:%'),
        base_amount bigint,reward_rank_index smallint,reward_multiplier smallint,reward_category text,unique(player,operation_key),
        check(reward_rank_index is null or reward_rank_index between 0 and 10),check(reward_multiplier is null or reward_multiplier between 1 and 11),
        check(base_amount is null or amount=base_amount*coalesce(reward_multiplier,1)));
      alter table game_economy.personal_wallet_bigint_operations enable row level security;
      revoke all on game_economy.personal_wallet_bigint_operations from public,anon,authenticated;
      create table game_economy.personal_wallet_reward_rank(player uuid primary key,attained_rank_index smallint not null,updated_at timestamptz default now());
      create function game_economy.personal_reward_rank_for_balance_v1(bigint) returns smallint language sql immutable as $$select 0::smallint$$;
      create function game_economy.personal_wallet_reward_rank_sync_v1() returns trigger language plpgsql as $$begin return new;end$$;
      create trigger personal_wallet_reward_rank_sync_v1 after insert or update of balance on game_economy.personal_wallet_bigint for each row execute function game_economy.personal_wallet_reward_rank_sync_v1();
      insert into game_economy.personal_wallet_reward_rank values('${a}',0,now()),('${b}',0,now());`);
    const migration = fs.readFileSync(path.join(__dirname, '../migrations/20270101000000_personal_coin_cosmetics.sql'), 'utf8');
    await db.exec(migration);
    const call = async (actor, action, item, request) => {
      await db.exec(`reset role;set test.actor='${actor}';set test.sanctioned='no';set role authenticated`);
      return (await db.query(`select public.game_personal_coin_cosmetic_action_v1('${action}','${item}','${request}') result`)).rows[0].result;
    };
    await db.exec(`set test.actor='${a}';set role authenticated`);
    const statusOff = (await db.query('select public.game_personal_coin_cosmetics_status_v1() result')).rows[0].result;
    assert.equal(statusOff.enabled, false, 'rollout stays off by default');
    await assert.rejects(db.query(`update game_economy.personal_wallet_bigint set balance=balance+1 where player='${a}'`), e => e.code === '42501', 'RLS prevents direct client wallet writes');
    await db.exec(`reset role;update game_economy.personal_wallet_bigint_rollout set enabled=true;set test.actor='${a}';set role authenticated`);
    await assert.rejects(db.query(`insert into game_economy.personal_coin_cosmetic_ownership_v1(player,cosmetic_id) values('${a}','night_grozny')`), e => e.code === '42501', 'ownership is private');
    const enabledStatus = (await db.query('select public.game_personal_coin_cosmetics_status_v1() result')).rows[0].result;
    assert.deepEqual(enabledStatus.catalog.map(item => [item.id, item.price]), [['night_grozny',1000000],['dawn_argun',850000],['world_alpine_valley',700000]]);
    const nonce = '10000000-0000-4000-8000-000000000001';
    const bought = await call(a, 'purchase', 'night_grozny', nonce);
    assert.equal(String(bought.balance), '800000');
    assert.equal(bought.charged, 1000000);
    assert.deepEqual(bought.owned, ['night_grozny']);
    assert.equal(bought.equipped.world, 'night_grozny');
    const replay = await call(a, 'purchase', 'night_grozny', nonce);
    assert.equal(replay.replayed, true);
    assert.equal(String(replay.balance), '800000');
    await assert.rejects(call(a, 'purchase', 'dawn_argun', nonce), e => e.code === '22023', 'nonce cannot be rebound to a different item');
    await assert.rejects(call(a, 'purchase', 'dawn_argun', '10000000-0000-4000-8000-000000000002'), e => e.code === '23514', 'insufficient balance rejects the purchase atomically');
    const equipped = await call(a, 'equip', 'night_grozny', '10000000-0000-4000-8000-000000000003');
    assert.equal(equipped.charged, 0);
    assert.equal(String(equipped.balance), '800000');
    await assert.rejects(call(b, 'equip', 'night_grozny', '10000000-0000-4000-8000-000000000004'), e => e.code === '42501', 'another player cannot equip unowned cosmetics');
    await db.exec(`reset role;set test.actor='${b}';set role authenticated`);
    const bStatus = (await db.query('select public.game_personal_coin_cosmetics_status_v1() result')).rows[0].result;
    assert.deepEqual(bStatus.owned, [], 'account ownership is isolated');
    await db.exec(`reset role;set test.actor='${a}';set test.sanctioned='yes';set role authenticated`);
    await assert.rejects(db.query(`select public.game_personal_coin_cosmetic_action_v1('equip','daylight','10000000-0000-4000-8000-000000000005')`), e => e.code === '42501', 'sanctions block cosmetic changes');
    await db.exec('reset role');
    const totals = (await db.query(`select (select balance from game_economy.personal_wallet_bigint where player='${a}') balance,
      (select count(*)::int from game_economy.personal_wallet_bigint_operations where player='${a}') ops,
      (select count(*)::int from game_economy.personal_coin_cosmetic_ownership_v1 where player='${a}') owned,
      (select sum(amount)::bigint from game_economy.personal_wallet_bigint_operations where player='${a}') debits`)).rows[0];
    assert.deepEqual(Object.values(totals).map(String), ['800000','1','1','1000000']);
    console.log('PASS personal coin cosmetics: rollout off, exact catalog prices, purchase/replay, nonce binding, no funds, equip without debit, ownership isolation, sanctions, no direct mint');
  } finally { await db.close(); }
}
main().catch(error => { console.error(error); process.exitCode = 1; });
