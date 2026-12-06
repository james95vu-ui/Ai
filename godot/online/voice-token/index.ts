const encoder = new TextEncoder();
const base64url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes)).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
const encode = (value: unknown) => base64url(encoder.encode(JSON.stringify(value)));
const reply = (status: number, body: unknown) =>
  Response.json(body, { status, headers: { "Cache-Control": "no-store" } });

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return reply(405, { error: "method" });
  const auth = req.headers.get("Authorization");
  if (!auth || !/^Bearer [^ ]+$/.test(auth)) return reply(401, { error: "login_required" });

  const base = Deno.env.get("SUPABASE_URL");
  const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const authKey = Deno.env.get("SUPABASE_ANON_KEY");
  const url = Deno.env.get("LIVEKIT_URL");
  const key = Deno.env.get("LIVEKIT_API_KEY");
  const secret = Deno.env.get("LIVEKIT_API_SECRET");
  if (!base || !service || !authKey || !url || !key || !secret || !/^wss:\/\/[^\s]+$/.test(url)) {
    return reply(503, { error: "voice_not_configured" });
  }

  try {
    const body = await req.json().catch(() => null);
    const id = body?.room_id;
    if (typeof id !== "number" || !Number.isSafeInteger(id) || id < 1) {
      return reply(400, { error: "room_id" });
    }

    const userResponse = await fetch(base + "/auth/v1/user", {
      headers: { apikey: authKey, Authorization: auth },
      signal: AbortSignal.timeout(5000),
    });
    if (!userResponse.ok) return reply(401, { error: "login_required" });
    const user = await userResponse.json();
    if (typeof user.id !== "string" || user.is_anonymous !== false) {
      return reply(403, { error: "account_required" });
    }

    const read = async (table: string, params: Record<string, string>) => {
      const result = await fetch(base + "/rest/v1/" + table + "?" + new URLSearchParams(params), {
        headers: { apikey: service, Authorization: "Bearer " + service },
        signal: AbortSignal.timeout(5000),
      });
      if (!result.ok) {
        console.error("voice_database_read", table, result.status);
        throw new Error("database");
      }
      return await result.json();
    };

    const rooms = await read("game_public_rooms", {
      select: "city_id", id: "eq." + id, kind: "eq.voice", enabled: "eq.true",
    });
    if (rooms.length !== 1) return reply(403, { error: "room_unavailable" });
    const cities = await read("cities", { select: "display_name", id: "eq." + rooms[0].city_id });
    if (cities.length !== 1) return reply(403, { error: "room_unavailable" });
    const now = new Date().toISOString();
    const [members, sanctions, mutes] = await Promise.all([
      read("city_members", { select: "city", user_id: "eq." + user.id, city: "eq." + cities[0].display_name, limit: "1" }),
      read("game_player_sanctions", {
        select: "id", player: "eq." + user.id, scope: "in.(public_chat,gameplay)",
        revoked_at: "is.null", starts_at: "lte." + now, or: "(ends_at.is.null,ends_at.gt." + now + ")", limit: "1",
      }),
      read("game_public_room_mutes", {
        select: "room_id", room_id: "eq." + id, player: "eq." + user.id, until_at: "gt." + now, limit: "1",
      }),
    ]);
    if (!members.length) return reply(403, { error: "city_membership_required" });
    if (sanctions.length) return reply(403, { error: "restricted" });

    const room = "voice-" + id;
    const canPublish = mutes.length === 0;
    const timestamp = Math.floor(Date.now() / 1000);
    const claims = {
      iss: key, sub: user.id, nbf: timestamp - 5, exp: timestamp + 300,
      video: { roomJoin: true, room, canSubscribe: true, canPublish, canPublishSources: ["microphone"], canPublishData: false },
    };
    const unsigned = encode({ alg: "HS256", typ: "JWT" }) + "." + encode(claims);
    const signingKey = await crypto.subtle.importKey("raw", encoder.encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
    const signature = await crypto.subtle.sign("HMAC", signingKey, encoder.encode(unsigned));
    return reply(200, {
      url, room, token: unsigned + "." + base64url(new Uint8Array(signature)), expires_in: 300, can_publish: canPublish,
    });
  } catch (error) {
    console.error("voice_token_failure", error instanceof Error ? error.name : "unknown");
    return reply(500, { error: "voice_request_failed" });
  }
});
