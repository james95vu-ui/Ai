import { GoogleAuth } from "npm:google-auth-library@10.5.0";
import { timingSafeEqual } from "node:crypto";
import { dispatch, fcmMessage } from "./delivery.mjs";
import { publishLatestRelease, RELEASE_TOPIC } from "./release.mjs";

const json = (body: object, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json" } });
const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const serviceAccount = Deno.env.get("TRANSFER_PUSH_FIREBASE_SERVICE_ACCOUNT") ?? "";
let google: GoogleAuth | undefined;
let firebaseProject = "";

async function authorized(request: Request) {
  const given = request.headers.get("x-transfer-push-key") ?? "";
  if (!/^[0-9a-f]{64}$/.test(given) || !supabaseUrl || !serviceKey) return false;
  const verifier = await rpc("game_transfer_push_scheduler_verifier_v1", {});
  if (typeof verifier !== "string" || !/^[0-9a-f]{64}$/.test(verifier)) return false;
  const expected = Uint8Array.from(verifier.match(/../g)!, byte => parseInt(byte, 16));
  const actual = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(given)));
  return timingSafeEqual(expected, actual);
}

async function rpc(name: string, args: object) {
  const response = await fetch(supabaseUrl + "/rest/v1/rpc/" + name, {
    method: "POST",
    headers: { apikey: serviceKey, authorization: "Bearer " + serviceKey, "content-type": "application/json" },
    body: JSON.stringify(args),
    signal: AbortSignal.timeout(8_000),
  });
  if (!response.ok) throw new Error("Push queue RPC failed");
  return await response.json();
}

Deno.serve(async (request) => {
  if (request.method !== "POST") return json({ error: "method_not_allowed" }, 405);
  if (!await authorized(request).catch(() => false)) return json({ error: "unauthorized" }, 401);
  if (!supabaseUrl || !serviceKey || !serviceAccount) return json({ error: "not_configured" }, 503);
  try {
    if (!google) {
      const account = JSON.parse(serviceAccount);
      if (account.type !== "service_account" || !/^[a-z0-9-]{6,45}$/.test(account.project_id) ||
          !account.client_email || !account.private_key) return json({ error: "not_configured" }, 503);
      firebaseProject = account.project_id;
      // Use Google's maintained library to obtain a short-lived access token.
      google = new GoogleAuth({
        credentials: { client_email: account.client_email, private_key: account.private_key },
        scopes: ["https://www.googleapis.com/auth/firebase.messaging"],
      });
    }
    const client = await google.getClient();
    const { token } = await client.getAccessToken();
    if (!token) return json({ error: "provider_unavailable" }, 503);
    if (request.headers.get("x-transfer-push-probe") === "1") {
      const probe = await fetch("https://fcm.googleapis.com/v1/projects/" + firebaseProject + "/messages:send", {
        method: "POST",
        headers: { authorization: "Bearer " + token, "content-type": "application/json" },
        body: JSON.stringify({ validate_only: true, message: { topic: request.headers.get("x-game-release-check") === "1" ? RELEASE_TOPIC : "transfer-push-healthcheck", data: { kind: "healthcheck" } } }),
        signal: AbortSignal.timeout(7_000),
      });
      return probe.ok ? json({ firebase_validated: true }) : json({ error: "firebase_validation_failed", status: probe.status }, 503);
    }
    if (request.headers.get("x-game-release-check") === "1") {
      return json(await publishLatestRelease(rpc, payload => fetch(
        "https://fcm.googleapis.com/v1/projects/" + firebaseProject + "/messages:send", {
          method: "POST",
          headers: { authorization: "Bearer " + token, "content-type": "application/json" },
          body: JSON.stringify(payload), signal: AbortSignal.timeout(7_000),
        },
      )));
    }
    const lease = crypto.randomUUID();
    const rows = await rpc("game_transfer_push_claim_v1", { p_lease: lease });
    const results = await dispatch(rows, async (row) => {
      const response = await fetch("https://fcm.googleapis.com/v1/projects/" + firebaseProject + "/messages:send", {
        method: "POST",
        headers: { authorization: "Bearer " + token, "content-type": "application/json" },
        body: JSON.stringify(fcmMessage(row)),
        signal: AbortSignal.timeout(7_000),
      });
      return { ok: response.ok, body: await response.json().catch(() => null) };
    }, async (row, result) => {
      await rpc("game_transfer_push_finish_v1", {
        p_lease: lease, p_notice: row.notice_id, p_binding: row.binding, p_token: row.token, p_result: result,
      });
    });
    return json(results);
  } catch {
    // Never log tokens, service-account material, push payloads, or provider error objects.
    return json({ error: "push_worker_unavailable" }, 503);
  }
});
