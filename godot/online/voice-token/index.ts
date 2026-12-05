// Deployment-ready outline; requires a configured LiveKit project and server-side secrets.
// No service-role key, no client-provided room or identity grants.
const response = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "Content-Type": "application/json", "Cache-Control": "no-store" } });
const b64url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes)).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
const encode = (value: unknown) => b64url(new TextEncoder().encode(JSON.stringify(value)));
Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return response({error:"Method not allowed"},405);
  const authorization = req.headers.get("Authorization");
  if (!authorization?.startsWith("Bearer ")) return response({error:"Authentication required"},401);
  const url = Deno.env.get("SUPABASE_URL");
  const key = Deno.env.get("SUPABASE_ANON_KEY");
  const lkUrl = Deno.env.get("LIVEKIT_URL");
  const lkKey = Deno.env.get("LIVEKIT_API_KEY");
  const lkSecret = Deno.env.get("LIVEKIT_API_SECRET");
  if (!url || !key || !lkUrl || !lkKey || !lkSecret) return response({error:"Voice not configured"},503);
  const headers = {Authorization:authorization, apikey:key, "Content-Type":"application/json"};
  const userRes = await fetch(url+"/auth/v1/user",{headers});
  if (!userRes.ok) return response({error:"Invalid session"},401);
  const user = await userRes.json();
  if (typeof user.id !== "string") return response({error:"Invalid session"},401);
  const progress = await fetch(url+"/rest/v1/rpc/city_my_progress",{method:"POST",headers,body:"{}"});
  if (!progress.ok) return response({error:"City membership unavailable"},403);
  const rows = await progress.json();
  const city = rows?.[0]?.city_id;
  if (typeof city !== "string" || !/^[a-z_]+$/.test(city)) return response({error:"Join a city first"},403);
  const sanction = await fetch(url+"/rest/v1/rpc/game_my_sanctions",{method:"POST",headers,body:"{}"});
  if (!sanction.ok) return response({error:"Cannot verify permissions"},403);
  const sanctions = await sanction.json();
  if (!Array.isArray(sanctions) || sanctions.some(s=>["voice","voice_chat","public_chat","gameplay"].includes(s.scope))) return response({error:"Voice access restricted"},403);
  const rooms = await fetch(url+"/rest/v1/game_public_rooms?select=id&kind=eq.voice&enabled=eq.true&city_id=eq."+encodeURIComponent(city),{headers});
  if (!rooms.ok) return response({error:"Voice room unavailable"},403);
  const enabled = await rooms.json();
  if (!Array.isArray(enabled) || enabled.length===0) return response({error:"Voice room disabled"},403);
  const now = Math.floor(Date.now()/1000);
  const room = "city-"+city;
  const claims = {iss:lkKey,sub:user.id,nbf:now-5,exp:now+300,video:{roomJoin:true,room,canSubscribe:true,canPublish:true,canPublishData:false,canPublishSources:["microphone"]}};
  const unsigned = encode({alg:"HS256",typ:"JWT"})+"."+encode(claims);
  const signingKey = await crypto.subtle.importKey("raw",new TextEncoder().encode(lkSecret),{name:"HMAC",hash:"SHA-256"},false,["sign"]);
  const signature = new Uint8Array(await crypto.subtle.sign("HMAC",signingKey,new TextEncoder().encode(unsigned)));
  return response({url:lkUrl,room,token:unsigned+"."+b64url(signature)});
});
