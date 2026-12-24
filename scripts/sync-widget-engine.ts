// Syncs the canonical Widget Engine v2 JS renderer, registries, CSS, themes, and
// Cloudflare Worker preview bundle into both BackendProxy/ and website/.
// Usage: /opt/homebrew/bin/bun scripts/sync-widget-engine.ts

import fs from "node:fs";
import path from "node:path";
import { THEME_SWATCHES } from "../BackendProxy/src/themes";

const repoRoot = path.resolve(import.meta.dir, "..");
const fontsPath = path.join(repoRoot, "shared/fonts.json");
const iconsPath = path.join(repoRoot, "shared/icons.json");
const canonicalJsPath = path.join(repoRoot, "shared/widget-engine/widget-engine.js");
const canonicalCssPath = path.join(repoRoot, "shared/widget-engine/widget.css");

// Clean 1-char Unicode fallback glyphs for every Material Symbol in shared/icons.json.
// Used when Material Symbols Rounded webfont isn't loaded (e.g. CSP-sandboxed MCP iframes).
const MATERIAL_GLYPHS: Record<string, string> = {
  ac_unit: "❄",
  account_balance: "🏛",
  account_balance_wallet: "👛",
  add: "＋",
  air: "〰",
  alarm: "⏰",
  album: "💿",
  alt_route: "⑂",
  apartment: "🏢",
  apps: "⊞",
  archive: "📦",
  arrow_back: "←",
  arrow_downward: "↓",
  arrow_forward: "→",
  arrow_upward: "↑",
  article: "📄",
  assignment: "📋",
  attach_money: "$",
  auto_awesome: "✦",
  auto_fix_high: "✨",
  auto_stories: "📖",
  bar_chart: "📊",
  battery_charging_full: "🔋",
  battery_full: "🔋",
  bed: "🛏",
  bedtime: "🌙",
  bluetooth: "ᛒ",
  bolt: "⚡",
  book: "📕",
  bookmark: "🔖",
  bug_report: "🐜",
  cake: "🎂",
  calendar_today: "📅",
  call: "☎",
  cancel: "✕",
  card_giftcard: "🎟",
  celebration: "🎉",
  cell_tower: "📡",
  chat_bubble: "💬",
  check: "✓",
  check_circle: "✓",
  checklist: "☑",
  checkroom: "👕",
  circle: "○",
  close: "✕",
  cloud: "☁",
  code: "⟨/⟩",
  coffee: "☕",
  content_copy: "⧉",
  content_cut: "✂",
  credit_card: "💳",
  currency_bitcoin: "₿",
  currency_pound: "£",
  currency_yen: "¥",
  dark_mode: "🌙",
  database: "🗄",
  delete: "🗑",
  description: "📄",
  directions_bike: "🚲",
  directions_boat: "⛵",
  directions_bus: "🚌",
  directions_car: "🚗",
  directions_run: "🏃",
  directions_walk: "🚶",
  dns: "🖧",
  download: "↓",
  eco: "🌿",
  edit: "✎",
  electric_scooter: "🛴",
  email: "✉",
  emoji_events: "🏆",
  equalizer: "ılı",
  error: "!",
  euro: "€",
  ev_station: "⚡",
  event: "📅",
  explore: "🧭",
  family_restroom: "👪",
  fastfood: "🍔",
  favorite: "♥",
  fiber_manual_record: "●",
  filter_list: "☰",
  fitness_center: "🏋",
  flag: "⚑",
  flight: "✈",
  flight_land: "🛬",
  flight_takeoff: "🛫",
  foggy: "🌫",
  folder: "📁",
  footprint: "👣",
  format_list_bulleted: "☰",
  format_quote: "“",
  front_hand: "✋",
  graphic_eq: "〰",
  grid_view: "⊞",
  group: "👥",
  headphones: "🎧",
  help: "?",
  history: "↺",
  home: "🏠",
  hourglass_empty: "⏳",
  humidity_percentage: "💧",
  image: "🖼",
  inbox: "📥",
  info: "ℹ",
  inventory_2: "📦",
  key: "🔑",
  landscape: "⛰",
  laptop: "💻",
  layers: "◫",
  library_books: "📚",
  light: "☀",
  lightbulb: "💡",
  link: "🔗",
  local_cafe: "☕",
  local_fire_department: "🔥",
  local_gas_station: "⛽",
  local_parking: "P",
  local_taxi: "🚕",
  location_on: "📍",
  lock: "🔒",
  lock_open: "🔓",
  luggage: "🧳",
  map: "🗺",
  medication: "💊",
  memory: "▦",
  menu_book: "📖",
  mic: "🎙",
  military_tech: "🏅",
  monitor_heart: "💓",
  monitor_weight: "⚖",
  movie: "🎬",
  music_note: "♪",
  newspaper: "📰",
  north_east: "↗",
  notifications: "🔔",
  notifications_off: "🔕",
  nutrition: "🍎",
  paid: "$",
  park: "🌲",
  partly_cloudy_day: "⛅",
  pause: "❚❚",
  payments: "💵",
  percent: "%",
  person: "👤",
  pets: "🐾",
  phonelink_erase: "📵",
  photo_camera: "📷",
  pie_chart: "◔",
  play_arrow: "▶",
  pool: "🏊",
  psychology: "🧠",
  public: "🌐",
  pulmonology: "🫁",
  push_pin: "📌",
  qr_code_2: "▦",
  rainy: "🌧",
  receipt_long: "🧾",
  redeem: "🎁",
  refresh: "↻",
  remove: "−",
  repeat: "↻",
  restaurant: "🍴",
  rocket_launch: "🚀",
  route: "⑂",
  schedule: "🕐",
  school: "🎓",
  search: "⌕",
  security: "🛡",
  self_improvement: "🧘",
  sell: "🏷",
  send: "➤",
  sentiment_satisfied: "☺",
  settings: "⚙",
  share: "↗",
  shield: "🛡",
  shopping_bag: "🛍",
  shopping_cart: "🛒",
  show_chart: "📈",
  south_east: "↘",
  speed: "◴",
  sports_baseball: "⚾",
  sports_basketball: "🏀",
  sports_esports: "🎮",
  sports_football: "🏈",
  sports_golf: "⛳",
  sports_score: "🏁",
  sports_soccer: "⚽",
  sports_tennis: "🎾",
  square: "■",
  star: "★",
  stethoscope: "🩺",
  sticky_note_2: "📝",
  subway: "🚇",
  tablet: "▯",
  terminal: ">_",
  thermostat: "🌡",
  thunderstorm: "⛈",
  timer: "⏱",
  track_changes: "◎",
  train: "🚊",
  trending_down: "↘",
  trending_up: "↗",
  tv: "📺",
  umbrella: "☂",
  undo: "↺",
  upload: "↑",
  verified: "✦",
  videocam: "📹",
  view_carousel: "▤",
  view_list: "☰",
  view_module: "▦",
  visibility: "👁",
  visibility_off: "◌",
  volume_up: "🔊",
  warning: "⚠",
  watch: "⌚",
  water_drop: "💧",
  waves: "〰",
  waving_hand: "👋",
  wb_sunny: "☀",
  wb_twilight: "🌅",
  wifi: "◔",
  wine_bar: "🍷",
  work: "💼",
};

