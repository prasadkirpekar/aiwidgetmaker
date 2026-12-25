// AUTO-GENERATED from shared/widget-engine/widget-engine.js — do not edit directly.
// Canonical Widget Engine v2 JS renderer & runtime evaluator.
// Single source of truth synced into BOTH:
//   - BackendProxy/preview-src/widget-engine.js (MCP preview & /open/:id)
//   - website/src/lib/widgetEngine.js (Next.js template gallery & guides)
// Run `bun scripts/sync-widget-engine.ts` after editing this file or shared/{icons,fonts}.json.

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

// --- BEGIN REGISTRIES ---
export const FONTS = {
  "system": "system-ui, -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif",
  "rounded": "'Nunito', ui-rounded, 'SF Pro Rounded', system-ui, sans-serif",
  "serif": "'Noto Serif', ui-serif, 'New York', Georgia, serif",
  "mono": "'Roboto Mono', ui-monospace, 'SF Mono', Menlo, monospace",
  "geometric": "'Jost', 'Futura', 'Century Gothic', sans-serif",
  "humanist": "'Nunito Sans', 'Avenir Next', Avenir, sans-serif",
  "grotesk": "'Inter', 'Helvetica Neue', Helvetica, Arial, sans-serif",
  "editorial": "'Merriweather', Georgia, Cambria, serif",
  "typewriter": "'Courier Prime', 'American Typewriter', 'Courier New', monospace",
  "engraved": "'Cinzel', 'Copperplate', Georgia, serif",
  "elegant": "'Marcellus', 'Optima', 'Palatino Linotype', serif"
};
export const ICONS = {"airplane":{"material":"flight","glyph":"✈"},"airplane-departure":{"material":"flight_takeoff","glyph":"🛫"},"airplane-landing":{"material":"flight_land","glyph":"🛬"},"airplane-takeoff":{"material":"flight_takeoff","glyph":"🛫"},"alarm":{"material":"alarm","glyph":"⏰"},"ant":{"material":"bug_report","glyph":"🐜"},"antenna":{"material":"cell_tower","glyph":"📡"},"apple":{"material":"nutrition","glyph":"🍎"},"archive":{"material":"archive","glyph":"📦"},"arrow-clockwise":{"material":"refresh","glyph":"↻"},"arrow-down":{"material":"arrow_downward","glyph":"↓"},"arrow-down-right":{"material":"south_east","glyph":"↘"},"arrow-left":{"material":"arrow_back","glyph":"←"},"arrow-right":{"material":"arrow_forward","glyph":"→"},"arrow-up":{"material":"arrow_upward","glyph":"↑"},"arrow-up-right":{"material":"north_east","glyph":"↗"},"bag":{"material":"shopping_bag","glyph":"🛍"},"bank":{"material":"account_balance","glyph":"🏛"},"banknote":{"material":"payments","glyph":"💵"},"baseball":{"material":"sports_baseball","glyph":"⚾"},"basketball":{"material":"sports_basketball","glyph":"🏀"},"battery":{"material":"battery_full","glyph":"🔋"},"battery-charging":{"material":"battery_charging_full","glyph":"🔋"},"bed":{"material":"bed","glyph":"🛏"},"bed-double":{"material":"bed","glyph":"🛏"},"bell":{"material":"notifications","glyph":"🔔"},"bell-off":{"material":"notifications_off","glyph":"🔕"},"bike":{"material":"directions_bike","glyph":"🚲"},"birthday-cake":{"material":"cake","glyph":"🎂"},"bitcoin":{"material":"currency_bitcoin","glyph":"₿"},"bluetooth":{"material":"bluetooth","glyph":"ᛒ"},"bolt":{"material":"bolt","glyph":"⚡"},"bolt-heart":{"material":"monitor_heart","glyph":"💓"},"book":{"material":"menu_book","glyph":"📖"},"book-closed":{"material":"book","glyph":"📕"},"bookmark":{"material":"bookmark","glyph":"🔖"},"books":{"material":"library_books","glyph":"📚"},"books-vertical":{"material":"library_books","glyph":"📚"},"brain":{"material":"psychology","glyph":"🧠"},"brain-head-profile":{"material":"psychology","glyph":"🧠"},"branch":{"material":"alt_route","glyph":"⑂"},"briefcase":{"material":"work","glyph":"💼"},"bug":{"material":"bug_report","glyph":"🐜"},"building":{"material":"apartment","glyph":"🏢"},"bus":{"material":"directions_bus","glyph":"🚌"},"cake":{"material":"cake","glyph":"🎂"},"calendar":{"material":"calendar_today","glyph":"📅"},"calendar-badge-clock":{"material":"event","glyph":"📅"},"calendar-clock":{"material":"event","glyph":"📅"},"camera":{"material":"photo_camera","glyph":"📷"},"car":{"material":"directions_car","glyph":"🚗"},"carrot":{"material":"nutrition","glyph":"🍎"},"cart":{"material":"shopping_cart","glyph":"🛒"},"chart-bar":{"material":"bar_chart","glyph":"📊"},"chart-bar-xaxis":{"material":"equalizer","glyph":"ılı"},"chart-down":{"material":"trending_down","glyph":"↘"},"chart-line":{"material":"show_chart","glyph":"📈"},"chart-line-uptrend-xyaxis":{"material":"trending_up","glyph":"↗"},"chart-pie":{"material":"pie_chart","glyph":"◔"},"chart-up":{"material":"trending_up","glyph":"↗"},"chart-xyaxis-line":{"material":"show_chart","glyph":"📈"},"check":{"material":"check","glyph":"✓"},"check-circle":{"material":"check_circle","glyph":"✓"},"checklist":{"material":"checklist","glyph":"☑"},"checkmark":{"material":"check_circle","glyph":"✓"},"checkmark-seal":{"material":"verified","glyph":"✦"},"chevron-left-forwardslash-chevron-right":{"material":"code","glyph":"⟨/⟩"},"circle":{"material":"circle","glyph":"○"},"circle-grid-2x2":{"material":"grid_view","glyph":"⊞"},"clipboard":{"material":"assignment","glyph":"📋"},"clock":{"material":"schedule","glyph":"🕐"},"clock-arrow-circlepath":{"material":"history","glyph":"↺"},"cloud":{"material":"cloud","glyph":"☁"},"code":{"material":"code","glyph":"⟨/⟩"},"compass":{"material":"explore","glyph":"🧭"},"copy":{"material":"content_copy","glyph":"⧉"},"cpu":{"material":"memory","glyph":"▦"},"credit-card":{"material":"credit_card","glyph":"💳"},"cup":{"material":"coffee","glyph":"☕"},"cup-and-saucer":{"material":"coffee","glyph":"☕"},"database":{"material":"database","glyph":"🗄"},"delay":{"material":"schedule","glyph":"🕐"},"doc-note":{"material":"article","glyph":"📄"},"doc-plaintext":{"material":"description","glyph":"📄"},"doc-richtext":{"material":"article","glyph":"📄"},"doc-text":{"material":"article","glyph":"📄"},"dollar":{"material":"attach_money","glyph":"$"},"dollarsign":{"material":"paid","glyph":"$"},"dot":{"material":"fiber_manual_record","glyph":"●"},"download":{"material":"download","glyph":"↓"},"drop":{"material":"water_drop","glyph":"💧"},"dumbbell":{"material":"fitness_center","glyph":"🏋"},"envelope":{"material":"email","glyph":"✉"},"error":{"material":"error","glyph":"!"},"euro":{"material":"euro","glyph":"€"},"ev-charger":{"material":"ev_station","glyph":"⚡"},"eye":{"material":"visibility","glyph":"👁"},"eye-off":{"material":"visibility_off","glyph":"◌"},"face-smiling":{"material":"sentiment_satisfied","glyph":"☺"},"family":{"material":"family_restroom","glyph":"👪"},"ferry":{"material":"directions_boat","glyph":"⛵"},"figure-and-child-holdinghands":{"material":"family_restroom","glyph":"👪"},"figure-cooldown":{"material":"self_improvement","glyph":"🧘"},"figure-pickleball":{"material":"sports_tennis","glyph":"🎾"},"figure-run":{"material":"directions_run","glyph":"🏃"},"figure-strengthtraining-traditional":{"material":"fitness_center","glyph":"🏋"},"figure-walk":{"material":"directions_walk","glyph":"🚶"},"file":{"material":"description","glyph":"📄"},"film":{"material":"movie","glyph":"🎬"},"filter":{"material":"filter_list","glyph":"☰"},"flag":{"material":"flag","glyph":"⚑"},"flame":{"material":"local_fire_department","glyph":"🔥"},"fog":{"material":"foggy","glyph":"🌫"},"folder":{"material":"folder","glyph":"📁"},"football":{"material":"sports_football","glyph":"🏈"},"footprints":{"material":"footprint","glyph":"👣"},"fork-knife":{"material":"restaurant","glyph":"🍴"},"fuel":{"material":"local_gas_station","glyph":"⛽"},"gamecontroller":{"material":"sports_esports","glyph":"🎮"},"gear":{"material":"settings","glyph":"⚙"},"gift":{"material":"card_giftcard","glyph":"🎟"},"giftcard":{"material":"redeem","glyph":"🎁"},"globe":{"material":"public","glyph":"🌐"},"globe-americas":{"material":"public","glyph":"🌐"},"golf":{"material":"sports_golf","glyph":"⛳"},"graduation":{"material":"school","glyph":"🎓"},"graduationcap":{"material":"school","glyph":"🎓"},"hand-raised":{"material":"front_hand","glyph":"✋"},"headphones":{"material":"headphones","glyph":"🎧"},"heart":{"material":"favorite","glyph":"♥"},"heart-pulse":{"material":"monitor_heart","glyph":"💓"},"help":{"material":"help","glyph":"?"},"history":{"material":"history","glyph":"↺"},"hourglass":{"material":"hourglass_empty","glyph":"⏳"},"house":{"material":"home","glyph":"🏠"},"humidity":{"material":"humidity_percentage","glyph":"💧"},"inbox":{"material":"inbox","glyph":"📥"},"info":{"material":"info","glyph":"ℹ"},"iphone-slash":{"material":"phonelink_erase","glyph":"📵"},"key":{"material":"key","glyph":"🔑"},"lamp":{"material":"light","glyph":"☀"},"laptop":{"material":"laptop","glyph":"💻"},"leaf":{"material":"eco","glyph":"🌿"},"lightbulb":{"material":"lightbulb","glyph":"💡"},"link":{"material":"link","glyph":"🔗"},"list":{"material":"format_list_bulleted","glyph":"☰"},"list-bullet-rectangle":{"material":"view_list","glyph":"☰"},"location":{"material":"location_on","glyph":"📍"},"lock":{"material":"lock","glyph":"🔒"},"lungs":{"material":"pulmonology","glyph":"🫁"},"mail":{"material":"email","glyph":"✉"},"map":{"material":"map","glyph":"🗺"},"mappin-and-ellipse":{"material":"location_on","glyph":"📍"},"medal":{"material":"military_tech","glyph":"🏅"},"message":{"material":"chat_bubble","glyph":"💬"},"mic":{"material":"mic","glyph":"🎙"},"minus":{"material":"remove","glyph":"−"},"moon":{"material":"dark_mode","glyph":"🌙"},"moon-stars":{"material":"bedtime","glyph":"🌙"},"mountain":{"material":"landscape","glyph":"⛰"},"mug":{"material":"local_cafe","glyph":"☕"},"music":{"material":"music_note","glyph":"♪"},"music-note":{"material":"music_note","glyph":"♪"},"newspaper":{"material":"newspaper","glyph":"📰"},"note":{"material":"sticky_note_2","glyph":"📝"},"note-text":{"material":"sticky_note_2","glyph":"📝"},"opticaldisc":{"material":"album","glyph":"💿"},"package":{"material":"inventory_2","glyph":"📦"},"paperplane":{"material":"send","glyph":"➤"},"parking":{"material":"local_parking","glyph":"P"},"partly-cloudy":{"material":"partly_cloudy_day","glyph":"⛅"},"party":{"material":"celebration","glyph":"🎉"},"party-popper":{"material":"celebration","glyph":"🎉"},"pause":{"material":"pause","glyph":"❚❚"},"paw":{"material":"pets","glyph":"🐾"},"pawprint":{"material":"pets","glyph":"🐾"},"pencil":{"material":"edit","glyph":"✎"},"pencil-and-outline":{"material":"edit","glyph":"✎"},"people":{"material":"group","glyph":"👥"},"percent":{"material":"percent","glyph":"%"},"person":{"material":"person","glyph":"👤"},"person-2":{"material":"group","glyph":"👥"},"person-wave-2":{"material":"waving_hand","glyph":"👋"},"phone":{"material":"call","glyph":"☎"},"photo":{"material":"image","glyph":"🖼"},"pickleball":{"material":"sports_tennis","glyph":"🎾"},"pill":{"material":"medication","glyph":"💊"},"pills":{"material":"medication","glyph":"💊"},"pin":{"material":"push_pin","glyph":"📌"},"play":{"material":"play_arrow","glyph":"▶"},"plus":{"material":"add","glyph":"＋"},"podcast":{"material":"graphic_eq","glyph":"〰"},"pound":{"material":"currency_pound","glyph":"£"},"qrcode":{"material":"qr_code_2","glyph":"▦"},"questionmark":{"material":"help","glyph":"?"},"quote":{"material":"format_quote","glyph":"“"},"quote-bubble":{"material":"format_quote","glyph":"“"},"rain":{"material":"rainy","glyph":"🌧"},"receipt":{"material":"receipt_long","glyph":"🧾"},"rectangle-stack":{"material":"layers","glyph":"◫"},"refresh":{"material":"refresh","glyph":"↻"},"repeat":{"material":"repeat","glyph":"↻"},"rocket":{"material":"rocket_launch","glyph":"🚀"},"route":{"material":"route","glyph":"⑂"},"run":{"material":"directions_run","glyph":"🏃"},"scale":{"material":"monitor_weight","glyph":"⚖"},"scissors":{"material":"content_cut","glyph":"✂"},"scooter":{"material":"electric_scooter","glyph":"🛴"},"search":{"material":"search","glyph":"⌕"},"send":{"material":"send","glyph":"➤"},"server":{"material":"dns","glyph":"🖧"},"share":{"material":"share","glyph":"↗"},"shield":{"material":"shield","glyph":"🛡"},"shield-lefthalf-filled":{"material":"security","glyph":"🛡"},"shirt":{"material":"checkroom","glyph":"👕"},"smile":{"material":"sentiment_satisfied","glyph":"☺"},"snow":{"material":"ac_unit","glyph":"❄"},"snowflake":{"material":"ac_unit","glyph":"❄"},"soccer":{"material":"sports_soccer","glyph":"⚽"},"sparkles":{"material":"auto_awesome","glyph":"✦"},"speaker":{"material":"volume_up","glyph":"🔊"},"speedometer":{"material":"speed","glyph":"◴"},"sportscourt":{"material":"sports_score","glyph":"🏁"},"square":{"material":"square","glyph":"■"},"square-grid-3x3":{"material":"apps","glyph":"⊞"},"square-grid-4x3":{"material":"view_module","glyph":"▦"},"square-stack-3d-up":{"material":"view_carousel","glyph":"▤"},"star":{"material":"star","glyph":"★"},"stethoscope":{"material":"stethoscope","glyph":"🩺"},"stopwatch":{"material":"timer","glyph":"⏱"},"storm":{"material":"thunderstorm","glyph":"⛈"},"subway":{"material":"subway","glyph":"🚇"},"suitcase":{"material":"luggage","glyph":"🧳"},"sun":{"material":"wb_sunny","glyph":"☀"},"sun-max":{"material":"wb_sunny","glyph":"☀"},"sunrise":{"material":"wb_twilight","glyph":"🌅"},"sunset":{"material":"wb_twilight","glyph":"🌅"},"swim":{"material":"pool","glyph":"🏊"},"tablet":{"material":"tablet","glyph":"▯"},"tag":{"material":"sell","glyph":"🏷"},"takeout":{"material":"fastfood","glyph":"🍔"},"takeoutbag-and-cup-and-straw":{"material":"fastfood","glyph":"🍔"},"target":{"material":"track_changes","glyph":"◎"},"taxi":{"material":"local_taxi","glyph":"🚕"},"tennis":{"material":"sports_tennis","glyph":"🎾"},"terminal":{"material":"terminal","glyph":">_"},"text-book-closed":{"material":"auto_stories","glyph":"📖"},"thermometer":{"material":"thermostat","glyph":"🌡"},"thermometer-sun":{"material":"wb_twilight","glyph":"🌅"},"timer":{"material":"timer","glyph":"⏱"},"train":{"material":"train","glyph":"🚊"},"trash":{"material":"delete","glyph":"🗑"},"tray-full":{"material":"inbox","glyph":"📥"},"tree":{"material":"park","glyph":"🌲"},"trophy":{"material":"emoji_events","glyph":"🏆"},"tv":{"material":"tv","glyph":"📺"},"umbrella":{"material":"umbrella","glyph":"☂"},"undo":{"material":"undo","glyph":"↺"},"unlock":{"material":"lock_open","glyph":"🔓"},"upload":{"material":"upload","glyph":"↑"},"verified":{"material":"verified","glyph":"✦"},"video":{"material":"videocam","glyph":"📹"},"walk":{"material":"directions_walk","glyph":"🚶"},"wallet":{"material":"account_balance_wallet","glyph":"👛"},"wand":{"material":"auto_fix_high","glyph":"✨"},"warning":{"material":"warning","glyph":"⚠"},"watch":{"material":"watch","glyph":"⌚"},"water-waves":{"material":"waves","glyph":"〰"},"waves":{"material":"waves","glyph":"〰"},"wifi":{"material":"wifi","glyph":"◔"},"wind":{"material":"air","glyph":"〰"},"wineglass":{"material":"wine_bar","glyph":"🍷"},"xmark":{"material":"close","glyph":"✕"},"xmark-circle":{"material":"cancel","glyph":"✕"},"yen":{"material":"currency_yen","glyph":"¥"},"yoga":{"material":"self_improvement","glyph":"🧘"}};
// --- END REGISTRIES ---

