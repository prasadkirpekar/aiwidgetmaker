// AUTO-GENERATED from BackendProxy/preview-src/widget-engine.js — do not edit directly.
// Shared multi-instance declarative WidgetSpec renderer.
// Single source of truth used by BOTH the Cloudflare Worker MCP preview
// (BackendProxy/preview-src/renderer.js) and the Next.js website gallery
// (website/src/lib/widgetEngine.js via sync-templates.ts).

export const REF_SIZES = {
  small:  { w: 158, h: 158, label: "Small · 158×158" },
  medium: { w: 338, h: 158, label: "Medium · 338×158" },
  large:  { w: 338, h: 345, label: "Large · 338×345" }
};

export const COLORS = {
  ink: "var(--awm-fg)", muted: "var(--awm-muted)", accent: "var(--awm-accent)",
  blue: "#60a5fa", indigo: "#818cf8", purple: "#c084fc", pink: "#f472b6",
  coral: "#fb7185", red: "#f87171", orange: "#fb923c", amber: "#fbbf24",
  yellow: "#fde047", lime: "#a3e635", green: "#4ade80", mint: "#6ee7b7",
  teal: "#5eead4", cyan: "#67e8f9"
};

export const LIGHT_SAFE_COLORS = {
  blue: "#1d4ed8", indigo: "#4338ca", purple: "#7e22ce", pink: "#be185d",
  coral: "#be123c", red: "#b91c1c", orange: "#c2410c", amber: "#b45309",
  yellow: "#a16207", lime: "#3f6212", green: "#15803d", mint: "#047857",
  teal: "#0f766e", cyan: "#0e7490"
};

export const FONTS = {
  system: '-apple-system,BlinkMacSystemFont,"SF Pro Display","Segoe UI",Roboto,sans-serif',
  rounded: 'ui-rounded,"SF Pro Rounded",-apple-system,BlinkMacSystemFont,sans-serif',
  serif: 'ui-serif,"New York",Georgia,serif',
  monospaced: 'ui-monospace,"SF Mono",Menlo,monospace',
  avenirNext: '"Avenir Next",-apple-system,sans-serif',
  futura: 'Futura,-apple-system,sans-serif',
  georgia: 'Georgia,serif',
  helveticaNeue: '"Helvetica Neue",Arial,sans-serif',
  americanTypewriter: '"American Typewriter",monospace',
  menlo: 'Menlo,ui-monospace,monospace',
  copperplate: 'Copperplate,serif',
  optima: 'Optima,sans-serif'
};

export const SYMS = {
  "airplane": "✈", "airplane.departure": "🛫", "ant.fill": "🐜",
  "alarm.fill": "⏰", "arrow.clockwise": "↻", "arrow.down.right": "↘",
  "arrow.down.right.circle.fill": "↘", "arrow.up.right": "↗",
  "bag.fill": "🛍", "banknote.fill": "💵", "bed.double.fill": "🛏",
  "bell.fill": "🔔", "birthday.cake.fill": "🎂", "bolt.fill": "⚡",
  "bolt.heart.fill": "💗", "book.closed.fill": "📕", "book.fill": "📖",
  "books.vertical.fill": "📚", "brain.head.profile": "🧠", "briefcase.fill": "💼",
  "calendar": "📅", "calendar.badge.clock": "📅", "camera.fill": "📷",
  "car.fill": "🚗", "carrot.fill": "🥕", "cart.fill": "🛒",
  "chart.bar.fill": "📊", "chart.bar.xaxis": "📊", "chart.line.uptrend.xyaxis": "📈",
  "chart.pie.fill": "◔", "chart.xyaxis.line": "📈", "checklist": "☑",
  "checkmark": "✓", "checkmark.circle.fill": "✓", "checkmark.seal.fill": "✦",
  "chevron.left.forwardslash.chevron.right": "⟨/⟩", "circle": "○",
  "circle.grid.2x2.fill": "⊞", "clock": "🕐", "clock.arrow.circlepath": "↺",
  "clock.fill": "🕐", "cloud.fill": "☁", "cloud.sun.fill": "⛅",
  "cup.and.saucer.fill": "☕", "doc.plaintext.fill": "📄", "doc.richtext.fill": "📄",
  "doc.text.fill": "📄", "dollarsign.circle.fill": "$", "drop": "💧",
  "drop.fill": "💧", "dumbbell.fill": "🏋", "envelope.fill": "✉",
  "face.smiling.fill": "☺", "figure.and.child.holdinghands": "👨‍👧",
  "figure.cooldown": "🧘", "figure.pickleball": "🏓", "figure.run": "🏃",
  "figure.strengthtraining.traditional": "💪", "figure.walk": "🚶",
  "film.fill": "🎬", "flag.fill": "⚑", "flame": "🔥", "flame.fill": "🔥",
  "fork.knife": "🍴", "gamecontroller.fill": "🎮", "gift.fill": "🎁",
  "giftcard.fill": "🎟", "globe": "🌐", "globe.americas.fill": "🌎",
  "graduationcap.fill": "🎓", "hand.raised.fill": "✋", "heart.fill": "♥",
  "house.fill": "🏠", "iphone.slash": "📵", "leaf.fill": "🌿",
  "link": "🔗", "list.bullet.rectangle.fill": "☰", "location.fill": "📍",
  "mappin.and.ellipse": "📍", "mic.fill": "🎙", "minus": "−",
  "moon.fill": "🌙", "moon.stars.fill": "🌙", "music.note": "♪",
  "note.text": "📝", "opticaldisc.fill": "💿", "paperplane.fill": "➤",
  "party.popper.fill": "🎉", "pawprint.fill": "🐾", "pencil.and.outline": "✎",
  "person.2.fill": "👥", "person.wave.2.fill": "👋", "phone.fill": "☎",
  "photo": "🖼", "pills.fill": "💊", "plus": "＋", "qrcode": "▦",
  "questionmark.circle.fill": "?", "quote.bubble.fill": "“",
  "rectangle.stack.fill": "▤", "safari.fill": "🧭", "scissors": "✂",
  "shield.fill": "🛡", "shield.lefthalf.filled": "🛡", "snowflake": "❄",
  "sparkles": "✦", "speedometer": "◴", "sportscourt.fill": "🏟",
  "square.fill": "■", "square.grid.3x3.fill": "▦", "square.grid.4x3.fill": "▦",
  "square.stack.3d.up.fill": "◫", "star.fill": "★", "suitcase.fill": "🧳",
  "sun.max.fill": "☀", "sunrise.fill": "🌅", "takeoutbag.and.cup.and.straw.fill": "🥤",
  "target": "◎", "terminal.fill": ">_", "text.book.closed.fill": "📘",
  "timer": "⏱", "tram.fill": "🚊", "tray.full.fill": "📥",
  "trophy.fill": "🏆", "video.fill": "📹", "water.waves": "〰",
  "wifi": "◔", "wind": "〰"
};

