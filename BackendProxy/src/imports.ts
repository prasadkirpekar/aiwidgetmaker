// Public import API, Universal Link web fallback card, AASA, and OpenAI domain challenge.

import { buildPreviewV2FromV1, createTemporaryWidgetImport } from "./mcp";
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
  const stateInput =
    typeof body.state_json === "string"
      ? body.state_json
      : body.state && typeof body.state === "object"
      ? JSON.stringify(body.state)
      : undefined;

  const created = await createTemporaryWidgetImport(env, ctx, {
    title: typeof body.title === "string" ? body.title : undefined,
    spec_json: specInput,
    initial_snapshot_json: snapInput,
    state_json: stateInput,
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

  const parsedSpec = JSON.parse(row.spec_json) as Record<string, unknown>;
  const parsedSnap = JSON.parse(row.snapshot_json || "{}") as Record<string, unknown>;
  const bodyObj: Record<string, unknown> = {
    id: row.id,
    type: row.envelope_type || "widget",
    title: row.title,
    spec: parsedSpec,
    initialSnapshot: parsedSnap,
    expiresAt: row.expires_at,
  };
  if (parsedSpec.format === 2) {
    bodyObj.format = 2;
    bodyObj.state = parsedSnap;
  }

  return new Response(JSON.stringify(bodyObj), {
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

  const previewV2 = spec.format !== 2 ? buildPreviewV2FromV1(spec, snap) : undefined;

  const html = buildPreviewAppHTML(
    {
      id: safeId,
      title: row.title,
      import_url: `https://aiwidgetmaker.app/open/${safeId}`,
      deep_link: `aiwidgetmaker://import?id=${encodeURIComponent(safeId)}`,
      expires_at: row.expires_at,
      spec,
      initialSnapshot: snap,
      ...(spec.format === 2 ? { state: snap } : {}),
      ...(previewV2 ? { previewV2 } : {}),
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

  const mcpUrl = "https://aiwidgetmaker.app/mcp";
  const cliCmd = "gemini extensions install https://github.com/prasadkirpekar/aiwidgetmaker-plugin";
  const claudeModalUrl =
    "https://claude.ai/customize/connectors?modal=add-custom-connector&connectorName=AI%20Widget%20Maker&connectorUrl=https%3A%2F%2Faiwidgetmaker.app%2Fmcp";

  const meta = {
    chatgpt: {
      name: "ChatGPT",
      kind: "Plugin",
      badge: "CHATGPT PLUGIN",
      badgeClass: "badge-blue",
      title: "Add AI Widget Maker to ChatGPT",
      description:
        "Step-by-step setup to connect AI Widget Maker (https://aiwidgetmaker.app/mcp) in ChatGPT and build interactive iPhone Home Screen widgets in one tap.",
      intro:
        "Our official ChatGPT Plugin listing is submitted for OpenAI review. You can connect right now in seconds via Developer Mode — zero API keys and zero subscriptions.",
      steps: [
        "Open <strong>ChatGPT</strong> on web or desktop and go to <strong>Settings → Apps &amp; Connectors</strong>.",
        "Enable <strong>Developer Mode</strong> if prompted, then choose <strong>Create / Add custom MCP</strong>.",
        "Enter <strong>Name:</strong> <code>AI Widget Maker</code>, <strong>URL:</strong> <code>https://aiwidgetmaker.app/mcp</code>, and <strong>Authentication:</strong> <code>None</code>.",
        "Save, start a chat, ask for any widget, and tap the returned link on your iPhone to import it permanently.",
      ],
      secondaryCta: null as null | { label: string; href: string },
      showCli: false,
    },
    claude: {
      name: "Claude",
      kind: "Connector",
      badge: "CLAUDE CONNECTOR",
      badgeClass: "badge-lime",
      title: "Add AI Widget Maker to Claude",
      description:
        "One-click setup to connect AI Widget Maker (https://aiwidgetmaker.app/mcp) in Claude and design native interactive iPhone widgets — works without background token drain.",
      intro:
        "Connect AI Widget Maker to Claude on web or desktop with zero logins and zero API keys. Iterate on the same widget in chat and open the one-tap import link straight on your iPhone.",
      steps: [
        "Tap <strong>Open Add-Connector Modal in Claude →</strong> below, or open <strong>Settings → Connectors → Add custom connector</strong> in Claude.",
        "Enter <strong>Name:</strong> <code>AI Widget Maker</code>.",
        "Paste <strong>URL:</strong> <code>https://aiwidgetmaker.app/mcp</code> and set <strong>Authentication:</strong> <code>None</code>.",
        "Click <strong>Add</strong>, describe any widget in chat (in any language), and tap the link on your iPhone to save it forever.",
      ],
      secondaryCta: { label: "Open Add-Connector Modal in Claude →", href: claudeModalUrl },
      showCli: false,
    },
    gemini: {
      name: "Gemini",
      kind: "Custom MCP",
      badge: "GEMINI CUSTOM MCP",
      badgeClass: "badge-dark",
      title: "Add AI Widget Maker to Google Gemini",
      description:
        "Manual setup guide for connecting AI Widget Maker (https://aiwidgetmaker.app/mcp) to Gemini CLI or Gemini Enterprise custom MCP connections.",
      intro:
        "Google does not offer a public Gemini connector directory yet, so you can connect directly via <strong>Gemini CLI</strong> (one command below) or add our MCP URL to Gemini Enterprise custom MCP connections.",
      steps: [
        "<strong>Gemini CLI (fastest):</strong> run the install command below, or add <code>https://aiwidgetmaker.app/mcp</code> under <code>mcpServers</code> in <code>~/.gemini/settings.json</code>.",
        "<strong>Gemini Enterprise:</strong> open custom MCP connections and add <strong>Name:</strong> <code>AI Widget Maker</code>.",
        "Paste <strong>URL:</strong> <code>https://aiwidgetmaker.app/mcp</code> with <strong>Authentication:</strong> <code>None</code>.",
        "Ask Gemini for any iPhone widget (in any language) and tap the returned link on your iPhone to import it permanently.",
      ],
      secondaryCta: null as null | { label: string; href: string },
      showCli: true,
    },
  }[target];

  const starters = [
    {
      label: "Hydration Ring",
      prompt:
        "Create a Small cobalt hydration ring widget tracking 8 cups of water per day with a live progress ring, +1 button, and Undo.",
    },
    {
      label: "Pickleball Scoreboard",
      prompt:
        "Create a bright lime pickleball scoreboard widget with separate Wins and Losses counters, win percentage, and a one-tap Undo button.",
    },
    {
      label: "Morning Routine Checklist",
      prompt:
        "Build a clean minimal morning routine widget with three tappable checklist items: drink water, stretch, and review my priorities.",
    },
  ];

  const escapeAttr = (s: string) =>
    s.replace(/&/g, "&amp;").replace(/"/g, "&quot;").replace(/</g, "&lt;").replace(/>/g, "&gt;");

  const stepsHtml = meta.steps
    .map(
      (s, i) =>
        `<li><span class="step-num">0${i + 1}</span><span>${s}</span></li>`
    )
    .join("");

  const startersHtml = starters
    .map(
      (st) => `
      <div class="prompt-card">
        <div class="prompt-head">
          <span class="prompt-label">${st.label}</span>
          <button class="copy-sm" type="button" data-copy="${escapeAttr(st.prompt)}">Copy prompt</button>
        </div>
        <p class="prompt-text">${st.prompt}</p>
      </div>`
    )
    .join("");

  const cliHtml = meta.showCli
    ? `<div class="url-block">
        <span class="url-label">Gemini CLI one-line install</span>
        <div class="url-row">
          <code class="url-code">${cliCmd}</code>
          <button class="btn-secondary" type="button" data-copy="${escapeAttr(cliCmd)}">Copy CLI</button>
        </div>
      </div>`
    : "";

  const secondaryBtnHtml = meta.secondaryCta
    ? `<a class="btn-accent" href="${meta.secondaryCta.href}" target="_blank" rel="noopener noreferrer">${meta.secondaryCta.label}</a>`
    : "";

  const html = `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>${meta.title} (${meta.kind}) | AI Widget Maker</title>
<meta name="description" content="${escapeAttr(meta.description)}">
<meta property="og:title" content="${escapeAttr(meta.title)} | AI Widget Maker">
<meta property="og:description" content="${escapeAttr(meta.description)}">
<meta property="og:type" content="website">
<meta property="og:url" content="https://aiwidgetmaker.app/${target}">
<meta name="twitter:card" content="summary_large_image">
<style>
  :root{
    --bg:#f8fafc;--card:#ffffff;--surface:#f1f5f9;--fg:#0f172a;--muted:#475569;
    --border:rgba(15,23,42,.10);--cobalt:#1d4ed8;--cobalt-h:#1e40af;--lime:#d9f99d;--lime-ink:#1a2e05;
    --code-bg:#0f172a;--code-fg:#e2e8f0;--accent-fg:#1d4ed8;
  }
  @media (prefers-color-scheme:dark){
    :root{
      --bg:#090d16;--card:#111827;--surface:#1e293b;--fg:#f8fafc;--muted:#94a3b8;
      --border:rgba(255,255,255,.10);--cobalt:#2563eb;--cobalt-h:#1d4ed8;--lime:#d9f99d;--lime-ink:#1a2e05;
      --code-bg:#020617;--code-fg:#93c5fd;--accent-fg:#93c5fd;
    }
  }
  *{box-sizing:border-box}
  body{
    margin:0;font-family:-apple-system,BlinkMacSystemFont,"SF Pro Display","Segoe UI",Roboto,sans-serif;
    background:var(--bg);color:var(--fg);line-height:1.55;-webkit-font-smoothing:antialiased;
    padding:24px 16px 64px;
  }
  .wrap{max-width:720px;margin:0 auto}
  .crumb{display:inline-flex;align-items:center;gap:6px;font-size:12px;font-weight:700;letter-spacing:.08em;text-transform:uppercase;color:var(--muted);text-decoration:none;margin-bottom:20px}
  .crumb:hover{color:var(--accent-fg)}
  .hero{background:var(--card);border:1px solid var(--border);border-radius:28px;padding:30px;box-shadow:0 10px 30px rgba(15,23,42,.06)}
  .badge{display:inline-flex;align-items:center;padding:5px 11px;border-radius:999px;font-family:ui-monospace,Menlo,monospace;font-size:11px;font-weight:800;letter-spacing:.12em}
  .badge-blue{background:#dbeafe;color:#1e40af}
  .badge-lime{background:var(--lime);color:var(--lime-ink)}
  .badge-dark{background:#0f172a;color:#f8fafc}
  @media (prefers-color-scheme:dark){
    .badge-blue{background:rgba(37,99,235,.22);color:#93c5fd}
    .badge-dark{background:rgba(255,255,255,.12);color:#f8fafc}
  }
  h1{margin:14px 0 10px;font-size:clamp(26px,5vw,36px);font-weight:900;letter-spacing:-.025em;line-height:1.12}
  .intro{margin:0 0 22px;color:var(--muted);font-size:15px}
  .url-block{background:var(--surface);border:1px solid var(--border);border-radius:18px;padding:14px;margin-bottom:14px}
  .url-label{display:block;font-family:ui-monospace,Menlo,monospace;font-size:11px;font-weight:700;letter-spacing:.08em;text-transform:uppercase;color:var(--muted);margin-bottom:8px}
  .url-row{display:flex;gap:10px;align-items:center;flex-wrap:wrap}
  .url-code{flex:1;min-width:220px;background:var(--code-bg);color:var(--code-fg);padding:11px 13px;border-radius:12px;font-family:ui-monospace,Menlo,monospace;font-size:13px;word-break:break-all}
  .actions{display:flex;gap:10px;flex-wrap:wrap;margin-top:16px}
  .btn-primary,.btn-accent,.btn-secondary,.btn-ghost{
    display:inline-flex;align-items:center;justify-content:center;gap:6px;min-height:46px;padding:0 20px;
    border-radius:999px;font-size:14px;font-weight:700;text-decoration:none;cursor:pointer;border:0;font-family:inherit;transition:.15s
  }
  .btn-primary{background:var(--cobalt);color:#fff}
  .btn-primary:hover{background:var(--cobalt-h)}
  .btn-accent{background:var(--lime);color:var(--lime-ink)}
  .btn-accent:hover{opacity:.92}
  .btn-secondary{background:var(--card);color:var(--fg);border:1px solid var(--border);min-height:40px;padding:0 14px;font-size:13px}
  .btn-secondary:hover{border-color:var(--cobalt);color:var(--accent-fg)}
  .btn-ghost{background:transparent;color:var(--muted);border:1px solid var(--border)}
  .btn-ghost:hover{color:var(--fg);border-color:var(--muted)}
  .section{margin-top:22px;background:var(--card);border:1px solid var(--border);border-radius:26px;padding:26px}
  h2{margin:0 0 14px;font-size:19px;font-weight:800;letter-spacing:-.015em}
  ol.steps{list-style:none;margin:0;padding:0;display:grid;gap:12px}
  ol.steps li{display:flex;gap:12px;align-items:flex-start;font-size:14.5px;color:var(--fg)}
  ol.steps code{background:var(--surface);padding:2px 6px;border-radius:6px;font-family:ui-monospace,Menlo,monospace;font-size:12.5px}
  .step-num{font-family:ui-monospace,Menlo,monospace;font-size:12px;font-weight:800;color:var(--accent-fg);background:var(--surface);padding:4px 8px;border-radius:999px;flex:0 0 auto;margin-top:1px}
  .prompts{display:grid;gap:12px}
  .prompt-card{background:var(--surface);border:1px solid var(--border);border-radius:16px;padding:14px}
  .prompt-head{display:flex;align-items:center;justify-content:space-between;gap:10px;margin-bottom:6px}
  .prompt-label{font-size:13px;font-weight:800}
  .copy-sm{border:1px solid var(--border);background:var(--card);color:var(--fg);font-size:12px;font-weight:700;padding:5px 11px;border-radius:999px;cursor:pointer;font-family:inherit}
  .copy-sm:hover{border-color:var(--cobalt);color:var(--accent-fg)}
  .prompt-text{margin:0;font-size:13.5px;color:var(--muted)}
  .trust{margin-top:22px;background:var(--surface);border:1px solid var(--border);border-radius:22px;padding:20px 24px;font-size:13.5px;color:var(--muted)}
  .trust strong{color:var(--fg)}
  .links{display:flex;flex-wrap:wrap;gap:14px;margin-top:12px}
  .links a{color:var(--accent-fg);font-weight:700;font-size:13px;text-decoration:none}
  .links a:hover{text-decoration:underline}
  .meta-note{margin-top:14px;font-size:12.5px;color:var(--muted)}
</style>
</head>
<body>
<main class="wrap">
  <a class="crumb" href="https://aiwidgetmaker.app/plugins/">← All Plugins &amp; Connectors</a>

  <section class="hero">
    <span class="badge ${meta.badgeClass}">${meta.badge}</span>
    <h1>${meta.title}</h1>
    <p class="intro">${meta.intro}</p>

    <div class="url-block">
      <span class="url-label">Remote MCP URL · Authentication: None</span>
      <div class="url-row">
        <code class="url-code">${mcpUrl}</code>
        <button class="btn-primary" type="button" data-copy="${mcpUrl}">Copy MCP Link</button>
      </div>
    </div>

    ${cliHtml}

    <div class="actions">
      ${secondaryBtnHtml}
      <a class="btn-ghost" href="${APP_STORE_URL}" target="_blank" rel="noopener noreferrer">Download AI Widget Maker on iOS</a>
    </div>
    <p class="meta-note">Works in any language · Name: <strong>AI Widget Maker</strong> · Auth: <strong>None</strong> · No API keys required</p>
  </section>

  <section class="section">
    <h2>Step-by-step setup (${meta.name})</h2>
    <ol class="steps">${stepsHtml}</ol>
  </section>

  <section class="section">
    <h2>Starter prompts to try first</h2>
    <div class="prompts">${startersHtml}</div>
  </section>

  <aside class="trust">
    <strong>Private, native &amp; zero subscriptions.</strong> Temporary share links expire automatically after 24 hours. Once imported into AI Widget Maker, your widget runs natively on iPhone &amp; iPad using SwiftUI and WidgetKit — zero WebViews, zero downloaded code, and zero ongoing token usage.
    <div class="links">
      <a href="https://aiwidgetmaker.app/guides/build-iphone-widgets-with-chatgpt/">ChatGPT setup guide →</a>
      <a href="https://aiwidgetmaker.app/guides/best-claude-ios-widgets/">12 Best Claude iOS widgets →</a>
      <a href="https://aiwidgetmaker.app/gallery/">Browse 142 templates →</a>
      <a href="https://aiwidgetmaker.app/privacy/">Privacy policy →</a>
    </div>
  </aside>
</main>
<script>
  document.querySelectorAll("[data-copy]").forEach(function (btn) {
    btn.addEventListener("click", async function () {
      const value = btn.getAttribute("data-copy") || "";
      const orig = btn.textContent;
      try { await navigator.clipboard.writeText(value); btn.textContent = "Copied!"; }
      catch (e) { window.prompt("Copy this:", value); }
      setTimeout(function () { btn.textContent = orig; }, 1800);
    });
  });
</script>
</body>
</html>`;

  return new Response(html, {
    status: 200,
    headers: { "content-type": "text/html; charset=utf-8", "cache-control": "public, max-age=300" },
  });
}
