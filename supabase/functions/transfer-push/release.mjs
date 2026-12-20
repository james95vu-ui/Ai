export const RELEASE_TOPIC = "voz_chr_android_releases_v1";

export function releaseCandidate(value) {
  if (!value || value.draft !== false || value.prerelease !== false) return null;
  const version = /^v?((?:0|[1-9][0-9]{0,3})\.(?:0|[1-9][0-9]{0,3})\.(?:0|[1-9][0-9]{0,3}))$/.exec(value.tag_name)?.[1];
  const published = Date.parse(value.published_at);
  if (!version || !Number.isFinite(published) || published > Date.now() ||
      !Array.isArray(value.assets) || !value.assets.some(asset =>
        asset?.state === "uploaded" && asset.size > 0 && typeof asset.name === "string" && /\.apk$/i.test(asset.name))) return null;
  const code = version.split(".").reduce((rank, part) => rank * 10_000 + Number(part), 0);
  return code ? { version, code, published: new Date(published).toISOString() } : null;
}

export function releaseMessage(version) {
  return { message: { topic: RELEASE_TOPIC, data: { kind: "game_release", version },
    android: { priority: "HIGH", ttl: "86400s", collapse_key: "voz_chr_release" } } };
}

export async function publishLatestRelease(rpc, send) {
  const response = await fetch("https://api.github.com/repos/james95vu-ui/Ai/releases/latest", {
    headers: { accept: "application/vnd.github+json", "user-agent": "Vozrozhdenie-CHR-release-monitor" },
    signal: AbortSignal.timeout(8_000),
  });
  if (response.status === 404) return { release: "none" };
  if (!response.ok) throw new Error("Release source unavailable");
  const candidate = releaseCandidate(await response.json());
  if (!candidate) return { release: "none" };
  const lease = crypto.randomUUID();
  if (await rpc("game_release_push_claim_v1", { p_code: candidate.code, p_published: candidate.published, p_lease: lease }) !== true)
    return { release: "unchanged" };
  if (!(await send(releaseMessage(candidate.version))).ok) throw new Error("Release send failed");
  if (await rpc("game_release_push_finish_v1", { p_lease: lease }) !== true) throw new Error("Release receipt lost");
  return { release: "sent", version: candidate.version };
}