// ---------------------------------------------------------------------------
// Canonical v2 runtime (matches BackendProxy/src/engine/runtime/* 1-for-1)
// ---------------------------------------------------------------------------

const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
const ISO_DATE_RE = /^\d{4}-\d{2}-\d{2}(?:[T ]\d{2}:\d{2}(?::\d{2}(?:\.\d+)?)?(?:Z|[+-]\d{2}:\d{2})?)?$/;
const PLACEHOLDER_RE = /\{([a-zA-Z][a-zA-Z0-9_]{0,31})\}/g;
const MAX_UNDO = 20;

export function cloneValue(value) {
  if (Array.isArray(value)) {
    return value.map((item) =>
      typeof item === "object" && item !== null ? Object.assign({}, item) : item
    );
  }
  return value;
}

export function initialState(spec) {
  const values = {};
  const decls = (spec && Array.isArray(spec.state)) ? spec.state : [];
  for (let i = 0; i < decls.length; i++) {
    const decl = decls[i];
    if (decl && typeof decl.key === "string") {
      values[decl.key] = cloneValue(decl.initial);
    }
  }
  return { values, undo: [] };
}

export function reconcileState(spec, rawState) {
  const base = initialState(spec);
  if (!rawState || typeof rawState !== "object") return base;
  const srcValues = (rawState.values && typeof rawState.values === "object") ? rawState.values : null;
  if (srcValues) {
    const decls = (spec && Array.isArray(spec.state)) ? spec.state : [];
    for (let i = 0; i < decls.length; i++) {
      const decl = decls[i];
      if (!decl || typeof decl.key !== "string") continue;
      if (!Object.prototype.hasOwnProperty.call(srcValues, decl.key)) continue;
      const candidate = srcValues[decl.key];
      if (isValueCompatible(decl, candidate)) {
        base.values[decl.key] = cloneValue(candidate);
      }
    }
  }
  if (Array.isArray(rawState.undo)) {
    base.undo = rawState.undo
      .filter((u) => u && typeof u.key === "string" && Object.prototype.hasOwnProperty.call(base.values, u.key))
      .slice(-MAX_UNDO)
      .map((u) => ({ key: u.key, previous: cloneValue(u.previous) }));
  }
  return base;
}

function isValueCompatible(decl, value) {
  switch (decl.type) {
    case "number": return typeof value === "number" && Number.isFinite(value);
    case "text": return typeof value === "string";
    case "flag": return typeof value === "boolean";
    case "choice": return typeof value === "string" && Array.isArray(decl.options) && decl.options.indexOf(value) !== -1;
    case "date": return value === null || typeof value === "string";
    case "list": return Array.isArray(value) && value.every((x) => typeof x === "string");
    case "series": return Array.isArray(value) && value.every((x) => typeof x === "number" && Number.isFinite(x));
    case "checklist": return isChecklist(value);
    default: return false;
  }
}

export function formatRuntimeNumber(n) {
  if (!Number.isFinite(n)) return "0";
  if (Number.isInteger(n)) return String(n);
  const rounded = Math.round(n * 100) / 100;
  return Number.isInteger(rounded)
    ? String(rounded)
    : rounded.toFixed(2).replace(/0+$/, "").replace(/\.$/, "");
}

function asNumber(v) {
  return typeof v === "number" && Number.isFinite(v) ? v : null;
}

function asBoolean(v) {
  return typeof v === "boolean" ? v : null;
}

function isChecklist(v) {
  return (
    Array.isArray(v) &&
    v.every((item) => typeof item === "object" && item !== null && "label" in item && "done" in item)
  );
}

function isNonEmpty(v) {
  if (v === null || v === undefined) return false;
  if (typeof v === "string") return v.length > 0;
  if (Array.isArray(v)) return v.length > 0;
  return true;
}

function valueToString(v) {
  if (v === null || v === undefined) return "";
  if (typeof v === "number") return formatRuntimeNumber(v);
  if (typeof v === "boolean") return v ? "true" : "false";
  if (typeof v === "string") return v;
  if (isChecklist(v)) return `${v.filter((i) => i.done).length}/${v.length}`;
  if (Array.isArray(v)) {
    return v.map((x) => (typeof x === "number" ? formatRuntimeNumber(x) : String(x))).join(", ");
  }
  return String(v);
}

const DATE_ONLY_RE = /^(\d{4})-(\d{2})-(\d{2})$/;

function parseLocalCalendarDayMs(raw) {
  if (typeof raw !== "string") return null;
  const trimmed = raw.trim();
  const dateOnly = DATE_ONLY_RE.exec(trimmed);
  if (dateOnly) {
    return Date.UTC(Number(dateOnly[1]), Number(dateOnly[2]) - 1, Number(dateOnly[3]));
  }
  const ms = Date.parse(trimmed);
  if (!Number.isFinite(ms)) return null;
  const d = new Date(ms);
  return Date.UTC(d.getFullYear(), d.getMonth(), d.getDate());
}

