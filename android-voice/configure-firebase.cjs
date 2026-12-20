const fs = require("node:fs");
const path = require("node:path");

const packageName = "com.vozrozhdenie.chr.prototype";
const target = path.join(__dirname, "generated", "firebase", "res", "values", "gift_push.xml");
const input = process.env.VOZ_FIREBASE_ANDROID_JSON;
if (!input) {
  fs.rmSync(target, { force: true });
  console.log("Firebase Android config absent; closed-app push is disabled in this build.");
} else {
  try {
    const config = JSON.parse(input);
    const client = config.client.find(c => c.client_info?.android_client_info?.package_name === packageName);
    const entries = {
      google_app_id: client?.client_info?.mobilesdk_app_id,
      gcm_defaultSenderId: config.project_info?.project_number,
      project_id: config.project_info?.project_id,
      google_api_key: client?.api_key?.[0]?.current_key,
    };
    if (Object.values(entries).some(v => typeof v !== "string" || !/^[0-9A-Za-z:_-]+$/.test(v))) {
      throw new Error("Missing required Firebase project settings");
    }
    fs.mkdirSync(path.dirname(target), { recursive: true });
    fs.writeFileSync(target, "<resources>\n" + Object.entries(entries).map(([k, v]) =>
      '  <string name="' + k + '" translatable="false">' + v + "</string>").join("\n") + "\n</resources>\n");
    console.log("Firebase Android resources configured for the game package.");
  } catch {
    console.error("Firebase Android config is invalid or does not include " + packageName + ".");
    process.exitCode = 1;
  }
}
