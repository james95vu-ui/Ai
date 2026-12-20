// Focused isolated Postgres test for default Google wallet enrollment.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const {PGlite} = require("@electric-sql/pglite");

async function main() {
  const db = new PGlite();
  const read = file => fs.readFileSync(path.join(__dirname,"..","migrations",file),"utf8");
  const uid = n => "00000000-0000-4000-8000-" + String(n).padStart(12,"0");
  const row = async (q,args) => (await db.query(q,args)).rows[0];
  const actor = async (id,provider = "google") => {
    await db.exec("RESET ROLE");
    await db.query("SELECT set_config('walletfixture.actor',$1,false),set_config('walletfixture.provider',$2,false)",[id,provider]);
    await db.exec("SET ROLE authenticated");
  };
  const enroll = async () => (await row("SELECT public.game_bootstrap_clean_owner_wallet_v1() AS value")).value;
  try {
    await db.exec(`
      CREATE ROLE anon; CREATE ROLE authenticated; CREATE ROLE service_role;
      CREATE SCHEMA auth; CREATE SCHEMA tycoon; CREATE SCHEMA game_economy;
      CREATE TABLE auth.users(id uuid PRIMARY KEY,email_confirmed_at timestamptz,deleted_at timestamptz,is_anonymous boolean DEFAULT false,raw_app_meta_data jsonb DEFAULT '{"provider":"google"}');
      CREATE TABLE tycoon.wallets(player uuid PRIMARY KEY,coins integer NOT NULL,materials integer DEFAULT 0);
      CREATE TABLE tycoon.game_saves(player uuid PRIMARY KEY,payload jsonb);
      CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$SELECT nullif(current_setting('walletfixture.actor',true),'')::uuid$$;
      CREATE FUNCTION auth.jwt() RETURNS jsonb LANGUAGE sql STABLE AS $$SELECT jsonb_build_object('app_metadata',jsonb_build_object('provider',current_setting('walletfixture.provider',true)))$$;
      CREATE FUNCTION public.game_assert_gameplay_allowed() RETURNS void LANGUAGE plpgsql AS $$BEGIN IF current_setting('walletfixture.blocked',true)='1' THEN RAISE EXCEPTION 'blocked' USING ERRCODE='42501'; END IF; END$$;
    `);
    const construction = read("20261214000000_private_construction.sql");
    await db.exec(construction.slice(construction.indexOf("create function tycoon.private_build_actor()"),construction.indexOf("create function tycoon.private_build_city(")));
    await db.exec(read("20261216000000_personal_wallet_bigint.sql"));
    await db.exec(`CREATE TABLE game_economy.server_super_coin_wallet_v1(player uuid PRIMARY KEY REFERENCES auth.users(id),balance bigint NOT NULL CHECK(balance>=0));`);
    await db.exec(read("20270218000000_default_google_wallet.sql"));
    const [existing,newcomer,legacy,noEmail,wrongProvider,deleted,anonymous] = [1,2,3,4,5,6,7].map(uid);
    await db.query(`INSERT INTO auth.users(id,email_confirmed_at) SELECT id,now() FROM unnest($1::uuid[]) AS u(id)`,[[existing,newcomer,legacy,noEmail,wrongProvider,deleted,anonymous]]);
    await db.query("UPDATE auth.users SET email_confirmed_at=NULL WHERE id=$1",[noEmail]);
    await db.query("UPDATE auth.users SET raw_app_meta_data='{\"provider\":\"email\"}' WHERE id=$1",[wrongProvider]);
    await db.query("UPDATE auth.users SET deleted_at=now() WHERE id=$1",[deleted]);
    await db.query("UPDATE auth.users SET is_anonymous=true WHERE id=$1",[anonymous]);
    await db.query("INSERT INTO tycoon.wallets(player,coins) VALUES($1,912),($2,385)",[existing,legacy]);
    await db.query("INSERT INTO game_economy.personal_wallet_bigint_ready_players(player) VALUES($1)",[existing]);
    await db.query("SELECT game_economy.migrate_personal_wallet_bigint_v1($1)",[existing]);
    await db.query("INSERT INTO game_economy.server_super_coin_wallet_v1 VALUES($1,123),($2,47)",[existing,legacy]);
    await db.query("INSERT INTO tycoon.game_saves VALUES($1,'{\"coins\":999999,\"super_coins\":777777}')",[newcomer]);
    await db.exec("SET ROLE anon");
    await assert.rejects(enroll(),{code:"42501"});
    await actor(newcomer,"email");
    await assert.rejects(enroll(),{code:"28000"});
    for (const id of [noEmail,wrongProvider,deleted,anonymous]) {
      await actor(id);
      assert.equal((await enroll()).error,"verified_google_required");
    }
    await actor(newcomer);
    await db.exec("SET walletfixture.blocked='1'");
    await assert.rejects(enroll(),{code:"42501"});
    await db.exec("RESET walletfixture.blocked");
    assert.equal((await enroll()).error,"wallet_rollout_disabled");
    await db.exec("RESET ROLE; UPDATE game_economy.personal_wallet_bigint_rollout SET enabled=true,legacy_writers_fenced=true");
    await actor(newcomer);
    assert.deepEqual(await enroll(),{enabled:true,balance:0,source:"server_wallet_bigint"});
    assert.equal((await enroll()).balance,0);
    await actor(legacy);
    assert.equal((await enroll()).balance,385);
    assert.equal((await enroll()).balance,385);
    await actor(existing);
    assert.equal((await enroll()).balance,912);
    await db.exec("RESET ROLE");
    assert.deepEqual((await db.query("SELECT balance::int FROM game_economy.server_super_coin_wallet_v1 ORDER BY player")).rows.map(r=>r.balance),[123,0,47]);
    assert.deepEqual((await row("SELECT payload FROM tycoon.game_saves WHERE player=$1",[newcomer])).payload,{coins:999999,super_coins:777777});
    assert.equal((await row("SELECT count(*)::int AS n FROM game_economy.personal_wallet_bigint_operations")).n,3);
    await assert.rejects(()=>db.query("UPDATE tycoon.wallets SET coins=999 WHERE player=$1",[legacy]),{code:"55000"});
    console.log("PASS default wallets: verified Google, rollout and sanctions, first login, trusted balance migration, replay, local save isolation");
  } finally { await db.close(); }
}

main().catch(e=>{console.error(e);process.exitCode=1;});