export function evaluateExpr(expr, scope, now) {
  const evalNow = now instanceof Date ? now : new Date();
  if (expr === null || expr === undefined) return null;
  if (typeof expr === "number" || typeof expr === "string" || typeof expr === "boolean") {
    return expr;
  }
  if (typeof expr !== "object") return null;
  if (Object.prototype.hasOwnProperty.call(expr, "ref")) {
    return scope && scope[expr.ref] !== undefined ? scope[expr.ref] : null;
  }

  const op = expr.op;
  const args = Array.isArray(expr.args) ? expr.args : [];
  if (op === "if") {
    if (args.length !== 3) return null;
    const cond = evaluateExpr(args[0], scope, evalNow);
    return cond === true
      ? evaluateExpr(args[1], scope, evalNow)
      : evaluateExpr(args[2], scope, evalNow);
  }

  const vals = args.map((a) => evaluateExpr(a, scope, evalNow));

  switch (op) {
    case "add": {
      let sum = 0;
      for (let i = 0; i < vals.length; i++) {
        const n = asNumber(vals[i]);
        if (n === null) return null;
        sum += n;
      }
      return sum;
    }
    case "sub": {
      const a = asNumber(vals[0]);
      const b = asNumber(vals[1]);
      return a !== null && b !== null ? a - b : null;
    }
    case "mul": {
      let prod = 1;
      for (let i = 0; i < vals.length; i++) {
        const n = asNumber(vals[i]);
        if (n === null) return null;
        prod *= n;
      }
      return prod;
    }
    case "div": {
      const a = asNumber(vals[0]);
      const b = asNumber(vals[1]);
      if (a === null || b === null) return null;
      return b === 0 ? 0 : a / b;
    }
    case "min": {
      const nums = vals.map(asNumber);
      if (nums.some((n) => n === null)) return null;
      return Math.min.apply(null, nums);
    }
    case "max": {
      const nums = vals.map(asNumber);
      if (nums.some((n) => n === null)) return null;
      return Math.max.apply(null, nums);
    }
    case "abs": {
      const n = asNumber(vals[0]);
      if (n === null) return null;
      const out = Math.abs(n);
      return Object.is(out, -0) ? 0 : out;
    }
    case "round": {
      const n = asNumber(vals[0]);
      if (n === null) return null;
      const rawDec = vals.length >= 2 ? asNumber(vals[1]) : 0;
      const decimals = rawDec !== null ? rawDec : 0;
      const factor = Math.pow(10, Math.max(0, Math.min(6, Math.trunc(decimals))));
      const out = Math.round(n * factor) / factor;
      return Object.is(out, -0) ? 0 : out;
    }
    case "concat":
      return vals.map(valueToString).join("");
    case "plural": {
      const n = asNumber(vals[0]);
      if (n === null) return valueToString(vals[2] !== undefined ? vals[2] : "");
      const singular = valueToString(vals[1]);
      const plural = valueToString(vals[2]);
      if (n === 0 && vals.length >= 4 && vals[3] !== null && vals[3] !== undefined) {
        return valueToString(vals[3]);
      }
      return Math.abs(n) === 1 ? singular : plural;
    }
    case "coalesce":
      for (let i = 0; i < vals.length; i++) {
        if (isNonEmpty(vals[i])) return vals[i];
      }
      return null;
    case "length": {
      const v = vals[0];
      if (typeof v === "string" || Array.isArray(v)) return v.length;
      return 0;
    }
    case "countDone": {
      const v = vals[0];
      if (!isChecklist(v)) return 0;
      return v.filter((i) => i.done).length;
    }
    case "eq":
      return vals[0] === vals[1];
    case "gte": {
      const a = asNumber(vals[0]);
      const b = asNumber(vals[1]);
      return a !== null && b !== null ? a >= b : false;
    }
    case "lte": {
      const a = asNumber(vals[0]);
      const b = asNumber(vals[1]);
      return a !== null && b !== null ? a <= b : false;
    }
    case "and": {
      const bools = vals.map(asBoolean);
      if (bools.some((b) => b === null)) return false;
      return bools.every(Boolean);
    }
    case "or": {
      const bools = vals.map(asBoolean);
      if (bools.some((b) => b === null)) return false;
      return bools.some(Boolean);
    }
    case "not":
      return vals[0] !== true;
    case "exists":
      return isNonEmpty(vals[0]);
    case "daysUntil": {
      if (typeof vals[0] !== "string") return null;
      const targetDay = parseLocalCalendarDayMs(vals[0]);
      if (targetDay === null) return null;
      const nowDay = Date.UTC(evalNow.getFullYear(), evalNow.getMonth(), evalNow.getDate());
      const out = Math.round((targetDay - nowDay) / 86_400_000);
      return Object.is(out, -0) ? 0 : out;
    }
    default:
      return null;
  }
}

function collectRefs(expr, out) {
  if (!expr || typeof expr !== "object") return;
  if (Object.prototype.hasOwnProperty.call(expr, "ref") && typeof expr.ref === "string") {
    out.add(expr.ref);
    return;
  }
  const args = Array.isArray(expr.args) ? expr.args : [];
  for (let i = 0; i < args.length; i++) collectRefs(args[i], out);
}

export function evaluateDerived(spec, values, now) {
  const evalNow = now instanceof Date ? now : new Date();
  const decls = (spec && Array.isArray(spec.derived)) ? spec.derived : [];
  if (decls.length === 0) return {};

  const byKey = new Map();
  for (let i = 0; i < decls.length; i++) {
    if (decls[i] && typeof decls[i].key === "string") {
      byKey.set(decls[i].key, decls[i].expr);
    }
  }
  const scope = Object.assign({}, values || {});
  const derived = {};
  const visiting = new Set();
  const visited = new Set();

  function visit(key) {
    if (visited.has(key) || visiting.has(key)) return;
    if (!byKey.has(key)) return;
    const expr = byKey.get(key);
    visiting.add(key);
    const refs = new Set();
    collectRefs(expr, refs);
    refs.forEach((r) => {
      if (byKey.has(r)) visit(r);
    });
    visiting.delete(key);
    visited.add(key);
    const val = evaluateExpr(expr, scope, evalNow);
    derived[key] = val;
    scope[key] = val;
  }

  for (let i = 0; i < decls.length; i++) {
    if (decls[i] && typeof decls[i].key === "string") visit(decls[i].key);
  }
  return derived;
}

function formatDateValue(raw) {
  const ms = Date.parse(raw);
  if (!Number.isFinite(ms)) return raw;
  const d = new Date(ms);
  return `${MONTHS[d.getUTCMonth()]} ${d.getUTCDate()}`;
}

export function formatValueForDisplay(value, declaredType) {
  if (value === undefined || value === null) return "—";
  if (typeof value === "number") return formatRuntimeNumber(value);
  if (typeof value === "boolean") return value ? "On" : "Off";
  if (typeof value === "string") {
    if (declaredType === "date" || ISO_DATE_RE.test(value)) {
      return formatDateValue(value);
    }
    return value;
  }
  if (isChecklist(value)) {
    const done = value.filter((i) => i.done).length;
    return `${done}/${value.length}`;
  }
  if (Array.isArray(value)) {
    return value
      .map((x) => (typeof x === "number" ? formatRuntimeNumber(x) : String(x)))
      .join(", ");
  }
  return String(value);
}

export function interpolate(text, values, derived, stateTypes) {
  if (text === undefined || text === null) return "";
  const vals = values || {};
  const der = derived || {};
  const types = stateTypes || {};
  return String(text).replace(PLACEHOLDER_RE, (full, key) => {
    const inDerived = Object.prototype.hasOwnProperty.call(der, key);
    const inValues = Object.prototype.hasOwnProperty.call(vals, key);
    if (!inDerived && !inValues) return full;
    const raw = inDerived ? der[key] : vals[key];
    return formatValueForDisplay(raw, types[key]);
  });
}

function pushUndoEntry(undoList, entry) {
  const undo = (undoList || []).concat([entry]);
  if (undo.length > MAX_UNDO) undo.splice(0, undo.length - MAX_UNDO);
  return undo;
}

function applyLeafToValues(spec, declByKey, values, action) {
  switch (action.type) {
    case "increment": {
      const decl = declByKey.get(action.key);
      if (!decl || decl.type !== "number") return { nextValues: values, changed: [] };
      const cur = values[action.key];
      const base = typeof cur === "number" && Number.isFinite(cur) ? cur : decl.initial;
      let next = base + action.step;
      if (action.wrap && decl.min !== undefined && decl.max !== undefined) {
        if (next > decl.max) next = decl.min;
        else if (next < decl.min) next = decl.max;
      } else {
        if (decl.min !== undefined && next < decl.min) next = decl.min;
        if (decl.max !== undefined && next > decl.max) next = decl.max;
      }
      if (next === base) return { nextValues: values, changed: [] };
      return {
        nextValues: Object.assign({}, values, { [action.key]: next }),
        changed: [{ key: action.key, previous: cloneValue(base) }]
      };
    }

    case "toggleItem": {
      const decl = declByKey.get(action.key);
      if (!decl || decl.type !== "checklist") return { nextValues: values, changed: [] };
      const cur = values[action.key];
      if (!Array.isArray(cur) || action.index < 0 || action.index >= cur.length) {
        return { nextValues: values, changed: [] };
      }
      const nextList = cur.map((item, i) =>
        i === action.index ? Object.assign({}, item, { done: !item.done }) : Object.assign({}, item)
      );
      return {
        nextValues: Object.assign({}, values, { [action.key]: nextList }),
        changed: [{ key: action.key, previous: cloneValue(cur) }]
      };
    }

    case "toggleFlag": {
      const decl = declByKey.get(action.key);
      if (!decl || decl.type !== "flag") return { nextValues: values, changed: [] };
      const cur = values[action.key];
      const base = typeof cur === "boolean" ? cur : decl.initial;
      return {
        nextValues: Object.assign({}, values, { [action.key]: !base }),
        changed: [{ key: action.key, previous: cloneValue(base) }]
      };
    }

    case "cycle": {
      const decl = declByKey.get(action.key);
      if (!decl || decl.type !== "choice" || !Array.isArray(decl.options) || decl.options.length === 0) {
        return { nextValues: values, changed: [] };
      }
      const cur = values[action.key];
      const curStr = typeof cur === "string" ? cur : decl.initial;
      const idx = decl.options.indexOf(curStr);
      const next = decl.options[(idx + 1) % decl.options.length];
      if (next === curStr) return { nextValues: values, changed: [] };
      return {
        nextValues: Object.assign({}, values, { [action.key]: next }),
        changed: [{ key: action.key, previous: cloneValue(curStr) }]
      };
    }

    case "set": {
      const decl = declByKey.get(action.key);
      if (!decl) return { nextValues: values, changed: [] };
      const cur = values[action.key] !== undefined ? values[action.key] : decl.initial;
      let target;
      if (decl.type === "choice") {
        if (typeof action.value !== "string" || !Array.isArray(decl.options) || decl.options.indexOf(action.value) === -1) {
          return { nextValues: values, changed: [] };
        }
        target = action.value;
      } else if (decl.type === "number") {
        if (typeof action.value !== "number" || !Number.isFinite(action.value)) {
          return { nextValues: values, changed: [] };
        }
        let n = action.value;
        if (decl.min !== undefined && n < decl.min) n = decl.min;
        if (decl.max !== undefined && n > decl.max) n = decl.max;
        target = n;
      } else if (decl.type === "text") {
        if (typeof action.value !== "string") return { nextValues: values, changed: [] };
        target = action.value;
      } else if (decl.type === "flag") {
        if (typeof action.value !== "boolean") return { nextValues: values, changed: [] };
        target = action.value;
      } else {
        return { nextValues: values, changed: [] };
      }
      if (cur === target) return { nextValues: values, changed: [] };
      return {
        nextValues: Object.assign({}, values, { [action.key]: target }),
        changed: [{ key: action.key, previous: cloneValue(cur) }]
      };
    }

    case "reset": {
      const decls = Array.isArray(spec.state) ? spec.state : [];
      const targets = Array.isArray(action.keys)
        ? action.keys.map((k) => declByKey.get(k)).filter(Boolean)
        : decls.filter((d) => d && !d.from);
      const nextValues = Object.assign({}, values);
      const changed = [];
      for (let i = 0; i < targets.length; i++) {
        const decl = targets[i];
        const prev = values[decl.key] !== undefined ? values[decl.key] : decl.initial;
        const init = cloneValue(decl.initial);
        if (JSON.stringify(prev) !== JSON.stringify(init)) {
          changed.push({ key: decl.key, previous: cloneValue(prev) });
          nextValues[decl.key] = init;
        }
      }
      return changed.length > 0 ? { nextValues, changed } : { nextValues: values, changed: [] };
    }

    case "pushSeries": {
      const decl = declByKey.get(action.key);
      if (!decl || decl.type !== "series") return { nextValues: values, changed: [] };
      let numVal = null;
      if (typeof action.value === "number") {
        numVal = Number.isFinite(action.value) ? action.value : null;
      } else if (typeof action.value === "string") {
        const direct = values[action.value];
        if (typeof direct === "number" && Number.isFinite(direct)) {
          numVal = direct;
        } else {
          const der = evaluateDerived(spec, values);
          if (typeof der[action.value] === "number" && Number.isFinite(der[action.value])) {
            numVal = der[action.value];
          }
        }
      }
      if (numVal === null) return { nextValues: values, changed: [] };
      const cur = Array.isArray(values[action.key]) ? values[action.key] : (Array.isArray(decl.initial) ? decl.initial : []);
      const maxLen = Math.max(2, Math.min(60, Number(action.maxLength || 14)));
      const appended = cur.concat([numVal]);
      const trimmed = appended.length > maxLen ? appended.slice(appended.length - maxLen) : appended;
      return {
        nextValues: Object.assign({}, values, { [action.key]: trimmed }),
        changed: [{ key: action.key, previous: cloneValue(cur) }]
      };
    }

    default:
      return { nextValues: values, changed: [] };
  }
}