function parseHex(h) {
  if (!h || typeof h !== "string") return null;
  const clean = h.replace(/^#/, "").trim();
  if (!/^[0-9a-fA-F]{6}$/.test(clean)) return null;
  return {
    hex: "#" + clean.toLowerCase(),
    r: parseInt(clean.slice(0, 2), 16),
    g: parseInt(clean.slice(2, 4), 16),
    b: parseInt(clean.slice(4, 6), 16)
  };
}

function relLuminance(rgb) {
  const ch = [rgb.r, rgb.g, rgb.b].map((v) => {
    const s = v / 255;
    return s <= 0.03928 ? s / 12.92 : Math.pow((s + 0.055) / 1.055, 2.4);
  });
  return 0.2126 * ch[0] + 0.7152 * ch[1] + 0.0722 * ch[2];
}

function clr(c, fb, isLightBg) {
  if (!c) return fb || "var(--awm-fg)";
  if (isLightBg && LIGHT_SAFE_COLORS[c]) return LIGHT_SAFE_COLORS[c];
  if (COLORS[c]) return COLORS[c];
  return fb || "var(--awm-fg)";
}

function el(tag, cls, text) {
  const n = document.createElement(tag);
  if (cls) n.className = cls;
  if (text !== undefined && text !== null) n.textContent = String(text);
  return n;
}

function svgEl(tag, attrs) {
  const n = document.createElementNS("http://www.w3.org/2000/svg", tag);
  if (attrs) {
    for (const k in attrs) n.setAttribute(k, String(attrs[k]));
  }
  return n;
}

export function cloneSnap(s) {
  s = s || {};
  return {
    strings: Object.assign({}, s.strings || {}),
    numbers: Object.assign({}, s.numbers || {}),
    stringArrays: Object.assign({}, s.stringArrays || {}),
    numberArrays: Object.assign({}, s.numberArrays || {}),
    timestamps: Object.assign({}, s.timestamps || {}),
    checklists: JSON.parse(JSON.stringify(s.checklists || {}))
  };
}

function fmtNum(v) {
  const n = Number(v);
  if (!isFinite(n)) return String(v);
  if (Math.abs(n) >= 1000 && Number.isInteger(n)) return n.toLocaleString("en-US");
  return Number.isInteger(n) ? String(n) : String(Math.round(n * 100) / 100);
}

function symGlyph(name) {
  if (!name) return "✦";
  if (SYMS[name]) return SYMS[name];
  const parts = String(name).split(".");
  if (SYMS[parts[0]]) return SYMS[parts[0]];
  return "✦";
}

function formatCountdownFallback(ts, fallback) {
  if (fallback && typeof fallback === "string" && fallback.indexOf("T") === -1) return fallback;
  if (!ts) return fallback || "Soon";
  const d = Date.parse(ts);
  if (!isFinite(d)) return fallback || String(ts);
  const diff = d - Date.now();
  const absDays = Math.round(Math.abs(diff) / 86400000);
  if (absDays >= 1) return diff >= 0 ? `${absDays}d left` : `${absDays}d ago`;
  const absHrs = Math.max(1, Math.round(Math.abs(diff) / 3600000));
  return diff >= 0 ? `${absHrs}h left` : `${absHrs}h ago`;
}

function enrichDerivedLabels(snap) {
  if (!snap) return snap;
  snap.strings = snap.strings || {};
  snap.numbers = snap.numbers || {};
  snap.checklists = snap.checklists || {};
  if (snap.numbers.cups !== undefined && snap.numbers.goal !== undefined) {
    const cups = Number(snap.numbers.cups) || 0;
    const goal = Number(snap.numbers.goal) || 0;
    const rem = Math.max(0, goal - cups);
    snap.strings.goalSubtitle = cups >= goal ? "Daily goal reached!" : `${fmtNum(rem)} cup${rem === 1 ? "" : "s"} to goal`;
  }
  if (snap.numbers.wins !== undefined && snap.numbers.losses !== undefined) {
    const wins = Number(snap.numbers.wins) || 0;
    const losses = Number(snap.numbers.losses) || 0;
    const total = wins + losses;
    const pct = total > 0 ? Math.round((wins / total) * 100) : 0;
    snap.strings.winPctLabel = `Pickleball · ${pct}% won`;
  }
  const checklistKeys = Object.keys(snap.checklists);
  const activeKey = snap.checklists.tasks ? "tasks" : checklistKeys[0];
  const items = activeKey ? snap.checklists[activeKey] : null;
  if (Array.isArray(items) && items.length > 0) {
    const completed = items.filter((it) => !!it.done).length;
    const left = items.length - completed;
    snap.numbers.completedCount = completed;
    snap.numbers.totalCount = items.length;
    snap.numbers.tasksRemaining = left;
    snap.strings.tasksRemainingLabel = `${left} task${left === 1 ? "" : "s"} left`;
  }
  return snap;
}

function interpolateText(str, snap) {
  if (str === undefined || str === null) return "";
  const s = String(str);
  if (!s.includes("{") || !snap) return s;
  return s.replace(/\{([a-zA-Z0-9_.-]+)\}/g, (match, key) => {
    if (snap.strings && snap.strings[key] !== undefined) return String(snap.strings[key]);
    if (snap.numbers && snap.numbers[key] !== undefined) return fmtNum(snap.numbers[key]);
    return match;
  });
}

export function resolveComputed(computed, base) {
  const out = cloneSnap(base || {});
  enrichDerivedLabels(out);
  if (!computed || typeof computed !== "object") return out;
  const cache = {};
  const visiting = {};

  function asNum(v) {
    if (typeof v === "number" && isFinite(v)) return v;
    if (typeof v === "boolean") return v ? 1 : 0;
    if (typeof v === "string") {
      const n = Number(v.trim());
      return isFinite(n) ? n : null;
    }
    return null;
  }
  function asBool(v) {
    if (typeof v === "boolean") return v;
    if (typeof v === "number") return isFinite(v) && v !== 0;
    if (typeof v === "string") return v.length > 0 && v.toLowerCase() !== "false" && v !== "0";
    return false;
  }
  function asStr(v) {
    if (v === null || v === undefined) return "";
    if (typeof v === "number") {
      return isFinite(v) ? (Math.abs(v) < 1e9 && Number.isInteger(v) ? String(v) : v.toFixed(1)) : "0";
    }
    return String(v);
  }
  function evalKey(k) {
    if (Object.prototype.hasOwnProperty.call(cache, k)) return cache[k];
    if (computed[k] && !visiting[k]) {
      visiting[k] = true;
      const res = evalExpr(computed[k]);
      delete visiting[k];
      cache[k] = res;
      return res;
    }
    if (out.numbers && out.numbers[k] !== undefined) return out.numbers[k];
    if (out.strings && out.strings[k] !== undefined) return out.strings[k];
    return null;
  }
  function evalVal(v) {
    if (v === null || v === undefined || typeof v === "number" || typeof v === "string" || typeof v === "boolean") return v;
    if (typeof v === "object") {
      if (typeof v.$bind === "string") return evalKey(v.$bind);
      if (v.$expr) return evalExpr(v.$expr);
    }
    return null;
  }
  function evalExpr(ex) {
    if (!ex || typeof ex !== "object") return null;
    const args = Array.isArray(ex.args) ? ex.args : [];
    const op = ex.op;
    if (op === "add") {
      let s = 0;
      args.forEach((a) => { const n = asNum(evalVal(a)); if (n !== null) s += n; });
      return isFinite(s) ? s : 0;
    }
    if (op === "sub") {
      let f = args.length ? asNum(evalVal(args[0])) : null;
      if (f === null) return 0;
      for (let i = 1; i < args.length; i++) { const d = asNum(evalVal(args[i])); if (d !== null) f -= d; }
      return isFinite(f) ? f : 0;
    }
    if (op === "mul") {
      if (!args.length) return 0;
      let p = 1;
      for (let j = 0; j < args.length; j++) { const m = asNum(evalVal(args[j])); if (m === null) return 0; p *= m; }
      return isFinite(p) ? p : 0;
    }
    if (op === "div") {
      const num = args.length >= 2 ? asNum(evalVal(args[0])) : null;
      const den = args.length >= 2 ? asNum(evalVal(args[1])) : null;
      if (num === null || den === null || den === 0) return 0;
      const q = num / den;
      return isFinite(q) ? q : 0;
    }
    if (op === "min" || op === "max") {
      const ns = [];
      args.forEach((a) => { const n = asNum(evalVal(a)); if (n !== null) ns.push(n); });
      if (!ns.length) return 0;
      return op === "min" ? Math.min.apply(null, ns) : Math.max.apply(null, ns);
    }
    if (op === "round") {
      const r = args.length ? asNum(evalVal(args[0])) : null;
      if (r === null) return 0;
      const dec = Math.max(0, Math.min(4, Math.floor((args.length > 1 ? asNum(evalVal(args[1])) : 0) || 0)));
      const fac = Math.pow(10, dec);
      return Math.round(r * fac) / fac;
    }
    if (op === "coalesce") {
      for (let c = 0; c < args.length; c++) {
        const cv = evalVal(args[c]);
        if (cv !== null && cv !== undefined && cv !== "") return cv;
      }
      return null;
    }
    if (op === "concat") return args.map((a) => asStr(evalVal(a))).join("").slice(0, 120);
    if (op === "if") {
      if (args.length < 2) return null;
      return asBool(evalVal(args[0])) ? evalVal(args[1]) : (args.length >= 3 ? evalVal(args[2]) : null);
    }
    if (op === "length" && args[0] && typeof args[0].$bind === "string") {
      const lk = args[0].$bind;
      if (Array.isArray(out.checklists[lk])) return out.checklists[lk].length;
      if (Array.isArray(out.stringArrays[lk])) return out.stringArrays[lk].length;
      if (Array.isArray(out.numberArrays[lk])) return out.numberArrays[lk].length;
      if (typeof out.strings[lk] === "string") return out.strings[lk].length;
      return 0;
    }
    if (op === "countWhere" && args[0] && typeof args[0].$bind === "string") {
      const ck = args[0].$bind;
      const list = out.checklists[ck];
      if (!Array.isArray(list)) return 0;
      const want = args.length > 1 ? asBool(evalVal(args[1])) : true;
      return list.filter((item) => !!item.done === want).length;
    }
    return null;
  }

  Object.keys(computed).sort().forEach((k) => {
    const v = evalKey(k);
    if (typeof v === "number" && isFinite(v)) out.numbers[k] = v;
    else if (typeof v === "string") out.strings[k] = v;
    else if (typeof v === "boolean") out.strings[k] = v ? "true" : "false";
  });
  return enrichDerivedLabels(out);
}

function buildQrSvg(size) {
  const s = size || 56;
  const cells = 9;
  const step = s / cells;
  const sv = svgEl("svg", { width: s, height: s, viewBox: `0 0 ${s} ${s}` });
  const pattern = [
    "111010111",
    "101000101",
    "111010111",
    "000101000",
    "101110110",
    "000101001",
    "111011010",
    "101000101",
    "111010111"
  ];
  for (let r = 0; r < cells; r++) {
    for (let c = 0; c < cells; c++) {
      if (pattern[r][c] === "1") {
        sv.appendChild(svgEl("rect", {
          x: (c * step + 0.5).toFixed(1),
          y: (r * step + 0.5).toFixed(1),
          width: (step - 1).toFixed(1),
          height: (step - 1).toFixed(1),
          rx: 1.1,
          fill: "#111827"
        }));
      }
    }
  }
  return sv;
}

function buildMapBox(label, height) {
  const box = el("div", "wn-map");
  box.style.height = Math.min(140, Math.max(58, Number(height || 80))) + "px";
  const sv = svgEl("svg", { viewBox: "0 0 240 100", preserveAspectRatio: "xMidYMid slice" });
  sv.appendChild(svgEl("rect", { x: 0, y: 0, width: 240, height: 100, fill: "rgba(148,163,184,0.18)" }));
  sv.appendChild(svgEl("path", { d: "M0,25 L240,68 M0,72 L240,22 M70,0 L110,100 M165,0 L145,100", stroke: "rgba(255,255,255,0.42)", "stroke-width": 4, fill: "none" }));
  sv.appendChild(svgEl("path", { d: "M25,0 L48,100 M0,50 L240,46", stroke: "rgba(255,255,255,0.22)", "stroke-width": 2, fill: "none" }));
  sv.appendChild(svgEl("circle", { cx: 120, cy: 48, r: 10, fill: "var(--awm-accent)", opacity: "0.26" }));
  sv.appendChild(svgEl("circle", { cx: 120, cy: 48, r: 4.5, fill: "var(--awm-accent)", stroke: "#fff", "stroke-width": 2 }));
  box.appendChild(sv);
  if (label) box.appendChild(el("span", "wn-map-lbl", label));
  return box;
}

function applyCardTheme(card, spec, themeMap, surfaceOverride) {
  const fallbackTheme = themeMap.cobalt || Object.values(themeMap)[0];
  const th = themeMap[spec.surfaceTheme] || fallbackTheme;
  const endTh = spec.backgroundGradientTo ? (themeMap[spec.backgroundGradientTo] || null) : null;

  const customBg = parseHex(spec.customBgHex);
  const customEnd = parseHex(spec.customBgEndHex);
  const customInk = parseHex(spec.customInkHex);

  const bgStart = customBg ? customBg.hex : th.bg;
  const bgEnd = customEnd ? customEnd.hex : (endTh ? endTh.bg : (customBg ? customBg.hex : (th.end || th.bg)));
  const bgRgb = customBg || parseHex(th.bg);
  const isLightBg = bgRgb ? relLuminance(bgRgb) > 0.45 : !!th.isLight;

  const dir = spec.gradientDirection === "vertical"
    ? "180deg"
    : (spec.gradientDirection === "horizontal" ? "90deg" : "135deg");

  let fg = th.fg;
  let muted = th.muted;
  let surface = th.surface;
  let border = th.border;
  if (customBg) {
    if (isLightBg) {
      fg = customInk ? customInk.hex : "#1c1917";
      muted = "rgba(28,25,23,0.62)";
      surface = "rgba(28,25,23,0.07)";
      border = "rgba(28,25,23,0.12)";
    } else {
      fg = customInk ? customInk.hex : "#f8fafc";
      muted = "rgba(248,250,252,0.68)";
      surface = "rgba(255,255,255,0.12)";
      border = "rgba(255,255,255,0.17)";
    }
  }

  let bgCss = `linear-gradient(${dir}, ${bgStart}, ${bgEnd})`;
  if (surfaceOverride === "tinted") {
    bgCss = "rgba(37,99,235,0.14)";
    fg = "#0f172a";
    muted = "rgba(15,23,42,0.65)";
    surface = "rgba(37,99,235,0.10)";
    border = "rgba(37,99,235,0.28)";
  }

  // Optional subtle background texture pattern
  const pat = spec.backgroundPattern;
  const patColor = isLightBg ? "rgba(15,23,42,0.06)" : "rgba(255,255,255,0.07)";
  if (surfaceOverride !== "tinted" && pat && pat !== "none") {
    if (pat === "dots") {
      card.style.backgroundImage = `radial-gradient(${patColor} 1.25px, transparent 1.25px), ${bgCss}`;
      card.style.backgroundSize = "14px 14px, 100% 100%";
    } else if (pat === "grid") {
      card.style.backgroundImage = `linear-gradient(${patColor} 1px, transparent 1px), linear-gradient(90deg, ${patColor} 1px, transparent 1px), ${bgCss}`;
      card.style.backgroundSize = "18px 18px, 18px 18px, 100% 100%";
    } else if (pat === "stripes") {
      card.style.backgroundImage = `repeating-linear-gradient(-45deg, ${patColor} 0 1px, transparent 1px 10px), ${bgCss}`;
      card.style.backgroundSize = "100% 100%, 100% 100%";
    } else {
      card.style.background = bgCss;
    }
  } else {
    card.style.background = bgCss;
  }

  const resolvedAccent = spec.accentColor
    ? clr(spec.accentColor, th.accent, isLightBg)
    : (isLightBg ? "#1d4ed8" : th.accent);

  card.style.setProperty("--awm-fg", fg);
  card.style.setProperty("--awm-muted", muted);
  card.style.setProperty("--awm-accent", resolvedAccent);
  card.style.setProperty("--awm-surface", surface);
  card.style.setProperty("--awm-border", border);
  card.style.fontFamily = FONTS[spec.fontDesign] || FONTS.system;
  card.style.color = fg;
  card.dataset.light = isLightBg ? "1" : "0";

  if (spec.borderStyle === "bold") {
    card.style.boxShadow = `0 12px 28px rgba(0,0,0,0.18), inset 0 0 0 2px ${border}`;
  } else if (spec.borderStyle === "glow") {
    card.style.boxShadow = `0 12px 28px rgba(0,0,0,0.22), inset 0 0 0 1.5px color-mix(in srgb, ${resolvedAccent} 45%, transparent)`;
  } else if (spec.borderStyle === "inset") {
    card.style.boxShadow = `0 10px 24px rgba(0,0,0,0.14), inset 0 0 0 1px ${border}, inset 0 0 0 5px ${surface}`;
  } else if (spec.borderStyle === "thin") {
    card.style.boxShadow = `0 10px 24px rgba(0,0,0,0.15), inset 0 0 0 1px ${border}`;
  } else {
    card.style.boxShadow = `0 12px 28px rgba(0,0,0,0.16), inset 0 0 0 1px ${border}`;
  }

  return { isLightBg, label: th.label || "Custom" };
}

export function createWidgetInstance(options) {
  const {
    mount,
    themes,
    payload: initialPayload,
    family: initialFamily,
    maxHeight,
    maxSmallScale = 1.35,
    onRender
  } = options;

  const state = {
    payload: null,
    rawSnap: null,
    snap: null,
    undo: [],
    family: initialFamily || "medium",
    isLightBg: false
  };

  let sizer = mount.querySelector(".awm-sizer");
  if (!sizer) {
    sizer = el("div", "awm-sizer");
    mount.innerHTML = "";
    mount.appendChild(sizer);
  }

  function c(colorKey, fb) { return clr(colorKey, fb, state.isLightBg); }

  function readText(node) {
    const s = state.snap;
    const raw = node.content !== undefined ? node.content : (node.label !== undefined ? node.label : (node.literal !== undefined ? node.literal : (node.title || "")));
    if (typeof raw === "string" && raw.includes("{")) {
      const resolved = interpolateText(raw, s);
      if (!resolved.includes("{")) return resolved;
    }
    if (node.bindKey && s) {
      if (s.strings && s.strings[node.bindKey] !== undefined) return interpolateText(s.strings[node.bindKey], s);
      if ((!raw || !String(raw).trim()) && s.numbers && s.numbers[node.bindKey] !== undefined) return fmtNum(s.numbers[node.bindKey]);
      if (node.type !== "badge" && s.numbers && s.numbers[node.bindKey] !== undefined) return fmtNum(s.numbers[node.bindKey]);
    }
    return interpolateText(raw, s);
  }
  function readNum(key, fb) {
    const s = state.snap;
    if (key && s && s.numbers && s.numbers[key] !== undefined) {
      const n = Number(s.numbers[key]);
      if (isFinite(n)) return n;
    }
    return fb;
  }
  function readNums(key, fb) {
    const s = state.snap;
    if (key && s && s.numberArrays && Array.isArray(s.numberArrays[key]) && s.numberArrays[key].length) {
      return s.numberArrays[key].map((x) => Number(x) || 0);
    }
    return fb;
  }
  function readStrs(key, fb) {
    const s = state.snap;
    if (key && s && s.stringArrays && Array.isArray(s.stringArrays[key]) && s.stringArrays[key].length) {
      return s.stringArrays[key].map(String);
    }
    return fb;
  }

  function pushUndo() {
    state.undo.push(cloneSnap(state.rawSnap));
    if (state.undo.length > 20) state.undo.shift();
  }

  function applyAction(action) {
    if (!action || !state.rawSnap) return;
    const s = state.rawSnap;
    if (action.type === "undoCounter") {
      if (state.undo.length > 0) {
        state.rawSnap = state.undo.pop();
        render();
      }
      return;
    }
    if (action.type === "incrementCounter" && action.counterKey) {
      pushUndo();
      const step = Number(action.step !== undefined ? action.step : 1);
      let cur = Number(s.numbers[action.counterKey] || 0) + step;
      if (action.minValue !== undefined && action.minValue !== null && cur < Number(action.minValue)) cur = Number(action.minValue);
      if (action.maxValue !== undefined && action.maxValue !== null && cur > Number(action.maxValue)) {
        cur = action.wrapToZero ? Number(action.minValue || 0) : Number(action.maxValue);
      }
      s.numbers[action.counterKey] = Math.round(cur * 100) / 100;
      render();
    } else if (action.type === "toggleChecklistItem" && action.itemsKey && Array.isArray(s.checklists[action.itemsKey])) {
      const idx = action.itemIndex !== undefined ? action.itemIndex : (action.index || 0);
      const item = s.checklists[action.itemsKey][idx];
      if (item) {
        pushUndo();
        item.done = !item.done;
        render();
      }
    } else if (action.type === "toggleFlag" && action.flagKey) {
      pushUndo();
      const curF = s.strings[action.flagKey];
      s.strings[action.flagKey] = (curF === "true" || curF === "on" || curF === "1") ? "false" : "true";
      render();
    } else if ((action.type === "cycleState" || action.type === "setState") && action.stateKey) {
      pushUndo();
      if (action.type === "setState") {
        s.strings[action.stateKey] = String(action.value || "");
      } else if (Array.isArray(action.options) && action.options.length) {
        const si = action.options.indexOf(s.strings[action.stateKey]);
        s.strings[action.stateKey] = action.options[(si + 1) % action.options.length];
      }
      render();
    }
  }

  function evaluateCondition(condition, depth, budget) {
    if (!condition || typeof condition !== "object" || Array.isArray(condition) || depth > 8 || budget.remaining <= 0) return false;
    budget.remaining -= 1;
    const snap = state.snap || {};
    const op = condition.op;
    const key = typeof condition.key === "string" ? condition.key : "";
    if (op === "exists") {
      return ["strings", "numbers", "stringArrays", "numberArrays", "timestamps", "checklists"].some((field) =>
        snap[field] && Object.prototype.hasOwnProperty.call(snap[field], key)
      );
    }
    if (op === "stringEquals") return !!snap.strings && snap.strings[key] === condition.value;
    if (op === "numberAtLeast") return !!snap.numbers && Number.isFinite(Number(snap.numbers[key])) && Number(snap.numbers[key]) >= condition.value;
    if (op === "numberAtMost") return !!snap.numbers && Number.isFinite(Number(snap.numbers[key])) && Number(snap.numbers[key]) <= condition.value;
    if (op === "allOf" || op === "anyOf") {
      if (!Array.isArray(condition.conditions) || condition.conditions.length < 2 || condition.conditions.length > 6) return false;
      const results = condition.conditions.map((child) => evaluateCondition(child, depth + 1, budget));
      return op === "allOf" ? results.every(Boolean) : results.some(Boolean);
    }
    if (op === "not") return !evaluateCondition(condition.condition, depth + 1, budget);
    return false;
  }

  function stopAndApply(ev, action) {
    ev.preventDefault();
    ev.stopPropagation();
    applyAction(action);
  }

  function renderNode(node, depth, components, componentStack) {
    if (!node || typeof node !== "object" || depth > 8) return document.createDocumentFragment();
    const t = node.type;

    if (t === "component") {
      const name = typeof node.name === "string" ? node.name : "";
      const def = components && components[name];
      const stack = componentStack || [];
      if (!def || stack.indexOf(name) !== -1 || stack.length >= 6) return document.createDocumentFragment();
      return renderNode(def, depth + 1, components, stack.concat(name));
    }

    if (t === "when") {
      const budget = { remaining: 32 };
      const branch = evaluateCondition(node.condition, 1, budget) ? node.show : node.otherwise;
      return branch ? renderNode(branch, depth + 1, components, componentStack) : document.createDocumentFragment();
    }

    if (t === "familyFilter") {
      if (Array.isArray(node.families) && node.families.length && node.families.indexOf(state.family) === -1) {
        return document.createDocumentFragment();
      }
      return renderNode(node.child, depth + 1, components, componentStack);
    }

    if (t === "vStack" || t === "hStack" || t === "zStack" || t === "grid") {
      const box = el("div", "wn-" + t);
      const rawGap = node.spacing !== undefined && node.spacing !== null ? Number(node.spacing) : 6;
      const gap = Math.min(20, Math.max(0, state.family === "small" ? rawGap * 0.75 : rawGap));
      box.style.gap = gap + "px";
      if (t === "vStack") {
        box.style.alignItems = node.alignment === "center" ? "center" : (node.alignment === "trailing" ? "flex-end" : "stretch");
      } else if (t === "hStack") {
        box.style.alignItems = node.alignment === "top" ? "flex-start" : (node.alignment === "bottom" ? "flex-end" : "center");
      } else if (t === "grid") {
        const cols = Math.min(4, Math.max(1, Number(node.columns || 2)));
        box.style.gridTemplateColumns = `repeat(${cols}, minmax(0, 1fr))`;
      } else if (t === "zStack" && node.alignment === "topTrailing") {
        box.style.placeItems = "start end";
        box.style.alignItems = "stretch";
      }
      if (node.surfaceColor) {
        box.style.background = "var(--awm-surface)";
        box.style.border = "1px solid var(--awm-border)";
        box.style.borderRadius = "11px";
        box.style.padding = "7px 8px";
      }
      const kids = Array.isArray(node.children) ? node.children : (node.child ? [node.child] : []);
      for (let i = 0; i < kids.length; i++) box.appendChild(renderNode(kids[i], depth + 1, components, componentStack));
      return box;
    }

    if (t === "spacer") return el("div", "wn-spacer");
    if (t === "divider") return el("div", "wn-divider");

    if (t === "text") {
      const style = node.style || node.textStyle || "body";
      const tx = el("div", "wn-text wn-t-" + style, readText(node));
      if (node.color) tx.style.color = c(node.color);
      if (node.maxLines) {
        tx.style.display = "-webkit-box";
        tx.style.webkitLineClamp = String(node.maxLines);
        tx.style.webkitBoxOrient = "vertical";
        tx.style.overflow = "hidden";
      }
      return tx;
    }

    if (t === "badge") {
      const bText = (node.bindKey && state.snap && state.snap.strings && state.snap.strings[node.bindKey]) || interpolateText(node.label, state.snap) || readText(node);
      const b = el("span", "wn-badge", bText);
      if (node.color) {
        const col = c(node.color);
        b.style.background = `color-mix(in srgb, ${col} ${state.isLightBg ? 15 : 22}%, transparent)`;
        b.style.color = col;
      }
      return b;
    }

    if (t === "deltaBadge") {
      const num = readNum(node.valueBindKey || node.bindKey, 0);
      const sfx = node.suffix || "";
      const pos = num >= 0;
      const dc = pos ? c(node.positiveColor || "green") : c(node.negativeColor || "coral");
      const db = el("span", "wn-badge", (pos ? "↗ +" : "↘ ") + fmtNum(num) + sfx);
      db.style.background = `color-mix(in srgb, ${dc} ${state.isLightBg ? 15 : 22}%, transparent)`;
      db.style.color = dc;
      return db;
    }

    if (t === "icon") {
      const sym = node.sfSymbol || node.systemName || node.name;
      const ic = el("span", "wn-icon" + (node.chip ? " chip" : ""), symGlyph(sym));
      const sz = Math.min(32, Math.max(11, Number(node.size || 15)));
      ic.style.fontSize = sz + "px";
      const col = c(node.color || "accent");
      if (node.chip) {
        ic.style.width = (sz + 10) + "px";
        ic.style.height = (sz + 10) + "px";
        ic.style.background = `color-mix(in srgb, ${col} ${state.isLightBg ? 15 : 22}%, transparent)`;
      }
      ic.style.color = col;
      return ic;
    }

    if (t === "bulletList") {
      const ul = el("div", "wn-bullets");
      const items = readStrs(node.bindKey || node.itemsKey, Array.isArray(node.fallbackItems) ? node.fallbackItems : ["Item 1", "Item 2"]);
      const lim = Math.min(items.length, state.family === "small" ? 2 : 5);
      for (let bi = 0; bi < lim; bi++) {
        const br = el("div", "wn-bullet-row");
        br.appendChild(el("span", "wn-dot"));
        br.appendChild(el("span", "wn-bullet-tx", items[bi]));
        ul.appendChild(br);
      }
      return ul;
    }

    if (t === "progressBar") {
      const pv = readNum(node.valueBindKey || node.valueKey, 0);
      const pg = Math.max(0.01, readNum(node.goalBindKey, Number(node.targetValue || node.maxValue || 100)));
      const pct = Math.max(0, Math.min(100, (pv / pg) * 100));
      const wrap = el("div", "wn-pbar-wrap");
      if (node.label) {
        const top = el("div", "wn-pbar-top");
        top.appendChild(el("span", "", node.label));
        top.appendChild(el("span", "", Math.round(pct) + "%"));
        wrap.appendChild(top);
      }
      const tr = el("div", "wn-pbar");
      const fl = el("div", "wn-pbar-fill");
      fl.style.width = pct + "%";
      fl.style.background = c(node.color || "accent");
      tr.appendChild(fl);
      wrap.appendChild(tr);
      return wrap;
    }

    if (t === "progressRing") {
      const rv = readNum(node.valueBindKey || node.valueKey, 0);
      const rg = Math.max(0.01, readNum(node.goalBindKey, Number(node.targetValue || node.maxValue || 100)));
      const rpct = Math.max(0, Math.min(1, rv / rg));
      const rsz = state.family === "small" ? 58 : (state.family === "large" ? 116 : 66);
      const stroke = state.family === "large" ? 9 : 6;
      const rad = (rsz - stroke) / 2;
      const circ = 2 * Math.PI * rad;
      const rw = el("div", "wn-ring-wrap");
      rw.style.width = rsz + "px";
      rw.style.height = rsz + "px";
      const sv = svgEl("svg", { width: rsz, height: rsz, viewBox: `0 0 ${rsz} ${rsz}` });
      sv.appendChild(svgEl("circle", { cx: rsz / 2, cy: rsz / 2, r: rad, fill: "none", stroke: "var(--awm-surface)", "stroke-width": stroke }));
      sv.appendChild(svgEl("circle", {
        cx: rsz / 2, cy: rsz / 2, r: rad, fill: "none", stroke: c(node.color || "accent"),
        "stroke-width": stroke, "stroke-linecap": "round",
        "stroke-dasharray": circ, "stroke-dashoffset": circ * (1 - rpct),
        transform: `rotate(-90 ${rsz / 2} ${rsz / 2})`
      }));
      rw.appendChild(sv);
      const center = el("div", "wn-ring-center");
      center.appendChild(el("div", "wn-ring-lbl", Math.round(rpct * 100) + "%"));
      if (node.unitLabel) center.appendChild(el("div", "wn-ring-unit", node.unitLabel));
      rw.appendChild(center);
      return rw;
    }

    if (t === "gauge") {
      const gv = readNum(node.valueBindKey || node.valueKey, 0);
      const gmin = Number(node.minValue || 0);
      const gmax = Math.max(gmin + 0.01, Number(node.maxValue || 100));
      const gpct = Math.max(0, Math.min(1, (gv - gmin) / (gmax - gmin)));
      const gsz = state.family === "small" ? 58 : (state.family === "large" ? 112 : 64);
      const gstroke = state.family === "large" ? 9 : 6;
      const grad = (gsz - gstroke) / 2;
      const gcirc = 2 * Math.PI * grad;
      const gw = el("div", "wn-ring-wrap");
      gw.style.width = gsz + "px";
      gw.style.height = gsz + "px";
      const gsv = svgEl("svg", { width: gsz, height: gsz, viewBox: `0 0 ${gsz} ${gsz}` });
      gsv.appendChild(svgEl("circle", { cx: gsz / 2, cy: gsz / 2, r: grad, fill: "none", stroke: "var(--awm-surface)", "stroke-width": gstroke }));
      gsv.appendChild(svgEl("circle", {
        cx: gsz / 2, cy: gsz / 2, r: grad, fill: "none", stroke: c(node.color || "accent"),
        "stroke-width": gstroke, "stroke-linecap": "round",
        "stroke-dasharray": gcirc, "stroke-dashoffset": gcirc * (1 - gpct),
        transform: `rotate(-90 ${gsz / 2} ${gsz / 2})`
      }));
      gw.appendChild(gsv);
      const gc = el("div", "wn-ring-center");
      gc.appendChild(el("div", "wn-ring-lbl", fmtNum(gv)));
      if (node.unitLabel) gc.appendChild(el("div", "wn-ring-unit", node.unitLabel));
      gw.appendChild(gc);
      return gw;
    }

    if (t === "activityRings") {
      const asz = Math.min(84, Math.max(46, Number(node.size || (state.family === "large" ? 76 : 62))));
      const aw = el("div", "wn-ring-wrap");
      aw.style.width = asz + "px";
      aw.style.height = asz + "px";
      const asv = svgEl("svg", { width: asz, height: asz, viewBox: "0 0 62 62" });
      const rings = Array.isArray(node.rings) && node.rings.length ? node.rings : [
        { valueBindKey: "", goalBindKey: "", color: "coral" },
        { valueBindKey: "", goalBindKey: "", color: "lime" },
        { valueBindKey: "", goalBindKey: "", color: "cyan" }
      ];
      const radii = [26, 19, 12];
      for (let ri = 0; ri < Math.min(3, rings.length); ri++) {
        const rSpec = rings[ri];
        const rv2 = readNum(rSpec.valueBindKey, 72);
        const rg2 = Math.max(0.01, readNum(rSpec.goalBindKey, 100));
        const rp2 = Math.max(0.06, Math.min(1, rv2 / rg2));
        const rc = 2 * Math.PI * radii[ri];
        asv.appendChild(svgEl("circle", { cx: 31, cy: 31, r: radii[ri], fill: "none", stroke: "var(--awm-surface)", "stroke-width": 5 }));
        asv.appendChild(svgEl("circle", { cx: 31, cy: 31, r: radii[ri], fill: "none", stroke: c(rSpec.color || "accent"), "stroke-width": 5, "stroke-linecap": "round", "stroke-dasharray": rc, "stroke-dashoffset": rc * (1 - rp2), transform: "rotate(-90 31 31)" }));
      }
      aw.appendChild(asv);
      return aw;
    }

    if (t === "barChart") {
      const vals = readNums(node.valuesBindKey || node.valuesKey, [4, 7, 5, 9, 6, 8]);
      const labels = readStrs(node.labelsBindKey || node.labelsKey, []);
      const maxBars = Math.min(vals.length, Number(node.maxBars || (state.family === "small" ? 5 : 8)));
      const sliceVals = vals.slice(-maxBars);
      const sliceLabels = labels.slice(-maxBars);
      const bmax = Math.max.apply(null, sliceVals.concat([1]));
      const bc = el("div", "wn-bars");
      bc.style.height = (state.family === "large" ? 104 : (labels.length ? 48 : 36)) + "px";
      for (let bci = 0; bci < sliceVals.length; bci++) {
        const col = el("div", "wn-bar-col");
        const bar = el("div", "wn-bar");
        bar.style.height = Math.max(10, Math.round((sliceVals[bci] / bmax) * 100)) + "%";
        const bCol = (node.barColors && node.barColors[bci]) ? c(node.barColors[bci]) :
          ((bci === sliceVals.length - 1 && node.highlightColor) ? c(node.highlightColor) : c(node.color || "accent"));
        bar.style.background = (bci === sliceVals.length - 1) ? bCol : `color-mix(in srgb, ${bCol} 62%, transparent)`;
        col.appendChild(bar);
        if (sliceLabels[bci]) col.appendChild(el("span", "wn-bar-lbl", sliceLabels[bci]));
        bc.appendChild(col);
      }
      return bc;
    }

    if (t === "sparkline") {
      const svs = readNums(node.valuesBindKey || node.valuesKey, [3, 5, 4, 7, 6, 9, 8]);
      const smin = Math.min.apply(null, svs);
      const smax = Math.max.apply(null, svs);
      const span = Math.max(0.01, smax - smin);
      const w = 160;
      const h = Math.min(96, Math.max(28, Number(node.height || (state.family === "large" ? 72 : 42))));
      const pts = [];
      for (let si = 0; si < svs.length; si++) {
        const x = (si / Math.max(1, svs.length - 1)) * (w - 4) + 2;
        const y = h - 4 - ((svs[si] - smin) / span) * (h - 8);
        pts.push(x.toFixed(1) + "," + y.toFixed(1));
      }
      const sp = el("div", "wn-spark");
      sp.style.height = h + "px";
      const ssvg = svgEl("svg", { viewBox: `0 0 ${w} ${h}`, preserveAspectRatio: "none" });
      if (node.filled !== false) {
        ssvg.appendChild(svgEl("polygon", { points: `2,${h} ${pts.join(" ")} ${w - 2},${h}`, fill: c(node.color || "accent"), opacity: "0.22" }));
      }
      ssvg.appendChild(svgEl("polyline", { points: pts.join(" "), fill: "none", stroke: c(node.color || "accent"), "stroke-width": 2.4, "stroke-linecap": "round", "stroke-linejoin": "round" }));
      sp.appendChild(ssvg);
      return sp;
    }

    if (t === "dotMatrix") {
      const dm = el("div", "wn-dots");
      const rawTotal = node.totalBindKey ? readNum(node.totalBindKey, 14) : Number(node.totalDots || 14);
      const total = Math.min(28, Math.max(4, Math.round(rawTotal)));
      const filled = Math.max(0, Math.round(readNum(node.completedBindKey, 5)));
      const cols = Math.min(10, Math.max(4, total <= 8 ? total : 7));
      dm.style.gridTemplateColumns = `repeat(${cols}, 1fr)`;
      for (let di = 0; di < total; di++) {
        const d = el("span", "wn-dm-cell");
        if (di < filled) d.style.background = c(node.color || "accent");
        dm.appendChild(d);
      }
      return dm;
    }

    if (t === "heatmap") {
      const hm = el("div", "wn-dots");
      const reqCols = Math.min(14, Math.max(3, Number(node.columns || 7)));
      const hvals = readNums(node.valuesBindKey, [0, 1, 2, 3, 1, 2, 0, 3, 2, 1, 2, 3, 1, 0]);
      const isShort = state.family !== "large";
      const hcols = (isShort && hvals.length >= 20 && reqCols <= 7) ? 14 : reqCols;
      hm.style.gridTemplateColumns = `repeat(${hcols}, 1fr)`;
      const hmax = Math.max(1, Number(node.maxIntensity || Math.max.apply(null, hvals.concat([1]))));
      for (let hi = 0; hi < Math.min(hcols * 6, hvals.length); hi++) {
        const hc = el("span", "wn-dm-cell");
        const op = Math.max(0.14, Math.min(1, hvals[hi] / hmax));
        if (hvals[hi] > 0) {
          hc.style.background = c(node.color || "accent");
          hc.style.opacity = op.toFixed(2);
        }
        hm.appendChild(hc);
      }
      return hm;
    }

    if (t === "stackedBar") {
      const sbw = el("div", "wn-pbar-wrap");
      const stb = el("div", "wn-pbar");
      stb.style.height = Math.min(18, Math.max(7, Number(node.height || 10))) + "px";
      stb.style.display = "flex";
      const segs = Array.isArray(node.segments) ? node.segments : [];
      const stot = segs.reduce((a, sg) => a + Math.max(0, readNum(sg.valueBindKey, Number(sg.value || 1))), 0) || 1;
      for (let sti = 0; sti < segs.length; sti++) {
        const sItem = segs[sti];
        const svv = Math.max(0, readNum(sItem.valueBindKey, Number(sItem.value || 1)));
        const seg = el("div", "");
        seg.style.width = ((svv / stot) * 100) + "%";
        seg.style.background = c(sItem.color || "accent");
        seg.style.height = "100%";
        stb.appendChild(seg);
      }
      sbw.appendChild(stb);
      if (node.showLegend && segs.length && state.family !== "small") {
        const leg = el("div", "wn-legend");
        segs.forEach((sg) => {
          const item = el("span", "wn-legend-item");
          const dot = el("span", "wn-legend-dot");
          dot.style.background = c(sg.color || "accent");
          item.appendChild(dot);
          item.appendChild(el("span", "", `${sg.label || ""} ${fmtNum(readNum(sg.valueBindKey, sg.value || 0))}`.trim()));
          leg.appendChild(item);
        });
        sbw.appendChild(leg);
      }
      return sbw;
    }

    if (t === "weekStrip") {
      const ws = el("div", "wn-week");
      const days = ["M", "T", "W", "T", "F", "S", "S"];
      const active = Math.min(6, Math.max(0, (new Date().getDay() + 6) % 7));
      for (let wi = 0; wi < 7; wi++) {
        const wd = el("div", "wn-wday" + (wi === active ? " active" : ""), days[wi]);
        if (wi === active) {
          wd.style.background = c(node.color || "accent");
          wd.style.color = state.isLightBg ? "#fff" : "#0f172a";
        }
        ws.appendChild(wd);
      }
      return ws;
    }

    if (t === "miniCalendar") {
      const now = new Date();
      const hiDays = node.highlightedDaysBindKey ? new Set(readNums(node.highlightedDaysBindKey, [])) : new Set();
      const accentCol = c(node.color || "accent");
      const activeInk = state.isLightBg ? "#fff" : "#0f172a";

      if (state.family === "small") {
        // HeightTier.short (small): compact 1-week strip
        const ws = el("div", "wn-week");
        const days = ["S", "M", "T", "W", "T", "F", "S"];
        const start = new Date(now);
        start.setDate(now.getDate() - now.getDay());
        for (let wi = 0; wi < 7; wi++) {
          const d = new Date(start);
          d.setDate(start.getDate() + wi);
          const isToday = d.toDateString() === now.toDateString();
          const marked = hiDays.has(d.getDate());
          const wd = el("div", "wn-wday" + (isToday ? " active" : ""), `${days[wi]}`);
          if (isToday) {
            wd.style.background = accentCol;
            wd.style.color = activeInk;
          } else if (marked) {
            wd.style.background = `color-mix(in srgb, ${accentCol} 26%, transparent)`;
          }
          ws.appendChild(wd);
        }
        return ws;
      }

      const wrap = el("div", "wn-cal-wrap");
      const monthTitle = now.toLocaleDateString("en-US", { month: "short", year: "numeric" });
      const titleEl = el("div", "wn-cal-title", monthTitle);
      titleEl.style.color = accentCol;
      wrap.appendChild(titleEl);

      const mc = el("div", "wn-cal");
      const syms = ["S", "M", "T", "W", "T", "F", "S"];
      if (state.family === "medium") {
        // HeightTier.short (medium): compact 2-week strip so stackedBar/legend fit cleanly
        syms.forEach((s) => wrap.appendChild && mc.appendChild(el("span", "wn-cal-h", s)));
        const start = new Date(now);
        start.setDate(now.getDate() - now.getDay());
        for (let i = 0; i < 14; i++) {
          const d = new Date(start);
          d.setDate(start.getDate() + i);
          const dayNum = d.getDate();
          const isToday = d.toDateString() === now.toDateString();
          const marked = hiDays.has(dayNum);
          const cell = el("span", "wn-cal-d" + (isToday ? " active" : ""), String(dayNum));
          if (isToday) {
            cell.style.background = accentCol;
            cell.style.color = activeInk;
          } else if (marked) {
            cell.style.background = `color-mix(in srgb, ${accentCol} 26%, transparent)`;
          }
          mc.appendChild(cell);
        }
      } else {
        // HeightTier.tall (large): full 6-row-safe month grid (all days 1..31)
        const monthStart = new Date(now.getFullYear(), now.getMonth(), 1);
        const daysInMonth = new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate();
        const leading = monthStart.getDay();
        const today = now.getDate();
        const totalCells = Math.min(42, leading + daysInMonth);
        for (let ci = 0; ci < totalCells; ci++) {
          const dayNum = ci - leading + 1;
          if (dayNum < 1) {
            mc.appendChild(el("span", "wn-cal-d", ""));
          } else {
            const isToday = dayNum === today;
            const marked = hiDays.has(dayNum);
            const cell = el("span", "wn-cal-d" + (isToday ? " active" : ""), String(dayNum));
            if (isToday) {
              cell.style.background = accentCol;
              cell.style.color = activeInk;
            } else if (marked) {
              cell.style.background = `color-mix(in srgb, ${accentCol} 26%, transparent)`;
            }
            mc.appendChild(cell);
          }
        }
      }
      wrap.appendChild(mc);
      return wrap;
    }

    if (t === "relativeDate") {
      const raw = state.snap && state.snap.timestamps && state.snap.timestamps[node.timestampBindKey];
      const text = formatCountdownFallback(raw, node.fallbackText);
      const txrd = el("div", "wn-text wn-t-headline", text);
      if (node.color) txrd.style.color = c(node.color);
      return txrd;
    }

    if (t === "scoreGrid") {
      const sg = el("div", "wn-score");
      const tiles = [];
      if (node.left) tiles.push(node.left);
      if (node.right) tiles.push(node.right);
      for (let sgi = 0; sgi < tiles.length; sgi++) {
        const tile = tiles[sgi];
        const sgc = el("div", "wn-score-cell");
        sgc.appendChild(el("span", "wn-score-v", readNum(tile.valueBindKey, tile.fallbackValue || 0)));
        sgc.appendChild(el("span", "wn-score-l", tile.label || ""));
        sg.appendChild(sgc);
      }
      return sg;
    }

    if (t === "checklist") {
      if (state.family === "small") return document.createDocumentFragment();
      const ik = node.itemsBindKey || node.itemsKey;
      const cl = el("div", "wn-checklist");
      const list = (state.snap && state.snap.checklists && state.snap.checklists[ik]) || [];
      const clim = Math.min(list.length, state.family === "large" ? 6 : 4);
      for (let ci = 0; ci < clim; ci++) {
        ((idx, item) => {
          const row = el("button", "wn-check-row" + (item.done ? " done" : ""));
          row.type = "button";
          const chk = el("span", "wn-chk", item.done ? "✓" : "");
          if (item.done && node.checkedColor) {
            chk.style.background = c(node.checkedColor);
            chk.style.borderColor = c(node.checkedColor);
          }
          row.appendChild(chk);
          row.appendChild(el("span", "wn-chk-tx", item.title || item.label || "Task"));
          row.addEventListener("click", (ev) => stopAndApply(ev, { type: "toggleChecklistItem", itemsKey: ik, itemIndex: idx }));
          cl.appendChild(row);
        })(ci, list[ci]);
      }
      return cl;
    }

    if (t === "stepper") {
      const ck = node.counterKey || node.valueKey;
      const sw = el("div", "wn-stepper-row");
      if (node.label) sw.appendChild(el("span", "wn-step-label", node.label));
      const st = el("div", "wn-stepper");
      const dec = el("button", "wn-step-btn", "−");
      dec.type = "button";
      const cur = readNum(ck, 0);
      const unit = node.unitLabel || node.unit || "";
      const lbl = el("span", "wn-step-val", fmtNum(cur) + (unit ? " " + unit : ""));
      const inc = el("button", "wn-step-btn accent", "+");
      inc.type = "button";
      inc.style.background = c(node.color || "accent");
      inc.style.color = state.isLightBg ? "#fff" : "#0f172a";
      const step = Number(node.step || 1);
      dec.addEventListener("click", (ev) => stopAndApply(ev, { type: "incrementCounter", counterKey: ck, step: -step, minValue: node.minValue }));
      inc.addEventListener("click", (ev) => stopAndApply(ev, { type: "incrementCounter", counterKey: ck, step: step, maxValue: node.maxValue }));
      st.appendChild(dec);
      st.appendChild(lbl);
      st.appendChild(inc);
      sw.appendChild(st);
      return sw;
    }

    if (t === "quickAddRow") {
      const qk = node.counterKey || node.valueKey;
      const qa = el("div", "wn-quickadd");
      const amts = Array.isArray(node.amounts) ? node.amounts : [1, 2, 5];
      const rawUnit = String(node.unitLabel || "").trim();
      const isPrefix = rawUnit === "$" || rawUnit === "€" || rawUnit === "£" || rawUnit === "¥";
      for (let qi = 0; qi < Math.min(4, amts.length); qi++) {
        ((amt) => {
          const amtStr = fmtNum(amt);
          const qLabel = state.family === "small"
            ? (isPrefix ? `+${rawUnit}${amtStr}` : `+${amtStr}`)
            : (isPrefix ? `+${rawUnit}${amtStr}` : `+${amtStr}${rawUnit ? " " + rawUnit : ""}`);
          const qbtn = el("button", "wn-qbtn", qLabel);
          qbtn.type = "button";
          const col = c(node.color || "accent");
          qbtn.style.background = `color-mix(in srgb, ${col} ${state.isLightBg ? 14 : 20}%, transparent)`;
          qbtn.style.borderColor = `color-mix(in srgb, ${col} 35%, transparent)`;
          qbtn.addEventListener("click", (ev) => stopAndApply(ev, { type: "incrementCounter", counterKey: qk, step: Number(amt), maxValue: node.maxValue }));
          qa.appendChild(qbtn);
        })(amts[qi]);
      }
      return qa;
    }

    if (t === "actionButton") {
      const isUndo = node.style === "undoPill" || (node.action && node.action.type === "undoCounter");
      const btn = el("button", "wn-btn" + (isUndo ? " undo" : (node.style === "primary" ? " prom" : "")), node.label || "Action");
      btn.type = "button";
      if (node.style === "primary") {
        btn.style.background = c(node.color || "accent");
        btn.style.color = state.isLightBg ? "#fff" : "#0f172a";
      }
      btn.addEventListener("click", (ev) => stopAndApply(ev, node.action));
      return btn;
    }

    if (t === "toggleButton") {
      const tk = node.stateKey;
      const isOn = state.snap && state.snap.strings && (state.snap.strings[tk] === "true" || state.snap.strings[tk] === "on" || state.snap.strings[tk] === "1");
      const tb = el("button", "wn-btn prom", isOn ? (node.onLabel || node.label || "On") : (node.offLabel || node.label || "Off"));
      tb.type = "button";
      tb.style.background = c(isOn ? (node.onColor || "green") : (node.offColor || "muted"));
      tb.style.color = state.isLightBg ? "#fff" : "#0f172a";
      tb.addEventListener("click", (ev) => stopAndApply(ev, { type: "toggleFlag", flagKey: tk }));
      return tb;
    }

    if (t === "refreshButton") {
      const rb = el("button", "wn-btn undo", "↻ " + (node.label || "Refresh"));
      rb.type = "button";
      rb.addEventListener("click", (ev) => { ev.preventDefault(); ev.stopPropagation(); });
      return rb;
    }

    if (t === "statePicker") {
      const spk = el("div", "wn-quickadd");
      const sopts = Array.isArray(node.options) ? node.options : [];
      const curS = state.snap && state.snap.strings ? state.snap.strings[node.stateKey] : sopts[0];
      for (let spi = 0; spi < Math.min(4, sopts.length); spi++) {
        ((o) => {
          const sb = el("button", "wn-chip" + (o === curS ? " active" : ""), String(o));
          sb.type = "button";
          if (o === curS) {
            sb.style.background = c(node.color || "accent");
            sb.style.color = state.isLightBg ? "#fff" : "#0f172a";
          }
          sb.addEventListener("click", (ev) => stopAndApply(ev, { type: "setState", stateKey: node.stateKey, value: o }));
          spk.appendChild(sb);
        })(sopts[spi]);
      }
      return spk;
    }

    if (t === "qrCode") {
      const qr = el("div", "wn-qr");
      qr.appendChild(buildQrSvg(state.family === "large" ? 88 : 54));
      return qr;
    }
    if (t === "mapSnapshot") {
      return buildMapBox(node.label || "Map", node.height);
    }
    if (t === "image") return el("div", "wn-placeholder", symGlyph(node.fallbackSymbol || "photo"));

    return document.createDocumentFragment();
  }

  function renderShellEl(layout, slots, comps) {
    const fam = state.family;
    const wrap = el("div", "wn-shell wn-shell-" + layout);
    const r = (node) => renderNode(node, 0, comps, []);
    const append = (parent, node) => { if (node) parent.appendChild(r(node)); };
    const spacer = () => el("div", "wn-spacer");

    if (layout === "heroMetric") {
      append(wrap, slots.header);
      wrap.appendChild(spacer());
      if (fam === "medium" && slots.primary && slots.secondary) {
        const row = el("div", "wn-shell-row");
        append(row, slots.primary); row.appendChild(spacer()); append(row, slots.secondary);
        wrap.appendChild(row);
      } else {
        append(wrap, slots.primary);
        if (fam !== "small") append(wrap, slots.secondary);
      }
      wrap.appendChild(spacer());
      append(wrap, slots.actions);
      if (fam !== "small") append(wrap, slots.footer);
      return wrap;
    }
    if (layout === "splitRing") {
      if (fam === "medium" && slots.secondary) {
        const sr = el("div", "wn-shell-row");
        sr.style.height = "100%";
        sr.style.gap = "16px";
        const left = el("div", "wn-vStack wn-shell-grow");
        left.style.height = "100%";
        left.style.justifyContent = "space-between";
        append(left, slots.header);
        append(left, slots.primary);
        if (slots.actions) append(left, slots.actions);
        else if (slots.footer) append(left, slots.footer);
        sr.appendChild(left);
        append(sr, slots.secondary);
        return sr;
      }
      append(wrap, slots.header);
      wrap.appendChild(spacer());
      if (slots.primary && slots.secondary) {
        const sr = el("div", "wn-shell-row");
        const left = el("div", "wn-shell-grow");
        append(left, slots.primary);
        sr.appendChild(left);
        append(sr, slots.secondary);
        wrap.appendChild(sr);
      } else {
        append(wrap, slots.primary || slots.secondary);
      }
      wrap.appendChild(spacer());
      if (fam === "large") wrap.appendChild(el("div", "wn-divider"));
      append(wrap, slots.actions);
      if (fam === "large") append(wrap, slots.footer);
      return wrap;
    }
    if (layout === "chartCard") {
      append(wrap, slots.header);
      if (fam === "medium" && slots.primary && slots.footer) {
        const cr = el("div", "wn-shell-row");
        append(cr, slots.primary); cr.appendChild(spacer()); append(cr, slots.footer);
        wrap.appendChild(cr);
      } else {
        append(wrap, slots.primary);
      }
      if (fam === "large") wrap.appendChild(spacer());
      append(wrap, slots.secondary);
      wrap.appendChild(spacer());
      append(wrap, slots.actions);
      if (fam === "large") append(wrap, slots.footer);
      return wrap;
    }
    if (layout === "checklistCard") {
      append(wrap, slots.header);
      if (fam !== "small") append(wrap, slots.secondary);
      append(wrap, slots.primary);
      wrap.appendChild(spacer());
      append(wrap, slots.actions);
      if (fam === "large") append(wrap, slots.footer);
      return wrap;
    }
    if (layout === "countdownHero") {
      append(wrap, slots.header);
      wrap.appendChild(spacer());
      if (fam === "medium" && slots.primary && slots.secondary) {
        const cd = el("div", "wn-shell-row");
        append(cd, slots.primary); cd.appendChild(spacer()); append(cd, slots.secondary);
        wrap.appendChild(cd);
      } else {
        append(wrap, slots.primary);
        if (fam === "large") wrap.appendChild(el("div", "wn-divider"));
        if (fam !== "small") append(wrap, slots.secondary);
      }
      wrap.appendChild(spacer());
      append(wrap, slots.actions);
      if (fam !== "small" || !slots.actions) append(wrap, slots.footer);
      return wrap;
    }
    return null;
  }

  function applyScale() {
    const card = sizer.firstElementChild;
    if (!card) return;
    const ref = REF_SIZES[state.family] || REF_SIZES.medium;
    const availW = Math.max(120, mount.clientWidth || ref.w);
    const scaleW = state.family === "small" ? Math.min(maxSmallScale, availW / ref.w) : (availW / ref.w);
    const scaleH = maxHeight ? (maxHeight / ref.h) : Infinity;
    const scale = Math.max(0.35, Math.min(scaleW, scaleH));
    sizer.style.width = Math.round(ref.w * scale) + "px";
    sizer.style.height = Math.round(ref.h * scale) + "px";
    card.style.width = ref.w + "px";
    card.style.height = ref.h + "px";
    card.style.transform = `scale(${scale.toFixed(4)})`;
    card.style.transformOrigin = "top left";
  }

  function render() {
    if (!state.payload) return;
    const spec = state.payload.spec || {};
    state.snap = resolveComputed(spec.computed, state.rawSnap);

    const card = el("div", "awm-widget fam-" + state.family);
    const themeInfo = applyCardTheme(card, spec, themes, options.surface);
    state.isLightBg = themeInfo.isLightBg;

    const hasSlots = spec.slots && typeof spec.slots === "object" && Object.keys(spec.slots).length > 0;
    if (spec.layout && spec.layout !== "custom" && hasSlots) {
      const shEl = renderShellEl(spec.layout, spec.slots, spec.components || {});
      card.appendChild(shEl || renderNode(spec.rootNode, 0, spec.components || {}, []));
    } else if (spec.rootNode) {
      card.appendChild(renderNode(spec.rootNode, 0, spec.components || {}, []));
    } else {
      card.appendChild(el("div", "wn-text wn-t-headline", state.payload.title || "Custom Widget"));
    }

    sizer.innerHTML = "";
    sizer.appendChild(card);
    applyScale();
    if (typeof onRender === "function") {
      onRender({ family: state.family, themeLabel: themeInfo.label, ref: REF_SIZES[state.family] || REF_SIZES.medium });
    }
  }

  function setPayload(p) {
    if (!p || !p.spec) return;
    state.payload = p;
    state.rawSnap = cloneSnap(p.initialSnapshot || {});
    state.undo = [];
    if (!initialFamily) {
      state.family = (p.spec.preferredFamily === "small" || p.spec.preferredFamily === "large") ? p.spec.preferredFamily : "medium";
    }
    render();
  }

  function setFamily(fam) {
    if (fam !== "small" && fam !== "medium" && fam !== "large") return;
    state.family = fam;
    render();
  }

  let ro = null;
  let rafId = 0;
  const scheduleScale = () => {
    if (rafId) cancelAnimationFrame(rafId);
    rafId = requestAnimationFrame(() => {
      rafId = 0;
      applyScale();
    });
  };
  if (typeof ResizeObserver !== "undefined") {
    ro = new ResizeObserver(scheduleScale);
    ro.observe(mount);
  } else {
    window.addEventListener("resize", scheduleScale);
  }

  if (initialPayload) setPayload(initialPayload);

  return {
    setPayload,
    setFamily,
    applyScale,
    destroy() {
      if (rafId) cancelAnimationFrame(rafId);
      if (ro) ro.disconnect();
      else window.removeEventListener("resize", scheduleScale);
    }
  };
}
