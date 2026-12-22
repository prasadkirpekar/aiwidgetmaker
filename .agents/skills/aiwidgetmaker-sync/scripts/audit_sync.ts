#!/usr/bin/env bun
/**
 * Read-only drift audit for AI Widget Maker across iOS, BackendProxy, plugin/, website/, docs, and ASC.
 * Never prints secrets or modifies any file or remote service.
 */
import crypto from "crypto";
import fs from "fs";
import path from "path";

const ROOT = "/Users/prasad/Documents/Projects/AIWidgetMaker";
const read = (rel: string) => {
  try {
    return fs.readFileSync(path.join(ROOT, rel), "utf8");
  } catch {
    return "";
  }
};

function find(re: RegExp, text: string): string {
  return text.match(re)?.[1] ?? "?";
}

console.log("=== 1. VERSIONS & FLAGS (LOCAL) ===");
const proj = read("project.yml");
const appVersion = find(/MARKETING_VERSION:\s*"([^"]+)"/, proj);
const buildNum = find(/CURRENT_PROJECT_VERSION:\s*"([^"]+)"/, proj);
const migrator = read("SharedKit/Sources/SharedKit/Models/WidgetSpecMigrator.swift");
const swiftSchema = find(/currentVersion\s*=\s*(\d+)/, migrator);
const flags = read("SharedKit/Sources/SharedKit/Models/FeatureFlags.swift");
const pluginJson = JSON.parse(read("plugin/.claude-plugin/plugin.json") || "{}");
const geminiJson = JSON.parse(read("plugin/gemini-extension.json") || "{}");
const seedJson = JSON.parse(read("BackendProxy/scripts/templates_seed.json") || '{"templates":[]}');
const seedCount = seedJson.templates?.length ?? 0;
const seedBadSv = (seedJson.templates || []).filter(
  (t: { spec?: { spec?: { schemaVersion?: number } } }) => t?.spec?.spec?.schemaVersion !== Number(swiftSchema)
).length;
const backendTypes = read("BackendProxy/src/types.ts");
const serverSchemaKey = find(/export const SCHEMA_VERSION = "([^"]+)"/, backendTypes);

console.log({
  appVersion,
  buildNum,
  swiftSchema: Number(swiftSchema),
  serverSchemaKey,
  pluginVersion: pluginJson.version,
  geminiExtVersion: geminiJson.version,
  seedCount,
  seedBadSv,
  featureFlags: {
    hostedCreditsAndIAP: /hostedCreditsAndIAP\s*=\s*true/.test(flags),
    healthKit: /healthKit\s*=\s*true/.test(flags),
    locationWeather: /locationWeather\s*=\s*true/.test(flags),
    remoteDataSourcesAndMCP: /remoteDataSourcesAndMCP\s*=\s*true/.test(flags),
    customLocalLLM: /customLocalLLM\s*=\s*true/.test(flags),
    calendarAndReminders: /calendarAndReminders\s*=\s*true/.test(flags),
  },
});