export function applyAction(spec, state, action) {
  if (!spec || !state || !action || typeof action !== "object") return state;
  const decls = Array.isArray(spec.state) ? spec.state : [];
  const declByKey = new Map();
  for (let i = 0; i < decls.length; i++) {
    if (decls[i] && typeof decls[i].key === "string") declByKey.set(decls[i].key, decls[i]);
  }
  const values = state.values || {};

  switch (action.type) {
    case "increment":
    case "toggleItem":
    case "toggleFlag":
    case "cycle":
    case "set":
    case "reset":
    case "pushSeries": {
      const res = applyLeafToValues(spec, declByKey, values, action);
      if (res.changed.length === 0) return state;
      const entry = res.changed.length === 1
        ? { key: res.changed[0].key, previous: res.changed[0].previous }
        : { batch: res.changed };
      return { values: res.nextValues, undo: pushUndoEntry(state.undo, entry) };
    }

    case "batch": {
      const steps = Array.isArray(action.actions) ? action.actions : [];
      let curValues = values;
      const firstByKey = new Map();
      for (let i = 0; i < steps.length; i++) {
        const res = applyLeafToValues(spec, declByKey, curValues, steps[i]);
        for (let j = 0; j < res.changed.length; j++) {
          const ch = res.changed[j];
          if (!firstByKey.has(ch.key)) firstByKey.set(ch.key, ch.previous);
        }
        curValues = res.nextValues;
      }
      if (firstByKey.size === 0) return state;
      const batchSnaps = [];
      firstByKey.forEach((previous, key) => batchSnaps.push({ key, previous }));
      const entry = batchSnaps.length === 1
        ? { key: batchSnaps[0].key, previous: batchSnaps[0].previous }
        : { batch: batchSnaps };
      return { values: curValues, undo: pushUndoEntry(state.undo, entry) };
    }

    case "undo": {
      const undo = state.undo || [];
      if (undo.length === 0) return state;
      const last = undo[undo.length - 1];
      const nextValues = Object.assign({}, values);
      if (Array.isArray(last.batch) && last.batch.length > 0) {
        for (let i = 0; i < last.batch.length; i++) {
          nextValues[last.batch[i].key] = cloneValue(last.batch[i].previous);
        }
      } else if (typeof last.key === "string") {
        nextValues[last.key] = cloneValue(last.previous);
      }
      return { values: nextValues, undo: undo.slice(0, -1) };
    }

    case "openURL":
    case "refresh":
    case "askAI":
    case "confirmWrite":
    default:
      return state;
  }
}

