import { createWidgetInstance, REF_SIZES } from "./widget-engine.js";

(function () {
  var THEMES = __AWM_THEMES__;
  var STANDALONE = !!window.__AWM_STANDALONE;
  var mountEl = document.getElementById("widgetMount");
  var instance = null;
  var currentPayload = null;
  var currentFamily = "medium";

  function notifyHeight() {
    if (STANDALONE) return;
    try {
      var sh = document.querySelector(".shell");
      var h = Math.max(240, sh ? sh.offsetHeight + 16 : document.body.scrollHeight);
      window.parent.postMessage({ jsonrpc: "2.0", method: "ui/notifications/size-changed", params: { height: h } }, "*");
    } catch (e) {}
  }

  function updateChrome(info) {
    var fam = (info && info.family) || currentFamily;
    var ref = (info && info.ref) || REF_SIZES[fam] || REF_SIZES.medium;
    var famBadge = document.getElementById("famLabel");
    if (famBadge) famBadge.textContent = ((info && info.themeLabel) || "Preview") + " · " + ref.label;
    var titleEl = document.getElementById("widgetTitle");
    if (titleEl && currentPayload) {
      titleEl.textContent = currentPayload.title || (currentPayload.spec && currentPayload.spec.title) || "Custom Widget";
    }
    notifyHeight();
  }

  function resolveRenderPayload(p) {
    if (!p || !p.spec) return null;
    if (p.previewV2 && p.previewV2.spec && p.previewV2.spec.format === 2) {
      return Object.assign({}, p, {
        spec: p.previewV2.spec,
        state: p.previewV2.state
      });
    }
    if (p.spec.format === 2) {
      return Object.assign({}, p, {
        state: p.state || p.initialSnapshot
      });
    }
    return null;
  }

  function setPayload(p) {
    var renderPayload = resolveRenderPayload(p);
    if (!renderPayload || !mountEl) return;
    currentPayload = renderPayload;
    var spec = renderPayload.spec;
    currentFamily = (spec.family === "small" || spec.family === "large")
      ? spec.family
      : ((spec.preferredFamily === "small" || spec.preferredFamily === "large") ? spec.preferredFamily : "medium");
    document.getElementById("loading").style.display = "none";
    document.getElementById("previewRoot").style.display = "block";

    var openBtn = document.getElementById("openBtn");
    var copyBtn = document.getElementById("copyBtn");
    var targetUrl = STANDALONE
      ? (p.deep_link || ("aiwidgetmaker://import?id=" + encodeURIComponent(p.id || "")))
      : (p.import_url || "");
    if (openBtn && targetUrl) {
      openBtn.setAttribute("href", targetUrl);
      openBtn.onclick = function (ev) {
        if (!STANDALONE) {
          if (window.openai && typeof window.openai.openExternal === "function") {
            ev.preventDefault();
            window.openai.openExternal({ href: targetUrl });
            return;
          }
          try {
            window.parent.postMessage({ jsonrpc: "2.0", id: 99, method: "ui/open-link", params: { url: targetUrl } }, "*");
          } catch (e) {}
        }
      };
    }
    if (copyBtn && p.import_url) {
      copyBtn.onclick = async function () {
        try { await navigator.clipboard.writeText(p.import_url); copyBtn.textContent = "Copied!"; }
        catch (e) { window.prompt("Copy widget link:", p.import_url); }
        setTimeout(function () { copyBtn.textContent = "Copy Link"; }, 1800);
      };
    }

    if (instance) instance.destroy();
    instance = createWidgetInstance({
      mount: mountEl,
      themes: THEMES,
      payload: renderPayload,
      family: currentFamily,
      maxHeight: STANDALONE ? 420 : 320,
      maxSmallScale: 1.15,
      onRender: updateChrome
    });

    var sizes = document.querySelectorAll(".sz-btn");
    sizes.forEach(function (b) {
      b.classList.toggle("active", b.getAttribute("data-fam") === currentFamily);
      b.onclick = function () {
        currentFamily = b.getAttribute("data-fam");
        sizes.forEach(function (x) { x.classList.toggle("active", x === b); });
        if (instance) instance.setFamily(currentFamily);
      };
    });

    // Show simulated date picker when widget uses date state, daysUntil, or calendar nodes
    var dateBar = document.getElementById("dateSimBar");
    var dateInput = document.getElementById("dateSimInput");
    var dateReset = document.getElementById("dateSimReset");
    if (dateBar && dateInput && dateReset) {
      var specStr = "";
      try { specStr = JSON.stringify(spec); } catch (e) {}
      var usesDate = (Array.isArray(spec.state) && spec.state.some(function (d) { return d && d.type === "date"; }))
        || specStr.indexOf('"daysUntil"') !== -1
        || specStr.indexOf('"relativeDate"') !== -1
        || specStr.indexOf('"weekStrip"') !== -1
        || specStr.indexOf('"miniCalendar"') !== -1;
      dateBar.classList.toggle("visible", usesDate);
      var todayStr = (function () {
        var now = new Date();
        var mm = String(now.getMonth() + 1).padStart(2, "0");
        var dd = String(now.getDate()).padStart(2, "0");
        return now.getFullYear() + "-" + mm + "-" + dd;
      })();
      dateInput.value = todayStr;
      dateInput.onchange = function () {
        if (!instance) return;
        var val = dateInput.value;
        if (!val) { instance.setNow(null); return; }
        var parts = val.split("-").map(Number);
        if (parts.length === 3) instance.setNow(new Date(parts[0], parts[1] - 1, parts[2], 12, 0, 0));
      };
      dateReset.onclick = function () {
        dateInput.value = todayStr;
        if (instance) instance.setNow(null);
      };
    }
  }

  function extractFromResult(res) {
    if (!res) return null;
    if (res.structuredContent && res.structuredContent.spec) return res.structuredContent;
    if (res.spec) return res;
    if (Array.isArray(res.content) && res.content[0] && res.content[0].text) {
      try { var j = JSON.parse(res.content[0].text); if (j && j.spec) return j; } catch (e) {}
    }
    return null;
  }

  function postParent(msg) {
    if (STANDALONE || !window.parent || window.parent === window) return;
    try { window.parent.postMessage(msg, "*"); } catch (e) {}
  }

  // Channel 1: Embedded data (/open/:id standalone card)
  var initEl = document.getElementById("initial-data");
  if (initEl && initEl.textContent) {
    try { setPayload(JSON.parse(initEl.textContent)); } catch (e) {}
  }

  // Channel 2: OpenAI Apps SDK (window.openai)
  if (window.openai && window.openai.toolOutput) {
    var oai = extractFromResult(window.openai.toolOutput);
    if (oai) setPayload(oai);
  }
  window.addEventListener("openai:set_globals", function (ev) {
    var g = ev && ev.detail && ev.detail.globals;
    if (g && g.toolOutput) {
      var o = extractFromResult(g.toolOutput);
      if (o) setPayload(o);
    }
  });

  // Channel 3: MCP Apps JSON-RPC postMessage bridge
  var initializedSent = false;
  window.addEventListener("message", function (ev) {
    var d = ev && ev.data;
    if (!d || typeof d !== "object") return;
    if (d.id === 1 && (d.result !== undefined || d.error !== undefined) && !initializedSent) {
      initializedSent = true;
      postParent({ jsonrpc: "2.0", method: "ui/notifications/initialized", params: {} });
      notifyHeight();
      return;
    }
    if (d.method === "ping" && d.id !== undefined) {
      postParent({ jsonrpc: "2.0", id: d.id, result: {} });
      return;
    }
    if (d.method === "ui/resource-teardown" && d.id !== undefined) {
      postParent({ jsonrpc: "2.0", id: d.id, result: {} });
      return;
    }
    if (d.method === "ui/notifications/tool-result" || d.method === "ui/notifications/tool-input") {
      var p = extractFromResult(d.params);
      if (p) setPayload(p);
    } else if (d.result && d.result.structuredContent) {
      var rp = extractFromResult(d.result);
      if (rp) setPayload(rp);
    }
  });

  if (!STANDALONE && window.parent && window.parent !== window) {
    postParent({
      jsonrpc: "2.0", id: 1, method: "ui/initialize",
      params: {
        appInfo: { name: "ai-widget-maker-preview", version: "1.2.0" },
        appCapabilities: {},
        protocolVersion: "2026-01-26"
      }
    });
  }
})();
