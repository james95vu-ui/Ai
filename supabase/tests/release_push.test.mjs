import test from "node:test";
import assert from "node:assert/strict";
import { releaseCandidate, releaseMessage, publishLatestRelease } from "../functions/transfer-push/release.mjs";

const valid = { tag_name: "v0.9.9", draft: false, prerelease: false, published_at: "2025-01-01T10:00:00Z",
  assets: [{ state: "uploaded", size: 12, name: "game-release.apk" }] };
test("only published stable APK releases qualify", () => {
  assert.deepEqual(releaseCandidate(valid), { version: "0.9.9", code: 90009, published: "2025-01-01T10:00:00.000Z" });
  for (const patch of [{ draft: true }, { prerelease: true }, { tag_name: "v0.9.9-beta" }, { assets: [] },
    { assets: [{ state: "uploaded", size: 12, name: "candidate.zip" }] }, { published_at: "invalid" },
    { published_at: "2999-01-01T00:00:00Z" }]) assert.equal(releaseCandidate({ ...valid, ...patch }), null);
});
test("stable release announces once and includes no personal data", async t => {
  const calls = [];
  let sent = false;
  t.mock.method(globalThis, "fetch", async () => Response.json(valid));
  const rpc = async (name, args) => {
    if (name.endsWith("claim_v1")) return !sent;
    sent = true;
    return true;
  };
  const send = async payload => { calls.push(payload); return { ok: true }; };
  assert.deepEqual(await publishLatestRelease(rpc, send), { release: "sent", version: "0.9.9" });
  assert.deepEqual(await publishLatestRelease(rpc, send), { release: "unchanged" });
  assert.deepEqual(calls, [releaseMessage("0.9.9")]);
  assert.deepEqual(calls[0].message.data, { kind: "game_release", version: "0.9.9" });
});
test("no release never calls the queue or sends a push", async t => {
  t.mock.method(globalThis, "fetch", async () => new Response(null, { status: 404 }));
  const never = async () => assert.fail("unexpected side effect");
  assert.deepEqual(await publishLatestRelease(never, never), { release: "none" });
});