// ---------------------------------------------------------------------------
// DOM Rendering Helpers
// ---------------------------------------------------------------------------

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
  if (typeof c === "string" && /^#[0-9a-fA-F]{6}$/.test(c.trim())) return c.trim();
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

function hasMaterialFont() {
  try {
    return (
      typeof document !== "undefined" &&
      document.fonts &&
      typeof document.fonts.check === "function" &&
      document.fonts.check('16px "Material Symbols Rounded"')
    );
  } catch {
    return false;
  }
}

function renderIconContent(container, iconName, sizePx) {
  let resolvedName = iconName;
  if (typeof iconName === "string" && iconName.indexOf("sf:") === 0) {
    const sfRaw = iconName.slice(3).replace(/\./g, "-").replace(/-fill$/, "");
    resolvedName = ICONS[sfRaw] ? sfRaw : "sparkles";
  }
  const entry = (resolvedName && ICONS[resolvedName]) || ICONS.sparkles || { material: "auto_awesome", glyph: "✦" };
  if (hasMaterialFont()) {
    const mat = el("span", "wn-icon-mat", entry.material);
    mat.setAttribute("aria-hidden", "true");
    mat.style.fontSize = sizePx + "px";
    container.appendChild(mat);
  } else {
    container.textContent = entry.glyph || "✦";
  }
}

function formatRelativeDate(raw, style, fallback, now) {
  const evalNow = now instanceof Date ? now : new Date();
  if (!raw || typeof raw !== "string") return fallback || "Soon";
  const ms = Date.parse(raw);
  if (!Number.isFinite(ms)) return fallback || raw;
  if (style === "offset") {
    return formatDateValue(raw);
  }
  const diffMs = ms - evalNow.getTime();
  const absMs = Math.abs(diffMs);
  if (style === "timer") {
    const totalSec = Math.max(0, Math.round(absMs / 1000));
    const hrs = Math.floor(totalSec / 3600);
    const mins = Math.floor((totalSec % 3600) / 60);
    if (hrs >= 24) {
      const days = Math.round(absMs / 86_400_000);
      return diffMs >= 0 ? `in ${days}d` : `${days}d ago`;
    }
    return hrs > 0 ? `${hrs}h ${mins}m` : `${mins}m`;
  }
  const absDays = Math.round(absMs / 86_400_000);
  if (absDays >= 1) return diffMs >= 0 ? `${absDays}d left` : `${absDays}d ago`;
  const absHrs = Math.max(1, Math.round(absMs / 3_600_000));
  return diffMs >= 0 ? `${absHrs}h left` : `${absHrs}h ago`;
}

function hashSeed(str) {
  let h = 2166136261;
  const s = String(str || "awm");
  for (let i = 0; i < s.length; i++) {
    h ^= s.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return h >>> 0;
}

function buildQrSvg(size, seedText, colorCss) {
  const s = Math.min(220, Math.max(36, Number(size || 56)));
  const cells = 11;
  const step = s / cells;
  const sv = svgEl("svg", { width: s, height: s, viewBox: `0 0 ${s} ${s}` });
  const fill = colorCss || "#111827";
  let seed = hashSeed(seedText);

  const isFinder = (r, c) =>
    (r < 3 && c < 3) || (r < 3 && c >= cells - 3) || (r >= cells - 3 && c < 3);
  const finderOn = (r, c) => {
    const lr = r >= cells - 3 ? r - (cells - 3) : r;
    const lc = c >= cells - 3 ? c - (cells - 3) : c;
    return lr === 0 || lr === 2 || lc === 0 || lc === 2 || (lr === 1 && lc === 1);
  };

  for (let r = 0; r < cells; r++) {
    for (let c = 0; c < cells; c++) {
      let on = false;
      if (isFinder(r, c)) {
        on = finderOn(r, c);
      } else {
        seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
        on = (seed & 1) === 1;
      }
      if (on) {
        sv.appendChild(svgEl("rect", {
          x: (c * step + 0.4).toFixed(1),
          y: (r * step + 0.4).toFixed(1),
          width: (step - 0.8).toFixed(1),
          height: (step - 0.8).toFixed(1),
          rx: 0.9,
          fill
        }));
      }
    }
  }
  return sv;
}

function buildMapBox(label, width, height, cornerRadius) {
  const box = el("div", "wn-map");
  box.style.height = Math.min(180, Math.max(48, Number(height || 80))) + "px";
  if (width) box.style.width = Math.min(340, Math.max(60, Number(width))) + "px";
  if (cornerRadius !== undefined && cornerRadius !== null) {
    box.style.borderRadius = Math.min(40, Math.max(0, Number(cornerRadius))) + "px";
  }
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

function isSafeHttpsUrl(raw) {
  if (!raw || typeof raw !== "string") return false;
  try {
    const u = new URL(raw.trim());
    return u.protocol === "https:" && u.hostname.length > 0;
  } catch {
    return false;
  }
}

function applyCardTheme(card, spec, themeMap, surfaceOverride) {
  const style = (spec && spec.style) || {};
  const map = themeMap || {};
  const fallbackTheme = map.adaptive || map.cobalt || Object.values(map)[0] || {
    bg: "#1e293b", end: "#0f172a", fg: "#f8fafc", muted: "rgba(248,250,252,0.68)",
    accent: "#60a5fa", surface: "rgba(255,255,255,0.10)", border: "rgba(255,255,255,0.14)", label: "Adaptive"
  };

  let themeKey = style.theme || "adaptive";
  if (surfaceOverride === "dark" && (themeKey === "adaptive" || themeKey === "cream" || themeKey === "lime")) {
    themeKey = "obsidian";
  }
  const th = map[themeKey] || fallbackTheme;
  const endTh = style.gradientTo ? (map[style.gradientTo] || null) : null;

  const custom = (style.custom && typeof style.custom === "object") ? style.custom : {};
  const customStops = surfaceOverride === "dark" || !Array.isArray(custom.bgStops)
    ? null
    : custom.bgStops.map(parseHex).filter(Boolean);
  const customBg = surfaceOverride === "dark" ? null : (customStops && customStops.length >= 2 ? customStops[0] : parseHex(custom.bg));
  const customEnd = surfaceOverride === "dark" ? null : (customStops && customStops.length >= 2 ? customStops[customStops.length - 1] : parseHex(custom.bgEnd));
  const customInk = surfaceOverride === "dark" ? null : parseHex(custom.ink);
  const customAccent = surfaceOverride === "dark" ? null : parseHex(custom.accent);

  const bgStart = customBg ? customBg.hex : th.bg;
  const bgEnd = customEnd ? customEnd.hex : (endTh ? endTh.bg : (customBg ? customBg.hex : (th.end || th.bg)));
  const bgRgb = customBg || parseHex(th.bg);
  const isLightBg = surfaceOverride === "tinted"
    ? true
    : (surfaceOverride === "dark" ? false : (bgRgb ? relLuminance(bgRgb) > 0.45 : !!th.isLight));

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
  } else if (customInk) {
    fg = customInk.hex;
  }

  let bgCss;
  if (surfaceOverride === "tinted") {
    bgCss = "rgba(37,99,235,0.14)";
    fg = "#0f172a";
    muted = "rgba(15,23,42,0.65)";
    surface = "rgba(37,99,235,0.10)";
    border = "rgba(37,99,235,0.28)";
  } else if (customStops && customStops.length >= 2) {
    const angle = typeof custom.bgAngle === "number" && Number.isFinite(custom.bgAngle)
      ? `${custom.bgAngle}deg`
      : (style.gradientDirection === "vertical" ? "180deg" : (style.gradientDirection === "horizontal" ? "90deg" : "135deg"));
    bgCss = `linear-gradient(${angle}, ${customStops.map((s) => s.hex).join(", ")})`;
  } else if (style.gradientDirection === "radial") {
    bgCss = `radial-gradient(circle at 15% 15%, ${bgStart}, ${bgEnd})`;
  } else {
    const dir = typeof custom.bgAngle === "number" && Number.isFinite(custom.bgAngle)
      ? `${custom.bgAngle}deg`
      : (style.gradientDirection === "vertical"
        ? "180deg"
        : (style.gradientDirection === "horizontal" ? "90deg" : "135deg"));
    bgCss = `linear-gradient(${dir}, ${bgStart}, ${bgEnd})`;
  }

  const pat = style.pattern;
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

  const resolvedAccent = customAccent
    ? customAccent.hex
    : (style.accent
      ? clr(style.accent, th.accent, isLightBg)
      : (isLightBg ? "#1d4ed8" : th.accent));

  card.style.setProperty("--awm-fg", fg);
  card.style.setProperty("--awm-muted", muted);
  card.style.setProperty("--awm-accent", resolvedAccent);
  card.style.setProperty("--awm-surface", surface);
  card.style.setProperty("--awm-border", border);
  card.style.fontFamily = FONTS[style.font] || FONTS.system || "system-ui, sans-serif";
  card.style.color = fg;
  card.dataset.light = isLightBg ? "1" : "0";
  card.dataset.typescale = style.typeScale === "large" ? "large" : "normal";

  if (style.border === "bold") {
    card.style.boxShadow = `0 12px 28px rgba(0,0,0,0.18), inset 0 0 0 2px ${border}`;
  } else if (style.border === "glow") {
    card.style.boxShadow = `0 12px 28px rgba(0,0,0,0.22), inset 0 0 0 1.5px color-mix(in srgb, ${resolvedAccent} 45%, transparent)`;
  } else if (style.border === "inset") {
    card.style.boxShadow = `0 10px 24px rgba(0,0,0,0.14), inset 0 0 0 1px ${border}, inset 0 0 0 5px ${surface}`;
  } else if (style.border === "thin") {
    card.style.boxShadow = `0 10px 24px rgba(0,0,0,0.15), inset 0 0 0 1px ${border}`;
  } else {
    card.style.boxShadow = "0 12px 28px rgba(0,0,0,0.16)";
  }

  return { isLightBg, label: th.label || "Custom" };
}

// ---------------------------------------------------------------------------
// Widget Instance Factory (pure format: 2 renderer)
// ---------------------------------------------------------------------------

export function createWidgetInstance(options) {
  const {
    mount,
    themes,
    payload: initialPayload,
    family: initialFamily,
    maxHeight,
    maxSmallScale = 1.35,
    onRender,
    now: fixedNow
  } = options;

  const state = {
    payload: null,
    widgetState: { values: {}, undo: [] },
    derived: {},
    scope: {},
    stateTypes: {},
    declByKey: new Map(),
    family: initialFamily || "medium",
    isLightBg: false,
    armedConfirm: null,
    destroyed: false
  };

  let sizer = mount.querySelector ? mount.querySelector(".awm-sizer") : null;
  if (!sizer) {
    sizer = el("div", "awm-sizer");
    mount.innerHTML = "";
    mount.appendChild(sizer);
  }

  let currentFixedNow = fixedNow instanceof Date ? fixedNow : null;

  function c(colorKey, fb) { return clr(colorKey, fb, state.isLightBg); }
  function evalNow() { return currentFixedNow instanceof Date ? currentFixedNow : new Date(); }

  function readNumOperand(operand, fb) {
    if (typeof operand === "number" && Number.isFinite(operand)) return operand;
    return readNum(operand, fb);
  }

  function resolveText(raw) {
    return interpolate(raw, state.widgetState.values, state.derived, state.stateTypes);
  }

  function readVal(key) {
    if (!key) return undefined;
    if (Object.prototype.hasOwnProperty.call(state.derived, key)) return state.derived[key];
    return state.widgetState.values[key];
  }

  function readNum(key, fb) {
    const v = readVal(key);
    if (typeof v === "number" && Number.isFinite(v)) return v;
    if (typeof v === "boolean") return v ? 1 : 0;
    if (typeof v === "string") {
      const n = Number(v.trim());
      if (Number.isFinite(n)) return n;
    }
    return fb;
  }

  function readSeries(key, fb) {
    const v = readVal(key);
    if (Array.isArray(v)) {
      if (isChecklist(v)) return v.map((item) => (item.done ? 1 : 0));
      return v.map((x) => {
        const n = Number(x);
        return Number.isFinite(n) ? n : 0;
      });
    }
    return fb;
  }

  function readList(key, fb) {
    const v = readVal(key);
    if (Array.isArray(v)) return v.map((x) => String(x));
    return fb;
  }

  function readChecklist(key) {
    const v = readVal(key);
    return isChecklist(v) ? v : [];
  }

  function readChoiceOptions(key) {
    const decl = state.declByKey.get(key);
    return (decl && decl.type === "choice" && Array.isArray(decl.options)) ? decl.options : [];
  }

  function readCoord(operand) {
    if (typeof operand === "number" && Number.isFinite(operand)) return operand;
    if (operand && typeof operand === "object" && typeof operand.ref === "string") {
      return readNum(operand.ref, 0);
    }
    return 0;
  }

  function dispatchAction(action, confirmKey) {
    if (!action || !state.payload || !state.payload.spec) return;
    if (action.type === "confirmWrite") {
      if (state.armedConfirm === confirmKey) {
        state.armedConfirm = null;
        render();
      } else {
        state.armedConfirm = confirmKey;
        render();
      }
      return;
    }
    state.armedConfirm = null;
    if (action.type === "openURL") {
      const target = resolveText(action.url || "");
      if (isSafeHttpsUrl(target) && typeof window !== "undefined" && typeof window.open === "function") {
        window.open(target, "_blank", "noopener,noreferrer");
      }
      return;
    }
    const next = applyAction(state.payload.spec, state.widgetState, action);
    if (next !== state.widgetState) {
      state.widgetState = next;
      render();
    }
  }

  function stopAndDispatch(ev, action, confirmKey) {
    if (ev && typeof ev.preventDefault === "function") ev.preventDefault();
    if (ev && typeof ev.stopPropagation === "function") ev.stopPropagation();
    dispatchAction(action, confirmKey);
  }

  function renderNode(node, depth, pathPrefix) {
    if (!node || typeof node !== "object" || depth > 12) {
      return document.createDocumentFragment();
    }
    if (Array.isArray(node.showIn) && node.showIn.length > 0 && node.showIn.indexOf(state.family) === -1) {
      return document.createDocumentFragment();
    }

    const t = node.type;

    if (t === "when") {
      const cond = evaluateExpr(node.condition, state.scope, evalNow());
      const branch = cond === true ? node.show : node.otherwise;
      return branch ? renderNode(branch, depth + 1, pathPrefix + ".w") : document.createDocumentFragment();
    }

    if (t === "vStack" || t === "hStack" || t === "zStack" || t === "grid") {
      const box = el("div", "wn-" + t);
      if (t !== "zStack") {
        const rawGap = node.spacing !== undefined && node.spacing !== null ? Number(node.spacing) : 6;
        const gap = Math.min(24, Math.max(0, state.family === "small" ? Math.min(rawGap, 5) : rawGap));
        box.style.gap = gap + "px";
      }
      if (t === "vStack") {
        box.style.alignItems = node.align === "center" ? "center" : (node.align === "trailing" ? "flex-end" : "stretch");
      } else if (t === "hStack") {
        box.style.alignItems = "center";
      } else if (t === "grid") {
        const cols = Math.min(4, Math.max(1, Number(node.columns || 2)));
        box.style.gridTemplateColumns = `repeat(${cols}, minmax(0, 1fr))`;
      } else if (t === "zStack") {
        const anchorMap = {
          topLeading: "start start", top: "start center", topTrailing: "start end",
          leading: "center start", center: "center center", trailing: "center end",
          bottomLeading: "end start", bottom: "end center", bottomTrailing: "end end"
        };
        if (node.anchor && anchorMap[node.anchor]) {
          box.style.placeItems = anchorMap[node.anchor];
        } else if (node.align === "leading") {
          box.style.placeItems = "center start";
        } else if (node.align === "trailing") {
          box.style.placeItems = "center end";
        }
      }
      if (node.surface) {
        const surfCol = c(node.surface);
        box.className = box.className + " wn-surface";
        box.style.background = `color-mix(in srgb, ${surfCol} ${state.isLightBg ? 12 : 16}%, transparent)`;
        box.style.borderColor = `color-mix(in srgb, ${surfCol} ${state.isLightBg ? 24 : 28}%, transparent)`;
      }
      if (node.background) {
        const bg1 = c(node.background);
        const bg2 = node.backgroundEnd ? c(node.backgroundEnd) : null;
        const alpha = typeof node.backgroundOpacity === "number" ? Math.round(Math.max(0, Math.min(1, node.backgroundOpacity)) * 100) : 100;
        const col1 = alpha < 100 ? `color-mix(in srgb, ${bg1} ${alpha}%, transparent)` : bg1;
        const col2 = bg2 ? (alpha < 100 ? `color-mix(in srgb, ${bg2} ${alpha}%, transparent)` : bg2) : null;
        box.style.background = col2 ? `linear-gradient(135deg, ${col1}, ${col2})` : col1;
        if (node.cornerRadius === undefined) box.style.borderRadius = "12px";
        if (node.padding === undefined) box.style.padding = "9px";
      }
      if (typeof node.padding === "number") box.style.padding = node.padding + "px";
      if (typeof node.cornerRadius === "number") box.style.borderRadius = node.cornerRadius + "px";
      if (node.borderColor || typeof node.borderWidth === "number") {
        const bw = typeof node.borderWidth === "number" ? node.borderWidth : 1;
        const bc = node.borderColor ? c(node.borderColor) : "var(--awm-border)";
        box.style.border = `${bw}px solid ${bc}`;
      }
      if (typeof node.opacity === "number") box.style.opacity = String(node.opacity);
      if (typeof node.offsetX === "number" || typeof node.offsetY === "number") {
        box.style.transform = `translate(${Number(node.offsetX || 0)}px, ${Number(node.offsetY || 0)}px)`;
      }
      if (node.action) {
        box.style.cursor = "pointer";
        box.setAttribute("role", "button");
        box.setAttribute("tabindex", "0");
        box.addEventListener("click", (ev) => stopAndDispatch(ev, node.action, pathPrefix + ".boxact"));
      }
      const kids = Array.isArray(node.children) ? node.children : [];
      for (let i = 0; i < kids.length; i++) {
        box.appendChild(renderNode(kids[i], depth + 1, `${pathPrefix}.${i}`));
      }
      return box;
    }

    if (t === "spacer") return el("div", "wn-spacer");
    if (t === "divider") {
      const dv = el("div", "wn-divider");
      if (node.color) dv.style.background = c(node.color);
      if (typeof node.opacity === "number") dv.style.opacity = String(node.opacity);
      return dv;
    }

    if (t === "shape") {
      const sh = el("div", "wn-shape");
      const kind = node.kind || "roundedRect";
      const w = node.width ? Number(node.width) : (kind === "circle" || kind === "ring" ? (node.height ? Number(node.height) : 36) : null);
      const h = node.height ? Number(node.height) : (w || 28);
      if (w) sh.style.width = w + "px";
      else sh.style.width = "100%";
      sh.style.height = h + "px";
      sh.style.flexShrink = "0";
      if (kind === "circle" || kind === "ring" || kind === "ellipse") sh.style.borderRadius = "9999px";
      else if (kind === "capsule") sh.style.borderRadius = "999px";
      else if (kind === "roundedRect") sh.style.borderRadius = (node.cornerRadius !== undefined ? Number(node.cornerRadius) : 10) + "px";
      else sh.style.borderRadius = "0px";
      if (kind !== "ring" && node.fill) {
        const f1 = c(node.fill);
        if (node.fillEnd) {
          const f2 = c(node.fillEnd);
          const dir = node.gradientDirection === "vertical" ? "180deg" : (node.gradientDirection === "horizontal" ? "90deg" : "135deg");
          sh.style.background = node.gradientDirection === "radial"
            ? `radial-gradient(circle, ${f1}, ${f2})`
            : `linear-gradient(${dir}, ${f1}, ${f2})`;
        } else {
          sh.style.background = f1;
        }
      }
      if (node.stroke || kind === "ring") {
        const sw = Number(node.strokeWidth || (kind === "ring" ? 3 : 1.5));
        const sc = c(node.stroke || node.fill || "accent");
        sh.style.border = `${sw}px solid ${sc}`;
      }
      if (typeof node.opacity === "number") sh.style.opacity = String(node.opacity);
      if (typeof node.offsetX === "number" || typeof node.offsetY === "number") {
        sh.style.transform = `translate(${Number(node.offsetX || 0)}px, ${Number(node.offsetY || 0)}px)`;
      }
      return sh;
    }

    if (t === "path") {
      const vb = Array.isArray(node.viewBox) && node.viewBox.length === 2 ? node.viewBox : [100, 100];
      const sv = svgEl("svg", {
        viewBox: `0 0 ${Number(vb[0])} ${Number(vb[1])}`,
        preserveAspectRatio: "none"
      });
      sv.style.display = "block";
      sv.style.width = node.width ? Number(node.width) + "px" : "100%";
      sv.style.height = node.height ? Number(node.height) + "px" : "48px";
      if (typeof node.opacity === "number") sv.style.opacity = String(node.opacity);
      if (typeof node.offsetX === "number" || typeof node.offsetY === "number") {
        sv.style.transform = `translate(${Number(node.offsetX || 0)}px, ${Number(node.offsetY || 0)}px)`;
      }
      let fillAttr = "none";
      if (node.fill) {
        const f1 = c(node.fill);
        if (node.fillEnd) {
          const f2 = c(node.fillEnd);
          const gid = "awm-pg-" + hashSeed(pathPrefix + String(node.d || "")).toString(36);
          const defs = svgEl("defs", {});
          const dir = node.gradientDirection || "vertical";
          const lg = svgEl("linearGradient", {
            id: gid,
            x1: "0%", y1: "0%",
            x2: dir === "horizontal" || dir === "diagonal" ? "100%" : "0%",
            y2: dir === "horizontal" ? "0%" : "100%"
          });
          lg.appendChild(svgEl("stop", { offset: "0%", "stop-color": f1 }));
          lg.appendChild(svgEl("stop", { offset: "100%", "stop-color": f2 }));
          defs.appendChild(lg);
          sv.appendChild(defs);
          fillAttr = `url(#${gid})`;
        } else {
          fillAttr = f1;
        }
      }
      const pAttrs = { d: String(node.d || ""), fill: fillAttr };
      if (node.stroke) {
        pAttrs.stroke = c(node.stroke);
        pAttrs["stroke-width"] = String(node.strokeWidth || 1.5);
        pAttrs["stroke-linecap"] = "round";
        pAttrs["stroke-linejoin"] = "round";
      }
      sv.appendChild(svgEl("path", pAttrs));
      return sv;
    }

    if (t === "text") {
      const style = node.style || "body";
      const tx = el("div", "wn-text wn-t-" + style, resolveText(node.content || ""));
      if (node.color) tx.style.color = c(node.color);
      if (typeof node.size === "number") tx.style.fontSize = node.size + "px";
      if (node.weight) {
        const wMap = { regular: "400", medium: "500", semibold: "600", bold: "700", heavy: "800", black: "900" };
        if (wMap[node.weight]) tx.style.fontWeight = wMap[node.weight];
      }
      if (node.align) {
        tx.style.textAlign = node.align === "center" ? "center" : (node.align === "trailing" ? "right" : "left");
      }
      if (typeof node.uppercase === "boolean") {
        tx.style.textTransform = node.uppercase ? "uppercase" : "none";
      }
      if (node.font && FONTS[node.font]) tx.style.fontFamily = FONTS[node.font];
      if (typeof node.opacity === "number") tx.style.opacity = String(node.opacity);
      if (typeof node.offsetX === "number" || typeof node.offsetY === "number") {
        tx.style.transform = `translate(${Number(node.offsetX || 0)}px, ${Number(node.offsetY || 0)}px)`;
      }
      if (node.maxLines) {
        tx.style.display = "-webkit-box";
        tx.style.webkitLineClamp = String(node.maxLines);
        tx.style.webkitBoxOrient = "vertical";
        tx.style.overflow = "hidden";
      }
      return tx;
    }

    if (t === "badge") {
      const b = el("span", "wn-badge", resolveText(node.label || ""));
      if (node.color) {
        const col = c(node.color);
        b.style.background = `color-mix(in srgb, ${col} ${state.isLightBg ? 15 : 22}%, transparent)`;
        b.style.color = col;
      }
      return b;
    }

    if (t === "deltaBadge") {
      const num = readNum(node.value, 0);
      const sfx = node.suffix || "";
      const pos = num >= 0;
      const dc = pos ? c(node.positiveColor || "green") : c(node.negativeColor || "coral");
      const db = el("span", "wn-badge", (pos ? "↗ +" : "↘ ") + formatRuntimeNumber(num) + sfx);
      db.style.background = `color-mix(in srgb, ${dc} ${state.isLightBg ? 15 : 22}%, transparent)`;
      db.style.color = dc;
      return db;
    }

    if (t === "icon") {
      const sz = Math.min(48, Math.max(10, Number(node.size || 15)));
      const ic = el("span", "wn-icon" + (node.chip ? " chip" : ""));
      ic.style.fontSize = sz + "px";
      renderIconContent(ic, node.name, sz);
      const col = c(node.color || "accent");
      if (node.chip) {
        const pad = state.family === "small" ? 8 : 11;
        ic.style.width = (sz + pad) + "px";
        ic.style.height = (sz + pad) + "px";
        ic.style.background = `color-mix(in srgb, ${col} ${state.isLightBg ? 15 : 22}%, transparent)`;
      }
      ic.style.color = col;
      return ic;
    }

    if (t === "image") {
      const url = resolveText(node.url || "");
      const w = node.width ? Math.min(340, Math.max(16, Number(node.width))) : null;
      const h = node.height ? Math.min(300, Math.max(16, Number(node.height))) : 64;
      const makeFallback = () => {
        const ph = el("div", "wn-placeholder");
        if (w) ph.style.width = w + "px";
        ph.style.height = h + "px";
        ph.style.borderRadius = node.circular ? "999px" : ((node.cornerRadius !== undefined ? Number(node.cornerRadius) : 11) + "px");
        renderIconContent(ph, node.fallbackIcon || "photo", 18);
        return ph;
      };
      if (!isSafeHttpsUrl(url)) return makeFallback();
      const img = el("img", "wn-img" + (node.fit === "fit" ? " fit" : ""));
      img.setAttribute("src", url);
      img.setAttribute("alt", "");
      img.setAttribute("loading", "lazy");
      if (w) img.style.width = w + "px";
      img.style.height = h + "px";
      img.style.borderRadius = node.circular ? "999px" : ((node.cornerRadius !== undefined ? Number(node.cornerRadius) : 10) + "px");
      img.addEventListener("error", () => {
        if (img.parentNode) img.parentNode.replaceChild(makeFallback(), img);
      });
      return img;
    }

    if (t === "qrCode") {
      const qr = el("div", "wn-qr");
      const sz = Math.min(
        state.family === "small" ? 68 : (state.family === "medium" ? 78 : 120),
        Math.max(36, Number(node.size || (state.family === "large" ? 88 : 56)))
      );
      const qrCol = node.color ? c(node.color, "#111827") : "#111827";
      qr.appendChild(buildQrSvg(sz, resolveText(node.content || ""), qrCol));
      return qr;
    }

    if (t === "mapSnapshot") {
      const lat = readCoord(node.latitude);
      const lon = readCoord(node.longitude);
      const lbl = node.label ? resolveText(node.label) : `${lat.toFixed(2)}, ${lon.toFixed(2)}`;
      return buildMapBox(lbl, node.width, node.height, node.cornerRadius);
    }

    if (t === "bulletList") {
      const ul = el("div", "wn-bullets");
      const fallback = Array.isArray(node.fallback) ? node.fallback : [];
      const items = readList(node.items, fallback);
      const listToShow = items.length > 0 ? items : fallback;
      const lim = Math.min(listToShow.length, state.family === "small" ? 2 : 5);
      for (let bi = 0; bi < lim; bi++) {
        const br = el("div", "wn-bullet-row");
        br.appendChild(el("span", "wn-dot"));
        br.appendChild(el("span", "wn-bullet-tx", resolveText(listToShow[bi])));
        ul.appendChild(br);
      }
      return ul;
    }

    if (t === "dotMatrix") {
      const dotsCount = Math.min(20, Math.max(1, Math.round(Number(node.dots || 10))));
      const val = readNum(node.value, 0);
      const goal = Math.max(0.0001, readNumOperand(node.goal, dotsCount));
      const filled = Math.min(dotsCount, Math.max(0, Math.round((val / goal) * dotsCount)));
      const dm = el("div", "wn-dots-row");
      const col = c(node.color || "accent");
      for (let di = 0; di < dotsCount; di++) {
        const d = el("span", "wn-dm-cell");
        if (di < filled) d.style.background = col;
        dm.appendChild(d);
      }
      return dm;
    }

    if (t === "progressBar") {
      const pv = readNum(node.value, 0);
      const pg = Math.max(0.0001, readNumOperand(node.goal, 100));
      const pct = Math.max(0, Math.min(100, (pv / pg) * 100));
      const wrap = el("div", "wn-pbar-wrap");
      if (node.label) {
        const top = el("div", "wn-pbar-top");
        top.appendChild(el("span", "", resolveText(node.label)));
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
      const rv = readNum(node.value, 0);
      const rg = Math.max(0.0001, readNumOperand(node.goal, 100));
      const rpct = Math.max(0, Math.min(1, rv / rg));
      const rsz = Number(node._heroSize || (state.family === "small" ? 56 : (state.family === "large" ? 110 : 68)));
      const stroke = state.family === "large" ? 9 : (rsz >= 78 ? 7 : 6);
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
      if (node.unit) center.appendChild(el("div", "wn-ring-unit", resolveText(node.unit)));
      rw.appendChild(center);
      return rw;
    }

    if (t === "activityRings") {
      const asz = Math.min(120, Math.max(42, Number(node._heroSize || node.size || (state.family === "large" ? 84 : 64))));
      const aw = el("div", "wn-ring-wrap");
      aw.style.width = asz + "px";
      aw.style.height = asz + "px";
      const asv = svgEl("svg", { width: asz, height: asz, viewBox: "0 0 64 64" });
      const rings = Array.isArray(node.rings) ? node.rings : [];
      const radii = [27, 20, 13];
      for (let ri = 0; ri < Math.min(3, rings.length); ri++) {
        const rSpec = rings[ri];
        const rv2 = readNum(rSpec.value, 0);
        const rg2 = Math.max(0.0001, readNumOperand(rSpec.goal, 100));
        const rp2 = Math.max(0.04, Math.min(1, rv2 / rg2));
        const rc = 2 * Math.PI * radii[ri];
        asv.appendChild(svgEl("circle", { cx: 32, cy: 32, r: radii[ri], fill: "none", stroke: "var(--awm-surface)", "stroke-width": 5 }));
        asv.appendChild(svgEl("circle", {
          cx: 32, cy: 32, r: radii[ri], fill: "none", stroke: c(rSpec.color || "accent"),
          "stroke-width": 5, "stroke-linecap": "round",
          "stroke-dasharray": rc, "stroke-dashoffset": rc * (1 - rp2),
          transform: "rotate(-90 32 32)"
        }));
      }
      aw.appendChild(asv);
      return aw;
    }

    if (t === "gauge") {
      const gv = readNum(node.value, 0);
      const gmin = Number(node.min !== undefined ? node.min : 0);
      const gmax = Math.max(gmin + 0.0001, Number(node.max !== undefined ? node.max : 100));
      const gpct = Math.max(0, Math.min(1, (gv - gmin) / (gmax - gmin)));
      const gcol = c(node.color || "accent");
      const unitStr = node.unit ? " " + resolveText(node.unit) : "";

      if (node.style === "linear") {
        const lw = el("div", "wn-gauge-linear");
        const top = el("div", "wn-gauge-top");
        top.appendChild(el("span", "", node.label ? resolveText(node.label) : ""));
        top.appendChild(el("span", "wn-gauge-val", formatRuntimeNumber(gv) + unitStr));
        lw.appendChild(top);
        const tr = el("div", "wn-pbar");
        const fl = el("div", "wn-pbar-fill");
        fl.style.width = (gpct * 100) + "%";
        fl.style.background = gcol;
        tr.appendChild(fl);
        lw.appendChild(tr);
        return lw;
      }

      const gsz = state.family === "small" ? 58 : (state.family === "large" ? 110 : 66);
      const gstroke = state.family === "large" ? 9 : 6;
      const grad = (gsz - gstroke) / 2;
      const gcirc = 2 * Math.PI * grad;
      const arcLen = gcirc * 0.75;
      const gw = el("div", "wn-gauge-arc");
      gw.style.width = gsz + "px";
      gw.style.height = gsz + "px";
      const gsv = svgEl("svg", { width: gsz, height: gsz, viewBox: `0 0 ${gsz} ${gsz}` });
      gsv.appendChild(svgEl("circle", {
        cx: gsz / 2, cy: gsz / 2, r: grad, fill: "none", stroke: "var(--awm-surface)",
        "stroke-width": gstroke, "stroke-linecap": "round",
        "stroke-dasharray": `${arcLen} ${gcirc}`,
        transform: `rotate(135 ${gsz / 2} ${gsz / 2})`
      }));
      gsv.appendChild(svgEl("circle", {
        cx: gsz / 2, cy: gsz / 2, r: grad, fill: "none", stroke: gcol,
        "stroke-width": gstroke, "stroke-linecap": "round",
        "stroke-dasharray": `${arcLen * gpct} ${gcirc}`,
        transform: `rotate(135 ${gsz / 2} ${gsz / 2})`
      }));
      gw.appendChild(gsv);
      const gc = el("div", "wn-ring-center");
      gc.appendChild(el("div", "wn-ring-lbl", formatRuntimeNumber(gv)));
      if (node.unit || node.label) {
        gc.appendChild(el("div", "wn-ring-unit", resolveText(node.unit || node.label)));
      }
      gw.appendChild(gc);
      return gw;
    }

    if (t === "barChart") {
      const vals = readSeries(node.values, [4, 7, 5, 9, 6, 8]);
      const labels = node.labels ? readList(node.labels, []) : [];
      const maxBars = Math.min(vals.length || 1, Number(node.maxBars || (state.family === "small" ? 5 : 8)));
      const sliceVals = vals.slice(-maxBars);
      const sliceLabels = labels.slice(-maxBars);
      const bmax = Math.max.apply(null, sliceVals.concat([1]));
      const bc = el("div", "wn-bars");
      bc.style.height = (state.family === "large" ? 104 : (sliceLabels.length ? 48 : 36)) + "px";
      for (let bci = 0; bci < sliceVals.length; bci++) {
        const col = el("div", "wn-bar-col");
        const bar = el("div", "wn-bar");
        bar.style.height = Math.max(10, Math.round((sliceVals[bci] / bmax) * 100)) + "%";
        const bCol = (Array.isArray(node.barColors) && node.barColors[bci])
          ? c(node.barColors[bci])
          : ((bci === sliceVals.length - 1 && node.highlightColor) ? c(node.highlightColor) : c(node.color || "accent"));
        bar.style.background = (bci === sliceVals.length - 1) ? bCol : `color-mix(in srgb, ${bCol} 62%, transparent)`;
        col.appendChild(bar);
        if (sliceLabels[bci]) col.appendChild(el("span", "wn-bar-lbl", sliceLabels[bci]));
        bc.appendChild(col);
      }
      return bc;
    }

    if (t === "sparkline") {
      const svs = readSeries(node.values, [3, 5, 4, 7, 6, 9, 8]);
      const smin = Math.min.apply(null, svs);
      const smax = Math.max.apply(null, svs);
      const span = Math.max(0.01, smax - smin);
      const w = 160;
      const h = Math.min(96, Math.max(24, Number(node.height || (state.family === "large" ? 72 : 40))));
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

    if (t === "heatmap") {
      const hm = el("div", "wn-dots");
      const reqCols = Math.min(14, Math.max(3, Number(node.columns || 7)));
      const hvals = readSeries(node.values, [0, 1, 2, 3, 1, 2, 0]);
      const isShort = state.family !== "large";
      const hcols = (isShort && hvals.length >= 20 && reqCols <= 7) ? 14 : reqCols;
      hm.style.gridTemplateColumns = `repeat(${hcols}, 1fr)`;
      const hmax = Math.max(1, Number(node.maxIntensity || Math.max.apply(null, hvals.concat([1]))));
      const count = Math.min(hcols * 6, hvals.length);
      for (let hi = 0; hi < count; hi++) {
        const hc = el("span", "wn-dm-cell");
        if (hvals[hi] > 0) {
          hc.style.background = c(node.color || "accent");
          hc.style.opacity = Math.max(0.18, Math.min(1, hvals[hi] / hmax)).toFixed(2);
        }
        hm.appendChild(hc);
      }
      return hm;
    }

    if (t === "stackedBar") {
      const sbw = el("div", "wn-pbar-wrap");
      const stb = el("div", "wn-pbar");
      stb.style.height = Math.min(20, Math.max(6, Number(node.height || 10))) + "px";
      stb.style.display = "flex";
      const segs = Array.isArray(node.segments) ? node.segments : [];
      const stot = segs.reduce((a, sg) => a + Math.max(0, readNum(sg.value, 0)), 0) || 1;
      for (let sti = 0; sti < segs.length; sti++) {
        const sItem = segs[sti];
        const svv = Math.max(0, readNum(sItem.value, 0));
        const seg = el("div", "");
        seg.style.width = ((svv / stot) * 100) + "%";
        seg.style.background = c(sItem.color || "accent");
        seg.style.height = "100%";
        stb.appendChild(seg);
      }
      sbw.appendChild(stb);
      if (node.legend && segs.length && state.family !== "small") {
        const leg = el("div", "wn-legend");
        segs.forEach((sg) => {
          const item = el("span", "wn-legend-item");
          const dot = el("span", "wn-legend-dot");
          dot.style.background = c(sg.color || "accent");
          item.appendChild(dot);
          item.appendChild(el("span", "", `${sg.label || ""} ${formatRuntimeNumber(readNum(sg.value, 0))}`.trim()));
          leg.appendChild(item);
        });
        sbw.appendChild(leg);
      }
      return sbw;
    }

    if (t === "weekStrip") {
      const ws = el("div", "wn-week");
      const days = ["M", "T", "W", "T", "F", "S", "S"];
      const now = evalNow();
      const active = Math.min(6, Math.max(0, (now.getDay() + 6) % 7));
      const hiDays = node.highlightedDays ? new Set(readSeries(node.highlightedDays, [])) : new Set();
      const accentCol = c(node.color || "accent");
      const activeInk = state.isLightBg ? "#fff" : "#0f172a";
      const monday = new Date(now);
      monday.setDate(now.getDate() - active);
      for (let wi = 0; wi < 7; wi++) {
        const d = new Date(monday);
        d.setDate(monday.getDate() + wi);
        const wd = el("div", "wn-wday" + (wi === active ? " active" : ""), days[wi]);
        if (wi === active) {
          wd.style.background = accentCol;
          wd.style.color = activeInk;
        } else if (hiDays.has(d.getDate())) {
          wd.style.background = `color-mix(in srgb, ${accentCol} 26%, transparent)`;
        }
        ws.appendChild(wd);
      }
      return ws;
    }

    if (t === "miniCalendar") {
      const now = evalNow();
      const hiDays = node.highlightedDays ? new Set(readSeries(node.highlightedDays, [])) : new Set();
      const accentCol = c(node.color || "accent");
      const activeInk = state.isLightBg ? "#fff" : "#0f172a";

      if (state.family === "small") {
        const ws = el("div", "wn-week");
        const days = ["S", "M", "T", "W", "T", "F", "S"];
        const start = new Date(now);
        start.setDate(now.getDate() - now.getDay());
        for (let wi = 0; wi < 7; wi++) {
          const d = new Date(start);
          d.setDate(start.getDate() + wi);
          const isToday = d.toDateString() === now.toDateString();
          const marked = hiDays.has(d.getDate());
          const wd = el("div", "wn-wday" + (isToday ? " active" : ""), days[wi]);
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
      const titleEl = el("div", "wn-cal-title", `${MONTHS[now.getMonth()]} ${now.getFullYear()}`);
      titleEl.style.color = accentCol;
      wrap.appendChild(titleEl);

      const mc = el("div", "wn-cal");
      const syms = ["S", "M", "T", "W", "T", "F", "S"];
      if (state.family === "medium") {
        syms.forEach((s) => mc.appendChild(el("span", "wn-cal-h", s)));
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
      const raw = readVal(node.date);
      const text = formatRelativeDate(raw, node.style || "relative", node.fallback ? resolveText(node.fallback) : "", evalNow());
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
        ((tile, tileIdx) => {
          const sgc = el("button", "wn-score-cell");
          sgc.type = "button";
          if (tile.color) {
            const col = c(tile.color);
            sgc.style.background = `color-mix(in srgb, ${col} ${state.isLightBg ? 12 : 18}%, transparent)`;
            sgc.style.borderColor = `color-mix(in srgb, ${col} ${state.isLightBg ? 26 : 30}%, transparent)`;
          }
          const vEl = el("span", "wn-score-v", formatRuntimeNumber(readNum(tile.value, 0)));
          if (tile.color) vEl.style.color = c(tile.color);
          sgc.appendChild(vEl);
          sgc.appendChild(el("span", "wn-score-l", resolveText(tile.label || "")));
          sgc.addEventListener("click", (ev) => stopAndDispatch(ev, tile.action, `${pathPrefix}.s${tileIdx}`));
          sg.appendChild(sgc);
        })(tiles[sgi], sgi);
      }
      return sg;
    }

    if (t === "checklist") {
      if (state.family === "small") return document.createDocumentFragment();
      const ik = node.items;
      const cl = el("div", "wn-checklist");
      const list = readChecklist(ik);
      const clim = Math.min(list.length, state.family === "large" ? 6 : 4);
      for (let ci = 0; ci < clim; ci++) {
        ((idx, item) => {
          const row = el("button", "wn-check-row" + (item.done ? " done" : ""));
          row.type = "button";
          const chk = el("span", "wn-chk", item.done ? "✓" : "");
          if (item.done && node.checkedColor) {
            const cc = c(node.checkedColor);
            chk.style.background = cc;
            chk.style.borderColor = cc;
          }
          row.appendChild(chk);
          row.appendChild(el("span", "wn-chk-tx", resolveText(item.label || "Item")));
          row.addEventListener("click", (ev) => stopAndDispatch(ev, { type: "toggleItem", key: ik, index: idx }));
          cl.appendChild(row);
        })(ci, list[ci]);
      }
      return cl;
    }

    if (t === "stepper") {
      const ck = node.value;
      const sw = el("div", "wn-stepper-row");
      if (node.label) sw.appendChild(el("span", "wn-step-label", resolveText(node.label)));
      const st = el("div", "wn-stepper");
      const dec = el("button", "wn-step-btn", "−");
      dec.type = "button";
      const cur = readNum(ck, 0);
      const unit = node.unit ? resolveText(node.unit) : "";
      const lbl = el("span", "wn-step-val", formatRuntimeNumber(cur) + (unit ? " " + unit : ""));
      const inc = el("button", "wn-step-btn accent", "+");
      inc.type = "button";
      inc.style.background = c(node.color || "accent");
      inc.style.color = state.isLightBg ? "#fff" : "#0f172a";
      const step = Math.abs(Number(node.step || 1)) || 1;
      dec.addEventListener("click", (ev) => stopAndDispatch(ev, { type: "increment", key: ck, step: -step }));
      inc.addEventListener("click", (ev) => stopAndDispatch(ev, { type: "increment", key: ck, step: step }));
      st.appendChild(dec);
      st.appendChild(lbl);
      st.appendChild(inc);
      sw.appendChild(st);
      return sw;
    }

    if (t === "quickAddRow") {
      const qk = node.value;
      const qa = el("div", "wn-quickadd");
      const amts = Array.isArray(node.amounts) ? node.amounts : [1, 2, 5];
      const rawUnit = node.unit ? resolveText(node.unit).trim() : "";
      const isPrefix = rawUnit === "$" || rawUnit === "€" || rawUnit === "£" || rawUnit === "¥";
      for (let qi = 0; qi < Math.min(4, amts.length); qi++) {
        ((amt) => {
          const sign = amt >= 0 ? "+" : "−";
          const absStr = formatRuntimeNumber(Math.abs(amt));
          const qLabel = state.family === "small"
            ? (isPrefix ? `${sign}${rawUnit}${absStr}` : `${sign}${absStr}`)
            : (isPrefix ? `${sign}${rawUnit}${absStr}` : `${sign}${absStr}${rawUnit ? " " + rawUnit : ""}`);
          const qbtn = el("button", "wn-qbtn", qLabel);
          qbtn.type = "button";
          const col = c(node.color || "accent");
          qbtn.style.background = `color-mix(in srgb, ${col} ${state.isLightBg ? 14 : 20}%, transparent)`;
          qbtn.style.borderColor = `color-mix(in srgb, ${col} 35%, transparent)`;
          qbtn.addEventListener("click", (ev) => stopAndDispatch(ev, { type: "increment", key: qk, step: Number(amt) }));
          qa.appendChild(qbtn);
        })(amts[qi]);
      }
      return qa;
    }

    if (t === "actionButton") {
      const tone = node.tone || (node.action && node.action.type === "undo" ? "undoPill" : "primary");
      const confirmKey = `${pathPrefix}.ab`;
      const isArmed = node.action && node.action.type === "confirmWrite" && state.armedConfirm === confirmKey;
      let cls = "wn-btn";
      if (isArmed) cls += " confirm";
      else if (tone === "undoPill") cls += " undo";
      else if (tone === "subtle") cls += " subtle";
      else if (tone === "whitePill") cls += " whitePill";
      else cls += " prom";
      if (node._fullWidth) cls += " full";
      const labelText = isArmed ? "Confirm?" : resolveText(node.label || "Action");
      const btn = el("button", cls, labelText);
      btn.type = "button";
      if (!isArmed && tone === "primary") {
        btn.style.background = c(node.color || "accent");
        btn.style.color = state.isLightBg ? "#fff" : "#0f172a";
      } else if (!isArmed && tone === "whitePill" && node.color) {
        btn.style.color = c(node.color, "#0f172a");
      }
      btn.addEventListener("click", (ev) => stopAndDispatch(ev, node.action, confirmKey));
      return btn;
    }

    if (t === "toggleButton") {
      const tk = node.value;
      const isOn = readVal(tk) === true;
      const label = isOn
        ? resolveText(node.onLabel || node.label || "On")
        : resolveText(node.offLabel || node.label || "Off");
      const tb = el("button", "wn-btn prom");
      tb.type = "button";
      if (node.icon) {
        const ic = el("span", "wn-icon");
        ic.style.fontSize = "12px";
        renderIconContent(ic, node.icon, 12);
        tb.appendChild(ic);
      }
      tb.appendChild(el("span", "", label));
      tb.style.background = c(isOn ? (node.onColor || "green") : (node.offColor || "muted"));
      tb.style.color = state.isLightBg ? "#fff" : "#0f172a";
      tb.addEventListener("click", (ev) => stopAndDispatch(ev, { type: "toggleFlag", key: tk }));
      return tb;
    }

    if (t === "statePicker") {
      const spk = el("div", "wn-quickadd");
      const sopts = readChoiceOptions(node.value);
      const curS = readVal(node.value);
      for (let spi = 0; spi < Math.min(6, sopts.length); spi++) {
        ((o) => {
          const sb = el("button", "wn-chip" + (o === curS ? " active" : ""), String(o));
          sb.type = "button";
          if (o === curS) {
            sb.style.background = c(node.color || "accent");
            sb.style.color = state.isLightBg ? "#fff" : "#0f172a";
          }
          sb.addEventListener("click", (ev) => stopAndDispatch(ev, { type: "set", key: node.value, value: o }));
          spk.appendChild(sb);
        })(sopts[spi]);
      }
      return spk;
    }

    // Unknown future node types fail safely without crashing
    return document.createDocumentFragment();
  }

  function renderSecondaryHero(node, key) {
    if (!node || typeof node !== "object") return document.createDocumentFragment();
    if (node.type === "progressRing") {
      const heroSize = state.family === "small" ? 52 : (state.family === "medium" ? 82 : 92);
      return renderNode(Object.assign({}, node, { _heroSize: heroSize }), 1, key);
    }
    if (node.type === "activityRings") {
      const heroSize = state.family === "medium" ? Math.max(Number(node.size || 82), 82) : (node.size || (state.family === "small" ? 54 : 88));
      return renderNode(Object.assign({}, node, { _heroSize: heroSize }), 1, key);
    }
    return renderNode(node, 1, key);
  }

  function renderActionSlot(node, key) {
    if (!node || typeof node !== "object") return document.createDocumentFragment();
    if (node.type === "actionButton" && state.family === "small") {
      return renderNode(Object.assign({}, node, { _fullWidth: true }), 1, key);
    }
    return renderNode(node, 1, key);
  }

  function renderShellEl(layoutObj) {
    if (!layoutObj || typeof layoutObj !== "object") return null;
    const shell = layoutObj.shell || "stack";
    const slots = layoutObj.slots || {};
    const fam = state.family;
    const append = (parent, node, key) => { if (node) parent.appendChild(renderNode(node, 0, key)); };
    const spacer = () => el("div", "wn-spacer");

    if (shell === "stack") {
      const wrap = el("div", "wn-vStack");
      wrap.style.height = "100%";
      wrap.style.justifyContent = "space-between";
      append(wrap, slots.primary, "primary");
      return wrap;
    }

    const wrap = el("div", "wn-shell wn-shell-" + shell);

    if (shell === "heroMetric") {
      append(wrap, slots.header, "header");
      wrap.appendChild(spacer());
      if (fam === "medium" && slots.primary && slots.secondary) {
        const row = el("div", "wn-shell-row");
        append(row, slots.primary, "primary");
        row.appendChild(spacer());
        append(row, slots.secondary, "secondary");
        wrap.appendChild(row);
      } else {
        append(wrap, slots.primary, "primary");
        if (fam !== "small") append(wrap, slots.secondary, "secondary");
      }
      wrap.appendChild(spacer());
      if (slots.actions) wrap.appendChild(renderActionSlot(slots.actions, "actions"));
      if (fam !== "small") append(wrap, slots.footer, "footer");
      return wrap;
    }

    if (shell === "splitRing") {
      if (fam === "medium" && slots.secondary) {
        const sr = el("div", "wn-shell-row");
        sr.style.height = "100%";
        sr.style.gap = "16px";
        const left = el("div", "wn-vStack wn-shell-grow");
        left.style.height = "100%";
        left.style.justifyContent = "space-between";
        append(left, slots.header, "header");
        append(left, slots.primary, "primary");
        if (slots.actions) left.appendChild(renderActionSlot(slots.actions, "actions"));
        else if (slots.footer) append(left, slots.footer, "footer");
        sr.appendChild(left);
        sr.appendChild(renderSecondaryHero(slots.secondary, "secondary"));
        return sr;
      }
      append(wrap, slots.header, "header");
      wrap.appendChild(spacer());
      if (slots.primary && slots.secondary) {
        const sr = el("div", "wn-shell-row");
        const left = el("div", "wn-shell-grow");
        append(left, slots.primary, "primary");
        sr.appendChild(left);
        sr.appendChild(renderSecondaryHero(slots.secondary, "secondary"));
        wrap.appendChild(sr);
      } else if (slots.primary) {
        append(wrap, slots.primary, "primary");
      } else if (slots.secondary) {
        wrap.appendChild(renderSecondaryHero(slots.secondary, "secondary"));
      }
      wrap.appendChild(spacer());
      if (fam === "large") wrap.appendChild(el("div", "wn-divider"));
      if (slots.actions) wrap.appendChild(renderActionSlot(slots.actions, "actions"));
      if (fam === "large") append(wrap, slots.footer, "footer");
      return wrap;
    }

    if (shell === "chartCard") {
      append(wrap, slots.header, "header");
      if (fam === "medium" && slots.primary && slots.footer) {
        const cr = el("div", "wn-shell-row");
        append(cr, slots.primary, "primary");
        cr.appendChild(spacer());
        append(cr, slots.footer, "footer");
        wrap.appendChild(cr);
      } else {
        append(wrap, slots.primary, "primary");
      }
      if (fam === "large") wrap.appendChild(spacer());
      append(wrap, slots.secondary, "secondary");
      wrap.appendChild(spacer());
      if (slots.actions) wrap.appendChild(renderActionSlot(slots.actions, "actions"));
      if (fam === "large") append(wrap, slots.footer, "footer");
      return wrap;
    }

    if (shell === "checklistCard") {
      append(wrap, slots.header, "header");
      if (fam !== "small") append(wrap, slots.secondary, "secondary");
      append(wrap, slots.primary, "primary");
      wrap.appendChild(spacer());
      if (slots.actions) wrap.appendChild(renderActionSlot(slots.actions, "actions"));
      if (fam === "large") append(wrap, slots.footer, "footer");
      return wrap;
    }

    if (shell === "countdownHero") {
      append(wrap, slots.header, "header");
      wrap.appendChild(spacer());
      if (fam === "medium" && slots.primary && slots.secondary) {
        const cd = el("div", "wn-shell-row");
        append(cd, slots.primary, "primary");
        cd.appendChild(spacer());
        append(cd, slots.secondary, "secondary");
        wrap.appendChild(cd);
      } else {
        append(wrap, slots.primary, "primary");
        if (fam === "large") wrap.appendChild(el("div", "wn-divider"));
        if (fam !== "small") append(wrap, slots.secondary, "secondary");
      }
      wrap.appendChild(spacer());
      if (slots.actions) wrap.appendChild(renderActionSlot(slots.actions, "actions"));
      if (fam !== "small" || !slots.actions) append(wrap, slots.footer, "footer");
      return wrap;
    }

    append(wrap, slots.primary, "primary");
    return wrap;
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
    if (state.destroyed || !state.payload || !state.payload.spec) return;
    const spec = state.payload.spec;
    state.derived = evaluateDerived(spec, state.widgetState.values, evalNow());
    state.scope = Object.assign({}, state.widgetState.values, state.derived);

    const card = el("div", "awm-widget fam-" + state.family);
    const themeInfo = applyCardTheme(card, spec, themes, options.surface);
    state.isLightBg = themeInfo.isLightBg;

    const shellEl = renderShellEl(spec.layout);
    if (shellEl) {
      card.appendChild(shellEl);
    } else {
      card.appendChild(el("div", "wn-text wn-t-headline", spec.title || state.payload.title || "Custom Widget"));
    }

    sizer.innerHTML = "";
    sizer.appendChild(card);
    applyScale();
    if (typeof onRender === "function") {
      onRender({
        family: state.family,
        themeLabel: themeInfo.label,
        ref: REF_SIZES[state.family] || REF_SIZES.medium
      });
    }
  }

  function setPayload(p) {
    if (!p || !p.spec) return;
    const spec = p.spec;
    state.payload = p;
    state.stateTypes = {};
    state.declByKey = new Map();
    const decls = Array.isArray(spec.state) ? spec.state : [];
    for (let i = 0; i < decls.length; i++) {
      const decl = decls[i];
      if (decl && typeof decl.key === "string") {
        state.stateTypes[decl.key] = decl.type;
        state.declByKey.set(decl.key, decl);
      }
    }
    state.widgetState = reconcileState(spec, p.state);
    state.armedConfirm = null;
    if (!initialFamily) {
      state.family = (spec.family === "small" || spec.family === "large") ? spec.family : "medium";
    }
    render();
  }

  function setFamily(fam) {
    if (fam !== "small" && fam !== "medium" && fam !== "large") return;
    state.family = fam;
    render();
  }

  function setNow(nextNow) {
    currentFixedNow = nextNow instanceof Date && Number.isFinite(nextNow.getTime()) ? nextNow : null;
    render();
  }

  let ro = null;
  let rafId = 0;
  const hasRaf = typeof requestAnimationFrame === "function" && typeof cancelAnimationFrame === "function";
  const scheduleScale = () => {
    if (hasRaf) {
      if (rafId) cancelAnimationFrame(rafId);
      rafId = requestAnimationFrame(() => {
        rafId = 0;
        applyScale();
      });
    } else {
      applyScale();
    }
  };
  if (typeof ResizeObserver !== "undefined") {
    ro = new ResizeObserver(scheduleScale);
    ro.observe(mount);
  } else if (typeof window !== "undefined" && typeof window.addEventListener === "function") {
    window.addEventListener("resize", scheduleScale);
  }

  // Re-render once when Material Symbols Rounded finishes loading on web/standalone pages
  try {
    if (typeof document !== "undefined" && document.fonts && document.fonts.ready && !hasMaterialFont()) {
      document.fonts.ready.then(() => {
        if (!state.destroyed && hasMaterialFont()) render();
      }).catch(() => {});
    }
  } catch {
    // Ignore in environments without FontFaceSet support
  }

  if (initialPayload) setPayload(initialPayload);

  return {
    setPayload,
    setFamily,
    setNow,
    applyScale,
    getState() {
      return { values: Object.assign({}, state.widgetState.values), undo: state.widgetState.undo.slice() };
    },
    destroy() {
      state.destroyed = true;
      if (hasRaf && rafId) cancelAnimationFrame(rafId);
      if (ro) ro.disconnect();
      else if (typeof window !== "undefined" && typeof window.removeEventListener === "function") {
        window.removeEventListener("resize", scheduleScale);
      }
    }
  };
}
