const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const {PGlite} = require("@electric-sql/pglite");

async function main() {
  const { dispatch, fcmMessage } = await import("../functions/transfer-push/delivery.mjs");
  const db = new PGlite();
  const uid = n => "00000000-0000-4000-8000-" + String(n).padStart(12,"0");
  const [a,b,x,y,z,lease,lease2,n1,n2,n3] = [1,2,11,12,13,31,32,51,52,53].map(uid);
  const ta="tokenA-"+ "a".repeat(60), tb="tokenB-"+ "b".repeat(60), tc="tokenC-"+ "c".repeat(60);
  const read = filename => fs.readFileSync(path.join(__dirname,"..","migrations",filename),"utf8");
  const val = async (q,args) => (await db.query(q,args)).rows[0].v;
  const rows = async (q,args) => (await db.query(q,args)).rows;
  const actor = async (id,role="authenticated") => {
    await db.exec("RESET ROLE");
    await db.query("SELECT set_config('fixture.actor',$1,false)",[id]);
    await db.exec("SET ROLE " + role);
  };
  const bind=(binding,token=null)=>val("SELECT public.game_transfer_push_bind_v1($1,$2) AS v",[binding,token]);
  const claim=(key)=>rows("SELECT * FROM public.game_transfer_push_claim_v1($1)",[key]);
  const finish=(key,row,status)=>val("SELECT public.game_transfer_push_finish_v1($1,$2,$3,$4,$5) AS v",[key,row.notice_id,row.binding,row.token,status]);
  const receipt=(id)=>db.query("INSERT INTO game_economy.super_gift_receipts_v1 VALUES ($1,$2,$3,100,now()) ON CONFLICT DO NOTHING",[id,a,b]);
  try {
    await db.exec(`
      CREATE ROLE anon; CREATE ROLE authenticated; CREATE ROLE service_role;
      CREATE SCHEMA auth; CREATE SCHEMA game_economy; CREATE SCHEMA tycoon;
      CREATE TABLE auth.users(id uuid PRIMARY KEY);
      CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$SELECT nullif(current_setting('fixture.actor',true),'')::uuid$$;
      CREATE FUNCTION auth.jwt() RETURNS jsonb LANGUAGE sql STABLE AS $$SELECT '{"app_metadata":{"provider":"google"}}'::jsonb$$;
      CREATE FUNCTION public.game_assert_gameplay_allowed() RETURNS void LANGUAGE sql AS $$ SELECT $$;
      CREATE TABLE public.game_player_profiles(player uuid PRIMARY KEY,nickname text);
      CREATE TABLE game_economy.super_gift_receipts_v1(id uuid PRIMARY KEY,sender uuid,recipient uuid,amount int,created_at timestamptz);
    `);
    const construction=read("20261214000000_private_construction.sql");
    await db.exec(construction.slice(construction.indexOf("create function tycoon.private_build_actor()"),construction.indexOf("create function tycoon.private_build_city(")));
    await db.exec(read("20270210000000_supercoin_transfer_inbox.sql"));
    await db.exec(read("20270211000000_clear_transfer_notifications.sql"));
    await db.exec(read("20270219000000_transfer_push.sql"));
    await db.query("INSERT INTO auth.users VALUES($1),($2)",[a,b]);
    await receipt(n1);
    assert.equal(await val("SELECT count(*)::int AS v FROM game_economy.transfer_push_outbox"),0);
    await actor(b,"anon");
    await assert.rejects(()=>bind(x,ta),{code:"42501"});
    await actor(b);
    await assert.rejects(()=>claim(lease),{code:"42501"});
    await assert.rejects(()=>rows("SELECT * FROM game_economy.transfer_push_device"),{code:"42501"});
    assert.equal(await bind(x,"bad"),false);
    assert.equal(await bind(x,ta),true);
    assert.equal(await bind(y,tb),true);
    await actor(a);
    assert.equal(await bind(x),false);
    assert.equal(await bind(x,tc),false);
    assert.equal(await bind(z,tc),true);
    await db.exec("RESET ROLE");
    await receipt(n2); await receipt(n2);
    await actor("", "service_role");
    const jobs=await claim(lease);
    assert.equal(jobs.length,2);
    assert.deepEqual(jobs.map(x=>x.token).sort(),[ta,tb]);
    assert.equal((await claim(lease2)).length,0);
    assert.equal(await finish(lease2,jobs[0],"sent"),false);
    const results=await dispatch(jobs,async row=>{
      assert.deepEqual(fcmMessage(row).message.data,{kind:"transfer_received",receipt:row.notice_id,binding:row.binding});
      assert.equal("notification" in fcmMessage(row).message,false,"display must enforce local account binding");
      if(row.token===ta) return {ok:true};
      return {ok:false,body:{error:{details:[{"@type":"type.googleapis.com/google.firebase.fcm.v1.FcmError",errorCode:"UNREGISTERED"}]}}};
    },(row,status)=>finish(lease,row,status));
    assert.deepEqual(results,{sent:1,unregistered:1,retry:0,finish_failed:0});
    await db.exec("RESET ROLE");
    assert.equal(await val("SELECT count(*)::int AS v FROM game_economy.transfer_push_device"),2);
    await receipt(n3);
    await actor("", "service_role");
    const pending=await claim(lease);
    assert.equal(pending.length,1);
    assert.equal(await finish(lease,pending[0],"retry"),true);
    assert.equal((await claim(lease2)).length,0);
    await actor(b);
    assert.equal(await bind(x),true);
    await db.exec("RESET ROLE");
    assert.equal(await val("SELECT count(*)::int AS v FROM game_economy.transfer_push_outbox"),0);
    assert.deepEqual(await dispatch([jobs[0]], async()=>{ throw new Error("offline"); },async(_,result)=>assert.equal(result,"retry")),{sent:0,unregistered:0,retry:1,finish_failed:0});
    console.log("PASS transfer push: confirmed receipt only, distinct devices, replays, opt-out, account isolation, worker grants and retry");
  } finally { await db.close(); }
}

main().catch(e=>{console.error(e.message,e.code,e.where);process.exitCode=1;});
