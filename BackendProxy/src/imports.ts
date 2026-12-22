// Public import API, Universal Link web fallback card, AASA, and OpenAI domain challenge.

import { createTemporaryWidgetImport } from "./mcp";
import { APP_STORE_URL, buildPreviewAppHTML } from "./preview";
import type { Env, ExecutionContext } from "./types";

const MAX_CREATE_BODY_BYTES = 48_000;

const APPLE_APP_ID = "8D4TS9AD59.app.aiwidgetmaker";

export function handleAASA(): Response {
  const body = {
    applinks: {
      apps: [],
      details: [
        {
          appIDs: [APPLE_APP_ID],
          components: [{ "/": "/open/*" }],
        },
      ],
    },
  };
  return new Response(JSON.stringify(body), {
    status: 200,
    headers: {
      "content-type": "application/json",
      "cache-control": "public, max-age=3600",
    },
  });
}

export function handleOpenAIAppsChallenge(env: Env): Response {
  const token = (env.OPENAI_APPS_CHALLENGE || "").trim();
  if (!token) {
    return new Response("OPENAI_APPS_CHALLENGE not configured", {
      status: 404,
      headers: { "content-type": "text/plain; charset=utf-8" },
    });
  }
  return new Response(token, {
    status: 200,
    headers: { "content-type": "text/plain; charset=utf-8", "cache-control": "no-store" },
  });
}

export async function handleCreateImport(
  req: Request,
  env: Env,
  ctx?: ExecutionContext
): Promise<Response> {
  const rawBody = await req.text();
  if (rawBody.length > MAX_CREATE_BODY_BYTES) {
    return new Response(JSON.stringify({ ok: false, error: "payload_too_large" }), {
      status: 413,
      headers: { "content-type": "application/json", "access-control-allow-origin": "*" },
    });
  }
  let body: Record<string, unknown>;
  try {
    body = JSON.parse(rawBody) as Record<string, unknown>;
  } catch {
    return new Response(JSON.stringify({ ok: false, error: "invalid_json" }), {
      status: 400,
      headers: { "content-type": "application/json", "access-control-allow-origin": "*" },
    });
  }
  const specInput =
    typeof body.spec_json === "string"
      ? body.spec_json
      : body.spec && typeof body.spec === "object"
      ? JSON.stringify(body.spec)
      : "";
  const snapInput =
    typeof body.initial_snapshot_json === "string"
      ? body.initial_snapshot_json
      : body.initialSnapshot && typeof body.initialSnapshot === "object"
      ? JSON.stringify(body.initialSnapshot)
      : undefined;

  const created = await createTemporaryWidgetImport(env, ctx, {
    title: typeof body.title === "string" ? body.title : undefined,
    spec_json: specInput,
    initial_snapshot_json: snapInput,
  });
  if (!created.ok) {
    return new Response(JSON.stringify({ ok: false, error: "invalid_spec", errors: created.errors }), {
      status: 400,
      headers: { "content-type": "application/json", "access-control-allow-origin": "*" },
    });
  }
  return new Response(
    JSON.stringify({
      ok: true,
      id: created.id,
      title: created.title,
      edit_token: created.edit_token,
      import_url: created.import_url,
      expires_at: created.expires_at,
    }),
    {
      status: 201,
      headers: {
        "content-type": "application/json",
        "cache-control": "no-store",
        "access-control-allow-origin": "*",
      },
    }
  );
}

