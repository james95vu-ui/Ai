const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { PGlite } = require('@electric-sql/pglite');

const giftMigration = fs.readFileSync(path.join(__dirname,'../migrations/20261231000000_personal_wallet_gifts.sql'),'utf8');
const marketMigration = fs.readFileSync(path.join(__dirname,'../migrations/20270104000000_personal_material_market.sql'),'utf8');
const A='00000000-0000-4000-8000-000000000001';
const B='00000000-0000-4000-8000-000000000002';
const C='00000000-0000-4000-8000-000000000004';
const D='00000000-0000-4000-8000-000000000005';
const OLD='00000000-0000-4000-8000-000000000003';
const req=n=>`10000000-0000-4000-8000-${String(n).padStart(12,'0')}`;

async function main(){
  const db=new PGlite();
  try{
    await db.exec(`create role anon;create role authenticated;create role service_role;
      create schema auth;create schema tycoon;create schema game_economy;
      create table auth.users(id uuid primary key);
      create function auth.uid() returns uuid language sql stable as $$select current_setting('test.actor')::uuid$$;
      create function auth.jwt() returns jsonb language sql stable as $$select '{"app_metadata":{"provider":"google"}}'::jsonb$$;
      create function public.game_assert_gameplay_allowed() returns void language plpgsql as $$begin
        if coalesce(current_setting('test.sanctioned',true),'')='yes' then raise exception 'sanctioned' using errcode='42501'; end if;end$$;
      create table tycoon.wallets(player uuid primary key,coins integer not null default 0);
      create function tycoon.tax_basis(amount integer) returns integer language sql immutable strict as $$
        select least(amount,200)*5+greatest(0,least(amount-200,500))*12+greatest(0,amount-700)*25$$;
      insert into auth.users values('${A}'),('${B}'),('${C}'),('${D}'),('${OLD}');
      create table game_economy.personal_wallet_bigint_rollout(singleton boolean primary key,enabled boolean not null);
      insert into game_economy.personal_wallet_bigint_rollout values(true,false);
      create table game_economy.personal_wallet_bigint_ready_players(player uuid primary key references auth.users(id));
      insert into game_economy.personal_wallet_bigint_ready_players values('${A}'),('${B}'),('${C}'),('${D}');
      create table game_economy.personal_wallet_bigint(player uuid primary key references auth.users(id),balance bigint not null,imported_legacy_coins integer not null);
      insert into game_economy.personal_wallet_bigint values('${A}',10000,10000),('${B}',500,500),('${C}',10000,10000),('${D}',10000,10000);
      create table game_economy.personal_wallet_bigint_operations(id bigint generated always as identity primary key,player uuid not null,operation_key uuid not null,
        operation_kind text not null check(operation_kind in('opening_snapshot','credit','debit')),amount bigint not null,balance_after bigint not null,
        source text not null check(source in('legacy_server_wallet','confirmed_tap','manager','gameplay') or source like 'specialist:%'),
        base_amount bigint,reward_rank_index smallint,reward_multiplier smallint,reward_category text,unique(player,operation_key),
        check(reward_rank_index is null or reward_rank_index between 0 and 10),check(reward_multiplier is null or reward_multiplier between 1 and 11),
        check(base_amount is null or amount=base_amount*coalesce(reward_multiplier,1)));
      create table game_economy.personal_wallet_reward_rank(player uuid primary key,attained_rank_index smallint not null,updated_at timestamptz default now());
      create function game_economy.personal_reward_rank_for_balance_v1(bigint) returns smallint language sql immutable as $$select 0::smallint$$;
      create function game_economy.personal_wallet_reward_rank_sync_v1() returns trigger language plpgsql as $$begin
        insert into game_economy.personal_wallet_reward_rank values(new.player,0,now()) on conflict(player) do nothing;return new;end$$;
      create trigger personal_wallet_reward_rank_sync_v1 after insert or update of balance on game_economy.personal_wallet_bigint
        for each row execute function game_economy.personal_wallet_reward_rank_sync_v1();
      insert into game_economy.personal_wallet_reward_rank values('${A}',0,now()),('${B}',0,now()),('${C}',0,now()),('${D}',0,now());
      insert into tycoon.wallets values('${OLD}',900);`);
    await db.exec(giftMigration);
    await db.exec(`create function game_economy.apply_personal_wallet_bigint_v1(p_player uuid,p_request uuid,p_kind text,p_amount bigint,p_source text)
      returns jsonb language plpgsql security definer as $$declare prior game_economy.personal_wallet_bigint_operations%rowtype; current_balance bigint; next_balance bigint;
      begin perform pg_advisory_xact_lock(hashtextextended(p_player::text,239857));
        select * into prior from game_economy.personal_wallet_bigint_operations where player=p_player and operation_key=p_request;
        if found then if prior.operation_kind<>p_kind or prior.amount<>p_amount or prior.source<>p_source then raise exception 'nonce collision' using errcode='22023'; end if;
          return jsonb_build_object('replayed',true,'balance',prior.balance_after); end if;
        select balance into current_balance from game_economy.personal_wallet_bigint where player=p_player for update;
        if not found or p_amount<=0 then raise exception 'invalid operation' using errcode='22023'; end if;
        next_balance:=case when p_kind='debit' then current_balance-p_amount else current_balance+p_amount end;
        if p_kind='debit' and next_balance<0 then raise exception 'insufficient balance' using errcode='23514'; end if;
        if next_balance<0 then raise exception 'invalid kind' using errcode='22023'; end if;
        update game_economy.personal_wallet_bigint set balance=next_balance where player=p_player;
        insert into game_economy.personal_wallet_bigint_operations(player,operation_key,operation_kind,amount,balance_after,source,base_amount)
          values(p_player,p_request,p_kind,p_amount,next_balance,p_source,p_amount);
        return jsonb_build_object('replayed',false,'balance',next_balance);
      end$$;`);
    await db.exec(marketMigration);
    const call=async(actor,action,request,subject=null,materials=null,gross=null)=>{
      await db.exec(`reset role;set test.actor='${actor}';set test.sanctioned='no';set role authenticated`);
      return (await db.query('select public.game_personal_material_market_action_v1($1,$2,$3,$4,$5) result',[action,request,subject,materials,gross])).rows[0].result;
    };
    const callGift=async(actor,recipient,amount,request)=>{
      await db.exec(`reset role;set test.actor='${actor}';set test.sanctioned='no';set role authenticated`);
      return (await db.query('select public.game_personal_wallet_gift_v1($1,$2,$3) result',[recipient,amount,request])).rows[0].result;
    };
    await db.exec(`set test.actor='${A}';set role authenticated`);
    await assert.rejects(db.query('select public.game_personal_material_market_status_v1()'),e=>e.code==='55000','rollout remains opt-in');
    await db.exec('reset role;update game_economy.personal_wallet_bigint_rollout set enabled=true');
    await db.exec(`set test.actor='${A}';set role authenticated`);
    await assert.rejects(db.query('select * from game_economy.personal_material_inventory_v1'),e=>e.code==='42501','private inventory is not directly readable');
    await assert.rejects(db.query("update game_economy.personal_wallet_bigint set balance=balance+1 where player='${A}'"),e=>e.code==='42501','clients cannot directly mint');
    const status=(await db.query('select public.game_personal_material_market_status_v1() result')).rows[0].result;
    assert.equal(status.materials,0);assert.equal(status.balance,10000);assert.equal(status.buy_price_per_material,12);

    const sharedGift=await callGift(C,D,20,req(23));
    assert.equal(sharedGift.fee_amount,1);
    const sharedPurchase=await call(C,'purchase',req(24),null,1,null);
    assert.equal(sharedPurchase.balance,9968);
    await db.exec('reset role');
    const sharedTotals=(await db.query(`select
      (select sent_gross from game_economy.personal_wallet_gift_daily_v1 where player='${C}' and utc_day=(now() at time zone 'UTC')::date) gross_out,
      (select quantity from game_economy.personal_material_inventory_v1 where player='${C}') materials_in`)).rows[0];
    assert.deepEqual(Object.values(sharedTotals),[20,1],'direct purchase does not consume outgoing gift capacity');

    const bought=await call(A,'purchase',req(1),null,3,null);
    assert.deepEqual([bought.balance,bought.materials,bought.gross,bought.fee],[9964,3,36,0]);
    const replay=await call(A,'purchase',req(1),null,3,null);
    assert.equal(replay.replayed,true);assert.equal(replay.balance,9964);
    await assert.rejects(call(A,'purchase',req(1),null,2,null),e=>e.code==='22023','nonce is bound to quantity and action');
    await db.exec('reset role');
    const boughtState=(await db.query(`select (select quantity from game_economy.personal_material_inventory_v1 where player='${A}') materials,
      (select sent_gross from game_economy.personal_wallet_gift_daily_v1 where player='${A}' and utc_day=(now() at time zone 'UTC')::date) sent,
      (select received_materials from game_economy.personal_wallet_gift_daily_v1 where player='${A}' and utc_day=(now() at time zone 'UTC')::date) received`)).rows[0];
    assert.deepEqual(Object.values(boughtState),[3,0,0]);

    const created=await call(A,'offer',req(2),B,2,200);const offer=created.offer_id;
    assert.ok(offer);assert.equal(created.balance,9964,'offer does not reserve buyer funds');assert.equal(created.materials,3);
    await db.exec('reset role');
    const expires=(await db.query(`select extract(epoch from(expires_at-created_at)) seconds from game_economy.personal_material_offers_v1 where id='${offer}'`)).rows[0].seconds;
    assert.ok(Math.abs(Number(expires)-86400)<1,'offers expire exactly one server day later');
    await assert.rejects(call(C,'cancel',req(22),offer,null,null),e=>e.code==='42501','unrelated account cannot cancel an offer');
    await db.exec(`reset role;insert into game_economy.personal_material_inventory_v1(player,quantity) values('${B}',5);`);
    await assert.rejects(call(A,'accept',req(3),offer,null,null),e=>e.code==='42501','only seller may accept');
    const accepted=await call(B,'accept',req(4),offer,null,null);
    assert.deepEqual([accepted.balance,accepted.materials,accepted.gross,accepted.fee,accepted.net],[690,3,200,10,190]);
    const acceptedReplay=await call(B,'accept',req(4),offer,null,null);
    assert.equal(acceptedReplay.replayed,true);assert.equal(acceptedReplay.balance,690);
    await db.exec('reset role');
    const settled=(await db.query(`select
      (select balance from game_economy.personal_wallet_bigint where player='${A}') buyer_balance,
      (select balance from game_economy.personal_wallet_bigint where player='${B}') seller_balance,
      (select quantity from game_economy.personal_material_inventory_v1 where player='${A}') buyer_materials,
      (select quantity from game_economy.personal_material_inventory_v1 where player='${B}') seller_materials,
      (select count(*) from game_economy.personal_material_fees_v1 where offer_id='${offer}') fees,
      (select sent_gross from game_economy.personal_wallet_gift_daily_v1 where player='${A}' and utc_day=(now() at time zone 'UTC')::date) sent,
      (select received_gross from game_economy.personal_wallet_gift_daily_v1 where player='${B}' and utc_day=(now() at time zone 'UTC')::date) received`)).rows[0];
    assert.deepEqual(Object.values(settled).map(String),['9764','690','5','3','1','200','200']);

    const cancelled=await call(A,'offer',req(5),B,1,20);
    const cancelResult=await call(B,'cancel',req(6),cancelled.offer_id,null,null);
    assert.equal(cancelResult.action,'cancel');assert.equal(cancelResult.balance,690);
    await assert.rejects(call(B,'cancel',req(6),offer,null,null),e=>e.code==='22023','nonce cannot be reused on another offer');

    await db.exec(`reset role;update game_economy.personal_material_inventory_v1 set quantity=100 where player='${B}';`);
    const outgoing=await call(A,'offer',req(30),B,1,200);
    await db.exec(`reset role;update game_economy.personal_wallet_gift_daily_v1 set sent_gross=1900,received_materials=0 where player='${A}' and utc_day=(now() at time zone 'UTC')::date;
      update game_economy.personal_wallet_gift_daily_v1 set received_gross=0,sent_materials=0 where player='${B}' and utc_day=(now() at time zone 'UTC')::date;`);
    await assert.rejects(call(B,'accept',req(31),outgoing.offer_id,null,null),e=>e.code==='23514','offer acceptance enforces shared gross outgoing cap');
    await call(A,'cancel',req(32),outgoing.offer_id,null,null);
    const incoming=await call(A,'offer',req(33),B,1,200);
    await db.exec(`reset role;update game_economy.personal_wallet_gift_daily_v1 set sent_gross=0,received_materials=0 where player='${A}' and utc_day=(now() at time zone 'UTC')::date;
      update game_economy.personal_wallet_gift_daily_v1 set received_gross=2900,sent_materials=0 where player='${B}' and utc_day=(now() at time zone 'UTC')::date;`);
    await assert.rejects(call(B,'accept',req(34),incoming.offer_id,null,null),e=>e.code==='23514','offer acceptance enforces shared gross incoming cap');
    await call(A,'cancel',req(35),incoming.offer_id,null,null);
    const materialOut=await call(A,'offer',req(36),B,6,200);
    await db.exec(`reset role;update game_economy.personal_wallet_gift_daily_v1 set received_gross=0,sent_materials=95 where player='${B}' and utc_day=(now() at time zone 'UTC')::date;`);
    await assert.rejects(call(B,'accept',req(37),materialOut.offer_id,null,null),e=>e.code==='23514','offer acceptance enforces seller material-out cap');
    await call(A,'cancel',req(38),materialOut.offer_id,null,null);
    const materialIn=await call(A,'offer',req(39),B,6,200);
    await db.exec(`reset role;update game_economy.personal_wallet_gift_daily_v1 set sent_materials=0 where player='${B}' and utc_day=(now() at time zone 'UTC')::date;
      update game_economy.personal_wallet_gift_daily_v1 set received_materials=95 where player='${A}' and utc_day=(now() at time zone 'UTC')::date;`);
    await assert.rejects(call(B,'accept',req(40),materialIn.offer_id,null,null),e=>e.code==='23514','offer acceptance enforces buyer material-in cap');
    await call(B,'cancel',req(41),materialIn.offer_id,null,null);
    await db.exec(`reset role;update game_economy.personal_wallet_bigint set balance=50 where player='${A}';
      update game_economy.personal_wallet_gift_daily_v1 set sent_gross=0,received_materials=0 where player='${A}' and utc_day=(now() at time zone 'UTC')::date;`);
    const noBalance=await call(A,'offer',req(42),B,1,200);
    await assert.rejects(call(B,'accept',req(43),noBalance.offer_id,null,null),e=>e.code==='23514','offer acceptance rechecks current buyer balance');
    await call(A,'cancel',req(44),noBalance.offer_id,null,null);

    await db.exec(`reset role;update game_economy.personal_wallet_bigint set balance=9764 where player='${A}';
      update game_economy.personal_wallet_gift_daily_v1 set sent_gross=1992 where player='${A}' and utc_day=(now() at time zone 'UTC')::date;`);

    const exp=await call(A,'offer',req(16),B,1,20);
    await db.exec(`reset role;update game_economy.personal_material_offers_v1 set expires_at=clock_timestamp()-interval '1 second' where id='${exp.offer_id}'`);
    await assert.rejects(call(B,'accept',req(17),exp.offer_id,null,null),e=>e.code==='55000','expired offer cannot be accepted');
    await call(A,'cancel',req(18),exp.offer_id,null,null);
    const many=[];
    for(let i=10;i<15;i++) many.push(await call(A,'offer',req(i),B,1,20));
    await assert.rejects(call(A,'offer',req(15),B,1,20),e=>e.code==='23514','maximum five unexpired open buyer offers');

    await db.exec(`reset role;update game_economy.personal_wallet_gift_daily_v1 set sent_gross=1992 where player='${A}' and utc_day=(now() at time zone 'UTC')::date;`);
    assert.equal((await call(A,'purchase',req(19),null,1,null)).balance,9752,'system purchase remains available near the gross outgoing cap');
    await db.exec(`reset role;update game_economy.personal_wallet_gift_daily_v1 set received_materials=95 where player='${A}' and utc_day=(now() at time zone 'UTC')::date;`);
    const noCapPurchase=await call(A,'purchase',req(20),null,6,null);
    assert.deepEqual([noCapPurchase.balance,noCapPurchase.materials],[9680,12],'system purchase does not use either player transfer cap');
    await db.exec('reset role');
    const capsAfterShop=(await db.query(`select sent_gross,received_materials from game_economy.personal_wallet_gift_daily_v1 where player='${A}' and utc_day=(now() at time zone 'UTC')::date`)).rows[0];
    assert.deepEqual(Object.values(capsAfterShop),[1992,95],'system purchase leaves both transfer counters untouched');
    await assert.rejects(call(A,'offer',req(21),OLD,1,20),e=>e.code==='55000','mixed legacy/server accounts cannot trade');
    await db.exec(`reset role;set test.actor='${A}';set role authenticated`);
    const visible=(await db.query('select public.game_personal_material_market_status_v1() result')).rows[0].result;
    assert.ok(visible.offers.every(x=>x.buyer===A||x.seller===A),'status only returns offers involving this account');
    console.log('PASS material market: opt-in, private inventory, 12-coin purchase, stable nonce, unreserved offers, seller-only acceptance, fee and material settlement, cancellation, expiry, five-offer cap, shared UTC limits and legacy isolation');
  }finally{await db.close();}
}
main().catch(error=>{console.error(error);process.exitCode=1;});