export function syncWidgetEngine() {
  const fontsRaw = JSON.parse(fs.readFileSync(fontsPath, "utf8")) as Record<string, { web: string }>;
  const iconsRaw = JSON.parse(fs.readFileSync(iconsPath, "utf8")) as Record<string, { sf: string; material: string }>;

  const fontEntries: Record<string, string> = {};
  for (const [key, val] of Object.entries(fontsRaw)) {
    fontEntries[key] = val.web;
  }

  const missingGlyphs = new Set<string>();
  const iconEntries: Record<string, { material: string; glyph: string }> = {};
  for (const [key, val] of Object.entries(iconsRaw)) {
    const glyph = MATERIAL_GLYPHS[val.material];
    if (!glyph) missingGlyphs.add(val.material);
    iconEntries[key] = {
      material: val.material,
      glyph: glyph || "✦",
    };
  }
  if (missingGlyphs.size > 0) {
    throw new Error(`Missing Unicode fallback glyph(s) for Material symbols: ${[...missingGlyphs].sort().join(", ")}`);
  }

  const beginMarker = "// --- BEGIN REGISTRIES ---";
  const endMarker = "// --- END REGISTRIES ---";
  const canonicalJsRaw = fs.readFileSync(canonicalJsPath, "utf8");
  const startIdx = canonicalJsRaw.indexOf(beginMarker);
  const endIdx = canonicalJsRaw.indexOf(endMarker);
  if (startIdx === -1 || endIdx === -1 || endIdx < startIdx) {
    throw new Error("Could not find BEGIN/END REGISTRIES markers in shared/widget-engine/widget-engine.js");
  }

  const registryBlock = [
    beginMarker,
    `export const FONTS = ${JSON.stringify(fontEntries, null, 2)};`,
    `export const ICONS = ${JSON.stringify(iconEntries)};`,
    endMarker,
  ].join("\n");

  const updatedCanonicalJs =
    canonicalJsRaw.slice(0, startIdx) + registryBlock + canonicalJsRaw.slice(endIdx + endMarker.length);
  fs.writeFileSync(canonicalJsPath, updatedCanonicalJs);

  const canonicalCss = fs.readFileSync(canonicalCssPath, "utf8");
  const jsBanner = "// AUTO-GENERATED from shared/widget-engine/widget-engine.js — do not edit directly.\n";
  const cssBanner = "/* AUTO-GENERATED from shared/widget-engine/widget.css — do not edit directly. */\n";

  fs.mkdirSync(path.join(repoRoot, "BackendProxy/preview-src"), { recursive: true });
  fs.mkdirSync(path.join(repoRoot, "website/src/lib"), { recursive: true });

  fs.writeFileSync(path.join(repoRoot, "BackendProxy/preview-src/widget-engine.js"), jsBanner + updatedCanonicalJs);
  fs.writeFileSync(path.join(repoRoot, "website/src/lib/widgetEngine.js"), jsBanner + updatedCanonicalJs);
  fs.writeFileSync(path.join(repoRoot, "BackendProxy/preview-src/widget.css"), cssBanner + canonicalCss);
  fs.writeFileSync(path.join(repoRoot, "website/src/lib/widgetEngine.css"), cssBanner + canonicalCss);
  fs.writeFileSync(
    path.join(repoRoot, "website/src/lib/widgetThemes.ts"),
    `// AUTO-GENERATED from BackendProxy/src/themes.ts — do not edit directly.\nexport const WIDGET_THEMES = ${JSON.stringify(THEME_SWATCHES, null, 2)} as const;\n`
  );

  const minify = Bun.spawnSync(["/opt/homebrew/bin/bun", path.join(repoRoot, "BackendProxy/scripts/minify-preview.ts")], {
    stdout: "inherit",
    stderr: "inherit",
  });
  if (minify.exitCode !== 0) {
    throw new Error("minify-preview.ts failed");
  }

  console.log(
    `Synced shared/widget-engine (${Object.keys(fontEntries).length} fonts, ${Object.keys(iconEntries).length} icons) -> BackendProxy/preview-src + website/src/lib + previewAssets.ts.`
  );
}

if (import.meta.main) {
  syncWidgetEngine();
}