export async function handleGetImport(env: Env, id: string): Promise<Response> {
  if (!id || id.length > 64 || !/^[A-Za-z0-9_-]+$/.test(id)) {
    return new Response(JSON.stringify({ error: "invalid_id" }), {
      status: 400,
      headers: { "content-type": "application/json", "access-control-allow-origin": "*" },
    });
  }
  const row = await env.DB.prepare(
    "SELECT id, envelope_type, title, spec_json, snapshot_json, expires_at FROM widget_imports WHERE id = ?"
  )
    .bind(id)
    .first<{
      id: string;
      envelope_type: string;
      title: string;
      spec_json: string;
      snapshot_json: string;
      expires_at: string;
    }>();

  if (!row) {
    return new Response(JSON.stringify({ error: "not_found" }), {
      status: 404,
      headers: { "content-type": "application/json", "access-control-allow-origin": "*" },
    });
  }
  if (Date.parse(row.expires_at.replace(" ", "T") + "Z") < Date.now()) {
    return new Response(JSON.stringify({ error: "expired" }), {
      status: 410,
      headers: { "content-type": "application/json", "access-control-allow-origin": "*" },
    });
  }

  return new Response(
    JSON.stringify({
      id: row.id,
      type: row.envelope_type || "widget",
      title: row.title,
      spec: JSON.parse(row.spec_json),
      initialSnapshot: JSON.parse(row.snapshot_json || "{}"),
      expiresAt: row.expires_at,
    }),
    {
      status: 200,
      headers: {
        "content-type": "application/json",
        "cache-control": "private, max-age=30",
        "access-control-allow-origin": "*",
      },
    }
  );
}

export async function handleOpenLandingPage(env: Env, id: string): Promise<Response> {
  const safeId = /^[A-Za-z0-9_-]{4,64}$/.test(id) ? id : "";
  const row = safeId
    ? await env.DB.prepare(
        "SELECT title, spec_json, snapshot_json, expires_at FROM widget_imports WHERE id = ?"
      )
        .bind(safeId)
        .first<{ title: string; spec_json: string; snapshot_json: string; expires_at: string }>()
    : null;

  const isExpired = row ? Date.parse(row.expires_at.replace(" ", "T") + "Z") < Date.now() : true;
  if (!row || isExpired) {
    const html = `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>${isExpired && row ? "Widget Link Expired" : "Widget Not Found"} — AI Widget Maker</title>
<style>
  body{margin:0;font-family:-apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,sans-serif;background:#0b1120;color:#f8fafc;display:flex;min-height:100vh;align-items:center;justify-content:center;padding:24px}
  .card{max-width:420px;width:100%;background:#111827;border:1px solid rgba(255,255,255,.1);border-radius:24px;padding:32px;text-align:center}
  h1{margin:0 0 10px;font-size:24px}p{margin:0 0 24px;color:#94a3b8;line-height:1.5;font-size:15px}
  a{display:block;padding:14px 20px;border-radius:14px;background:#2563eb;color:#fff;font-weight:600;text-decoration:none}
</style>
</head>
<body><div class="card">
  <h1>${isExpired && row ? "This link has expired" : "Widget link not found"}</h1>
  <p>Shared widget links last 24 hours. Ask Claude or ChatGPT to generate a fresh link, or explore 140+ free templates inside AI Widget Maker.</p>
  <a href="${APP_STORE_URL}">Get AI Widget Maker on iOS</a>
</div></body></html>`;
    return new Response(html, {
      status: row ? 410 : 404,
      headers: { "content-type": "text/html; charset=utf-8" },
    });
  }

  let spec: Record<string, unknown> = {};
  let snap: Record<string, unknown> = {};
  try { spec = JSON.parse(row.spec_json) as Record<string, unknown>; } catch {}
  try { snap = JSON.parse(row.snapshot_json || "{}") as Record<string, unknown>; } catch {}

  const html = buildPreviewAppHTML(
    {
      id: safeId,
      title: row.title,
      import_url: `https://aiwidgetmaker.app/open/${safeId}`,
      deep_link: `aiwidgetmaker://import?id=${encodeURIComponent(safeId)}`,
      expires_at: row.expires_at,
      spec,
      initialSnapshot: snap,
    },
    { standalone: true }
  );

  return new Response(html, {
    status: 200,
    headers: { "content-type": "text/html; charset=utf-8", "cache-control": "private, max-age=30" },
  });
}

