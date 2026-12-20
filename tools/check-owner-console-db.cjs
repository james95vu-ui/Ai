const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const { PGlite } = require("@electric-sql/pglite");

async function run() {
  const db = new PGlite();
  const owner = "10000000-0000-4000-8000-000000000075";
  const player = "10000000-0000-4000-8000-000000000076";
  await db.exec(`
    CREATE ROLE anon; CREATE ROLE authenticated;
    CREATE SCHEMA auth; CREATE SCHEMA game_economy; CREATE SCHEMA tycoon;
    CREATE TABLE auth.users(id uuid PRIMARY KEY,email text,deleted_at timestamptz,is_anonymous boolean,created_at timestamptz);
    CREATE FUNCTION public.game_is_owner() RETURNS boolean LANGUAGE sql STABLE
      AS $$ SELECT current_setting('fixture.actor', true) = '${owner}' $$;
    CREATE TABLE public.game_public_room_reports(status text);
    CREATE TABLE public.cities(id text,display_name text,total_contribution bigint);
    CREATE TABLE public.city_members(user_id uuid,city text);
    CREATE TABLE public.game_player_profiles(player uuid,nickname text,avatar_id text);
    CREATE TABLE game_economy.personal_wallet_bigint(player uuid,balance bigint);
    CREATE TABLE game_economy.server_super_coin_wallet_v1(player uuid,balance bigint);
    CREATE TABLE game_economy.personal_wallet_reward_rank(player uuid,attained_rank_index smallint);
    CREATE TABLE game_economy.city_super_exchange_receipts_v1(exchanged_at timestamptz);
    CREATE TABLE game_economy.personal_wallet_bigint_operations(player uuid,operation_kind text,amount bigint,created_at timestamptz);
    CREATE TABLE game_economy.super_gift_receipts_v1(sender uuid,recipient uuid,amount int,created_at timestamptz);
    CREATE TABLE tycoon.private_build_accounts(player uuid,city_balance bigint,exchange_fraction numeric);
    INSERT INTO auth.users VALUES ('${owner}','owner@example.invalid',NULL,false,now()),
      ('${player}','player@example.invalid',NULL,false,now());
    INSERT INTO public.cities VALUES ('argun','Аргун',17);
    INSERT INTO public.city_members VALUES ('${player}','Аргун');
    INSERT INTO public.game_player_profiles VALUES ('${player}','Адам','test'),('${owner}','Владелец','test');
    INSERT INTO public.game_public_room_reports VALUES ('pending'),('reviewed');
    INSERT INTO game_economy.personal_wallet_bigint VALUES ('${player}',14000000000);
    INSERT INTO game_economy.server_super_coin_wallet_v1 VALUES ('${player}',156);
    INSERT INTO game_economy.personal_wallet_reward_rank VALUES ('${player}',3);
    INSERT INTO game_economy.city_super_exchange_receipts_v1 VALUES (now());
    INSERT INTO game_economy.personal_wallet_bigint_operations VALUES ('${player}','tap',26,now());
    INSERT INTO game_economy.super_gift_receipts_v1 VALUES ('${owner}','${player}',100,now());
    INSERT INTO tycoon.private_build_accounts VALUES ('${player}',9,0.50);
  `);
  const file = path.join(__dirname, "..", "supabase", "migrations", "20270215000000_owner_console_read.sql");
  await db.exec(fs.readFileSync(file, "utf8"));
  const one = async (q, args) => (await db.query(q,args)).rows[0].v;
  assert.equal(await one("SELECT has_function_privilege('anon','public.game_owner_console_read_v1(text,text,uuid)','execute') AS v"),false);
  await db.exec("SET ROLE authenticated; SET fixture.actor = '" + player + "'");
  await assert.rejects(() => one("SELECT public.game_owner_console_read_v1('overview') AS v"), { code: "42501" });
  await assert.rejects(() => one("SELECT public.game_owner_console_read_v1('player',null,$1) AS v",[owner]), { code: "42501" });
  await db.exec("SET fixture.actor = '" + owner + "'");
  const summary = await one("SELECT public.game_owner_console_read_v1('overview') AS v");
  assert.equal(summary.chat_reports,1);
  assert.equal(summary.coin_total,"14000000000");
  assert.equal(Number(summary.cities[0].budget),9.5);
  assert.equal(summary.activity[0].length,24);
  assert.equal(summary.activity[1].at(-1),1);
  assert.deepEqual(await one("SELECT public.game_owner_console_read_v1('search','%%') AS v"),[]);
  const search = await one("SELECT public.game_owner_console_read_v1('search','ад') AS v");
  assert.equal(search[0].nickname,"Адам");
  assert.equal(search[0].rank,3);
  assert.equal("email" in search[0],false);
  const details = await one("SELECT public.game_owner_console_read_v1('player',null,$1) AS v",[player]);
  assert.equal(details.coins,"14000000000");
  assert.equal(Number(details.city_coins),9.5);
  assert.equal(details.transfers[0].kind,"super_received");
  assert.equal(details.history[0].kind,"tap");
  assert.equal(JSON.stringify(details).includes("example.invalid"),false);
  await db.close();
  console.log("PASS owner-only reads, anonymous and non-owner denial, literal nickname lookup, balances, operations, transfers and no email");
}
run().catch(e=>{console.error(e);process.exitCode=1;});
