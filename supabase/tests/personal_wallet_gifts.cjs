const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { PGlite } = require('@electric-sql/pglite');

async function main() {
  const db = new PGlite();
  const a = '00000000-0000-4000-8000-000000000001';
  const b = '00000000-0000-4000-8000-000000000002';
  const old = '00000000-0000-4000-8000-000000000003';
  const c = '00000000-0000-4000-8000-000000000004';
  try {
    await db.exec(`create role anon; create role authenticated; create role service_role;
      create schema auth; create schema tycoon; create schema game_economy;
      create table auth.users(id uuid primary key);
      create function auth.uid() returns uuid language sql stable as $$ select current_setting('test.actor')::uuid $$;
      create function auth.jwt() returns jsonb language sql stable as $$ select '{"app_metadata":{"provider":"google"}}'::jsonb $$;
      create function public.game_assert_gameplay_allowed() returns void language plpgsql as $$ begin
        if coalesce(current_setting('test.sanctioned',true),'')='yes' then raise exception 'sanctioned' using errcode='42501'; end if;
      end $$;
      create table tycoon.wallets(player uuid primary key, coins integer not null default 0);
      create function tycoon.tax_basis(amount integer) returns integer language sql immutable strict as $$
        select least(amount,200)*5 + greatest(0,least(amount-200,500))*12 + greatest(0,amount-700)*25 $$;
      insert into auth.users values ('${a}'),('${b}'),('${old}'),('${c}');
      create table game_economy.personal_wallet_bigint_rollout(singleton boolean primary key, enabled boolean not null);
      insert into game_economy.personal_wallet_bigint_rollout values(true,false);
      create table game_economy.personal_wallet_bigint_ready_players(player uuid primary key references auth.users(id));
      insert into game_economy.personal_wallet_bigint_ready_players values('${a}'),('${b}'),('${c}');
      create table game_economy.personal_wallet_bigint(player uuid primary key references auth.users(id), balance bigint not null, imported_legacy_coins integer not null);
      insert into game_economy.personal_wallet_bigint values('${a}',10000,10000),('${b}',500,500),('${c}',10000,10000);
      create table game_economy.personal_wallet_bigint_operations(
        id bigint generated always as identity primary key, player uuid not null, operation_key uuid not null,
        operation_kind text not null check(operation_kind in ('opening_snapshot','credit','debit')),
        amount bigint not null, balance_after bigint not null, source text not null
          check(source in ('legacy_server_wallet','confirmed_tap','manager','gameplay') or source like 'specialist:%'),
        base_amount bigint, reward_rank_index smallint, reward_multiplier smallint, reward_category text,
        unique(player,operation_key), check(reward_rank_index is null or reward_rank_index between 0 and 10),
        check(reward_multiplier is null or reward_multiplier between 1 and 11),
        check(base_amount is null or amount=base_amount*coalesce(reward_multiplier,1)));
      create table game_economy.personal_wallet_reward_rank(player uuid primary key, attained_rank_index smallint not null, updated_at timestamptz default now());
      create function game_economy.personal_reward_rank_for_balance_v1(bigint) returns smallint language sql immutable as $$ select case when $1>=5000 then 1 else 0 end::smallint $$;
      create function game_economy.personal_wallet_reward_rank_sync_v1() returns trigger language plpgsql as $$ begin
        insert into game_economy.personal_wallet_reward_rank values(new.player,game_economy.personal_reward_rank_for_balance_v1(new.balance),now())
        on conflict(player) do update set attained_rank_index=greatest(game_economy.personal_wallet_reward_rank.attained_rank_index,excluded.attained_rank_index);
        return new; end $$;
      create trigger personal_wallet_reward_rank_sync_v1 after insert or update of balance on game_economy.personal_wallet_bigint
        for each row execute function game_economy.personal_wallet_reward_rank_sync_v1();
      insert into game_economy.personal_wallet_reward_rank values('${a}',1,now()),('${b}',0,now()),('${c}',1,now());
      insert into tycoon.wallets values('${old}',900);`);
    await db.exec(fs.readFileSync(path.join(__dirname, '../migrations/20261231000000_personal_wallet_gifts.sql'), 'utf8'));
    await db.exec(`insert into game_economy.personal_wallet_gift_daily_v1(player,utc_day,sent_gross,received_gross)
      values('${a}',(now() at time zone 'UTC')::date-1,2000,0);`);

    const call = async (actor, recipient, amount, request) => {
      await db.exec(`reset role; set test.actor='${actor}'; set role authenticated`);
      return (await db.query(`select public.game_personal_wallet_gift_v1('${recipient}',${amount},'${request}') result`)).rows[0].result;
    };
    await db.exec('reset role');
    const disabled = await call(a,b,20,'10000000-0000-4000-8000-000000000000');
    assert.equal(disabled.enabled,false);
    await db.exec('reset role; update game_economy.personal_wallet_bigint_rollout set enabled=true');
    await db.exec("set test.actor='"+a+"';set role authenticated");
    await assert.rejects(db.query(`select * from game_economy.personal_wallet_gifts_v1`), e => e.code === '42501', 'private gift receipts cannot be read by clients');
    await assert.rejects(db.query(`update game_economy.personal_wallet_bigint set balance=balance+1000 where player='${a}'`), e => e.code === '42501', 'clients cannot mint by updating a wallet');
    await assert.rejects(db.query(`insert into game_economy.personal_wallet_bigint_operations(player,operation_key,operation_kind,amount,balance_after,source) values('${a}',gen_random_uuid(),'credit',1,10001,'personal_transfer')`), e => e.code === '42501', 'clients cannot insert transfer ledger entries');
    await db.exec("reset role;set test.actor='"+a+"';set test.sanctioned='yes';set role authenticated");
    await assert.rejects(db.query(`select public.game_personal_wallet_gift_v1('${b}',20,'10000000-0000-4000-8000-000000000011')`), e => e.code === '42501', 'gameplay sanctions block gifts');
    await db.exec('reset role; set test.sanctioned=\'no\'');
    const nonce = '10000000-0000-4000-8000-000000000001';
    const gift = await call(a,b,200,nonce);
    assert.equal(gift.gross_amount,200);
    assert.equal(gift.fee_amount,10);
    assert.equal(gift.net_amount,190);
    assert.equal(String(gift.balance),'9800');
    assert.equal(Object.hasOwn(gift,'recipient_balance'),false,'sender response must not disclose the receiver wallet');
    await db.exec('reset role');
    assert.equal((await db.query(`select sent_gross from game_economy.personal_wallet_gift_daily_v1 where player='${a}' and utc_day=(now() at time zone 'UTC')::date-1`)).rows[0].sent_gross,2000,
      'prior UTC day totals remain separate from the new day');
    const replay = await call(a,b,200,nonce);
    assert.equal(replay.replayed,true);
    assert.equal(String(replay.balance),'9800');
    await assert.rejects(call(a,old,20,'10000000-0000-4000-8000-000000000002'), e => e.code === '55000', 'mixed bigint/legacy gift is rejected');
    await assert.rejects(call(a,a,20,'10000000-0000-4000-8000-000000000003'), e => e.code === '22023', 'self gift is rejected');
    await assert.rejects(call(a,b,201,'10000000-0000-4000-8000-000000000001'), e => e.code === '22023', 'nonce payload is bound');
    await db.exec(`reset role; update game_economy.personal_wallet_bigint set balance=100 where player='${b}';`);
    await assert.rejects(call(b,a,500,'10000000-0000-4000-8000-000000000004'), e => e.code === '23514', 'insufficient balance is rejected');
    await db.exec(`reset role; update game_economy.personal_wallet_bigint set balance=690 where player='${b}';`);
    const totals = (await db.query(`select (select balance from game_economy.personal_wallet_bigint where player='${a}') a,
      (select balance from game_economy.personal_wallet_bigint where player='${b}') b,
      (select sent_gross from game_economy.personal_wallet_gift_daily_v1 where player='${a}' and utc_day=(now() at time zone 'UTC')::date) sent,
      (select received_gross from game_economy.personal_wallet_gift_daily_v1 where player='${b}' and utc_day=(now() at time zone 'UTC')::date) received,
      (select fee_amount from game_economy.personal_wallet_gift_fees_v1 where sender='${a}' and request_id='${nonce}') fee,
      (select coins from tycoon.wallets where player='${old}') legacy`)).rows[0];
    assert.deepEqual(Object.values(totals).map(String),['9800','690','200','200','10','900']);
    await db.exec(`reset role; update game_economy.personal_wallet_bigint set balance=10000 where player in('${a}','${b}');
      insert into game_economy.personal_wallet_gift_daily_v1(player,utc_day,sent_gross,received_gross)
        values('${a}',(now() at time zone 'UTC')::date,0,0),('${b}',(now() at time zone 'UTC')::date,0,0)
        on conflict(player,utc_day) do update set sent_gross=0,received_gross=0;`);
    await call(a,b,500,'10000000-0000-4000-8000-000000000005');
    await call(a,b,500,'10000000-0000-4000-8000-000000000006');
    await call(a,b,500,'10000000-0000-4000-8000-000000000007');
    await call(a,b,500,'10000000-0000-4000-8000-000000000008');
    await assert.rejects(call(a,b,20,'10000000-0000-4000-8000-00000000000c'), e => e.code === '23514', 'outgoing cap counts gross amount');
    await call(b,a,500,'10000000-0000-4000-8000-000000000009');
    await call(b,a,500,'10000000-0000-4000-8000-00000000000a');
    await call(b,a,500,'10000000-0000-4000-8000-00000000000b');
    await call(b,a,500,'10000000-0000-4000-8000-00000000000d');
    await call(c,a,500,'10000000-0000-4000-8000-00000000000e');
    await call(c,a,500,'10000000-0000-4000-8000-00000000000f');
    await assert.rejects(call(c,a,20,'10000000-0000-4000-8000-000000000010'), e => e.code === '23514', 'incoming cap counts gross amount');
    console.log('PASS bigint gifts: fee, replay, nonce binding, self/mixed rejection, balance isolation and gross UTC caps');
  } finally {
    await db.close();
  }
}
main().catch(error => { console.error(error); process.exitCode = 1; });