export function handleConnectorRedirect(env: Env, target: "claude" | "chatgpt" | "gemini"): Response {
  const configuredMap = {
    claude: env.CLAUDE_PLUGIN_URL,
    chatgpt: env.CHATGPT_PLUGIN_URL,
    gemini: env.GEMINI_PLUGIN_URL,
  };
  const configured = configuredMap[target]?.trim();
  if (configured && configured.startsWith("https://")) {
    return new Response(null, {
      status: 302,
      headers: { Location: configured, "cache-control": "no-store" },
    });
  }

  const meta = {
    chatgpt: {
      name: "ChatGPT",
      kind: "Plugin",
      step: "Open <strong>Settings → Apps &amp; Connectors</strong> (Developer Mode) in ChatGPT and paste this link.",
    },
    claude: {
      name: "Claude",
      kind: "Connector",
      step: "Open <strong>Settings → Connectors → Add custom connector</strong> in Claude and paste this link.",
    },
    gemini: {
      name: "Gemini",
      kind: "Connector",
      step: "Open <strong>Customization → Connected Services → + Custom</strong> in Gemini and paste this link.",
    },
  }[target];
  const { name, kind, step: stepText } = meta;
  const mcpUrl = "https://aiwidgetmaker.app/mcp";

  const introText =
    target === "gemini"
      ? "Google does not offer a public Gemini connector directory yet, so you can connect directly using our MCP link (Gemini Web custom MCP where available, Gemini Enterprise, or Gemini CLI):"
      : `Our official ${name} directory listing is coming soon. In the meantime, you can connect right away in seconds:`;

  const html = `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Add AI Widget Maker ${kind} to ${name}</title>
<style>
  *{box-sizing:border-box}
  body{margin:0;font-family:-apple-system,BlinkMacSystemFont,"SF Pro Display","Segoe UI",Roboto,sans-serif;background:#0b1120;color:#f8fafc;display:flex;min-height:100vh;align-items:center;justify-content:center;padding:24px}
  .card{max-width:440px;width:100%;background:#111827;border:1px solid rgba(255,255,255,.10);border-radius:26px;padding:28px;text-align:center}
  h1{margin:0 0 10px;font-size:22px;font-weight:800}
  p{margin:0 0 18px;color:#94a3b8;line-height:1.5;font-size:14px}
  .url-box{background:#0f172a;border:1px solid rgba(255,255,255,.12);border-radius:14px;padding:13px 14px;font-family:ui-monospace,Menlo,monospace;font-size:13px;color:#93c5fd;margin-bottom:14px;word-break:break-all}
  .btn{display:block;width:100%;padding:14px 18px;border-radius:14px;border:0;background:#2563eb;color:#fff;font-weight:700;font-size:15px;cursor:pointer;text-decoration:none;font-family:inherit;margin-bottom:10px}
  .ghost{background:transparent;color:#94a3b8;font-weight:600;font-size:13px;padding:10px 18px;margin-bottom:0}
</style>
</head>
<body><main class="card">
  <h1>Add to ${name} (${kind})</h1>
  <p>${introText}</p>
  <p>${stepText}</p>
  <div class="url-box">${mcpUrl}</div>
  <button class="btn" id="copyBtn" type="button">Copy MCP Link</button>
  <a class="btn ghost" href="${APP_STORE_URL}">Get AI Widget Maker on iOS</a>
</main>
<script>
  document.getElementById("copyBtn").addEventListener("click", async function() {
    try { await navigator.clipboard.writeText("${mcpUrl}"); this.textContent = "Copied!"; }
    catch (e) { window.prompt("Copy this link:", "${mcpUrl}"); }
    setTimeout(() => { this.textContent = "Copy MCP Link"; }, 1800);
  });
</script>
</body></html>`;

  return new Response(html, {
    status: 200,
    headers: { "content-type": "text/html; charset=utf-8", "cache-control": "public, max-age=300" },
  });
}