console.log("\n=== 2. STALE COPY CHECKS (LOCAL) ===");
const warnings: string[] = [];
const checkNoMatch = (file: string, re: RegExp, label: string) => {
  const txt = read(file);
  if (re.test(txt)) warnings.push(`${file}: ${label}`);
};
checkNoMatch("website/src/app/pricing/page.tsx", /NO CREDIT PACKS|no credit packs|all 8\b/i, "stale pricing/template copy");
checkNoMatch("website/src/app/gallery/page.tsx", /Eight offline/i, "stale 'Eight offline' copy");
checkNoMatch("website/src/app/download/page.tsx", /#install|CONNECTS AT LAUNCH|8 offline templates/i, "placeholder App Store link or stale template count");
checkNoMatch("BackendProxy/src/prompts.ts", /schemaVersion["\\]*[:(]\s*2\b/, "stale schemaVersion 2 in prompts.ts");
checkNoMatch("LLD.md", /schemaVersion["']?\s*[:=]\s*2\b|Schema v2/i, "stale schema v2 in LLD.md");
checkNoMatch("README.md", /Schema v2/i, "stale schema v2 in README.md");
checkNoMatch("plugin/SUBMISSION_CHECKLIST.md", /Gemini.*directory listing is coming soon/i, "inaccurate Gemini directory claim");
checkNoMatch("BackendProxy/src/imports.ts", /target === "gemini"[\s\S]{0,40}directory listing is coming soon/i, "inaccurate Gemini redirect copy");
if (seedBadSv > 0) warnings.push(`templates_seed.json: ${seedBadSv} templates do not match schemaVersion=${swiftSchema}`);
if (pluginJson.version !== `${appVersion}.0` && pluginJson.version !== appVersion) {
  warnings.push(`plugin.json version ${pluginJson.version} differs from app version ${appVersion}`);
}
if (geminiJson.version !== `${appVersion}.0` && geminiJson.version !== appVersion) {
  warnings.push(`gemini-extension.json version ${geminiJson.version} differs from app version ${appVersion}`);
}
console.log(warnings.length ? warnings.map((w) => `WARN: ${w}`).join("\n") : "OK: No local drift warnings.");

console.log("\n=== 3. LIVE ENDPOINTS ===");
for (const url of [
  "https://api.aiwidgetmaker.app/health",
  "https://api.aiwidgetmaker.app/v1/schema/manifest",
  "https://aiwidgetmaker.app/",
  "https://aiwidgetmaker.app/features/",
  "https://aiwidgetmaker.app/studio/",
  "https://aiwidgetmaker.app/gallery/",
  "https://aiwidgetmaker.app/plugins/",
  "https://aiwidgetmaker.app/pricing/",
  "https://aiwidgetmaker.app/byok/",
  "https://aiwidgetmaker.app/data-sources/",
  "https://aiwidgetmaker.app/widgets/",
  "https://aiwidgetmaker.app/download/",
  "https://aiwidgetmaker.app/support/",
  "https://aiwidgetmaker.app/support/faq/",
  "https://aiwidgetmaker.app/contact/",
  "https://aiwidgetmaker.app/changelog/",
  "https://aiwidgetmaker.app/privacy/",
  "https://aiwidgetmaker.app/terms/",
  "https://aiwidgetmaker.app/chatgpt",
  "https://aiwidgetmaker.app/claude",
  "https://aiwidgetmaker.app/gemini",
]) {
  try {
    const r = await fetch(url);
    let extra = "";
    if (url.endsWith("/health")) {
      const j = (await r.json()) as { schemaVersion?: string; models?: { primary?: string } };
      extra = `sv=${j.schemaVersion} primary=${j.models?.primary}`;
    } else if (url.endsWith("/manifest")) {
      const j = (await r.json()) as { schemaVersion?: number; layouts?: unknown[]; computedOps?: unknown[] };
      extra = `sv=${j.schemaVersion} layouts=${j.layouts?.length} ops=${j.computedOps?.length}`;
    } else if (url.startsWith("https://aiwidgetmaker.app/") && url.endsWith("/")) {
      const html = await r.text();
      const canonical = html.match(/rel="canonical" href="([^"]+)"/)?.[1] ?? "MISSING";
      extra = canonical === url ? "canonical=OK" : `WARN: canonical=${canonical}`;
    }
    console.log(`${r.status} ${url} ${extra}`);
  } catch (e) {
    console.log(`ERR ${url} ${String(e)}`);
  }
}

console.log("\n=== 4. APP STORE CONNECT (READ-ONLY) ===");
const keyPath = `${process.env.HOME}/.appstoreconnect/private_keys/AuthKey_P46K46W65K.p8`;
if (!fs.existsSync(keyPath)) {
  console.log("SKIP: ASC .p8 key not found.");
} else {
  const b64 = (b: Buffer | string) => Buffer.from(b).toString("base64").replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  const now = Math.floor(Date.now() / 1000);
  const h = b64(JSON.stringify({ alg: "ES256", kid: "P46K46W65K", typ: "JWT" }));
  const p = b64(JSON.stringify({ iss: "ac0c3a5e-8b65-4ac4-ad45-a6ea2d9bec0a", iat: now, exp: now + 900, aud: "appstoreconnect-v1" }));
  const sig = crypto.sign("sha256", Buffer.from(`${h}.${p}`), { key: fs.readFileSync(keyPath, "utf8"), dsaEncoding: "ieee-p1363" });
  const jwt = `${h}.${p}.${b64(sig)}`;
  const asc = async (p: string) => (await fetch(`https://api.appstoreconnect.apple.com${p}`, { headers: { Authorization: `Bearer ${jwt}` } })).json();
  const vers = (await asc("/v1/apps/6847517404/appStoreVersions?limit=3&include=appStoreVersionLocalizations")) as {
    data?: { attributes?: { versionString?: string; appStoreState?: string } }[];
    included?: { attributes?: { locale?: string; keywords?: string; promotionalText?: string } }[];
  };
  console.log("versions:", (vers.data || []).map((v) => `${v.attributes?.versionString} (${v.attributes?.appStoreState})`));
  const locs = (vers.included || []).filter((i) => i.attributes?.locale === "en-US");
  if (locs[0]?.attributes?.keywords) {
    const kw = locs[0].attributes.keywords;
    console.log("latest keywords:", `(${kw.length}/100)`, kw);
  }
  const builds = (await asc("/v1/builds?filter[app]=6847517404&sort=-uploadedDate&limit=2")) as {
    data?: { attributes?: { version?: string; processingState?: string } }[];
  };
  console.log("latest builds:", (builds.data || []).map((b) => `#${b.attributes?.version} (${b.attributes?.processingState})`));
}
