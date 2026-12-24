// Generates ../shared/icons.json from templates_seed.json, android SfSymbolMapper.kt, and curated extras.
// Run: /opt/homebrew/bin/bun scripts/build-icons.ts
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { resolve, dirname } from "node:path";

const root = resolve(import.meta.dir, "../..");
const outPath = resolve(root, "shared/icons.json");
const seedPath = resolve(root, "BackendProxy/scripts/templates_seed.json");
const mapperPath = resolve(root, "android/shared-kit/src/main/kotlin/app/aiwidgetmaker/sharedkit/assets/SfSymbolMapper.kt");

type IconEntry = { sf: string; material: string };

const ANDROID_KEY_TO_MATERIAL: Record<string, string> = {
  ARROW_CIRCLE_DOWN_RIGHT: "arrow_circle_down",
  CALENDAR_TODAY: "calendar_today",
  EVENT: "event",
  VERIFIED: "verified",
  HISTORY: "history",
  SCHEDULE: "schedule",
  FLAG: "flag",
  LOCATION_ON: "location_on",
  QR_CODE: "qr_code_2",
  HELP: "help",
  AUTO_AWESOME: "auto_awesome",
  SQUARE: "square",
  STAR: "star",
  TIMER: "timer",
  CHECKLIST: "checklist",
  CODE: "code",
  GRID_VIEW: "grid_view",
  DESCRIPTION: "description",
  ARTICLE: "article",
  VIEW_LIST: "view_list",
  STICKY_NOTE: "sticky_note_2",
  EDIT: "edit",
  FORMAT_QUOTE: "format_quote",
  LAYERS: "layers",
  APPS: "apps",
  VIEW_MODULE: "view_module",
  VIEW_CAROUSEL: "view_carousel",
  TERMINAL: "terminal",
  INBOX: "inbox",
  PAYMENTS: "payments",
  WORK: "work",
  BAR_CHART: "bar_chart",
  EQUALIZER: "equalizer",
  TRENDING_UP: "trending_up",
  PIE_CHART: "pie_chart",
  SHOW_CHART: "show_chart",
  PAID: "paid",
  EMAIL: "email",
  CARD_GIFTCARD: "card_giftcard",
  REDEEM: "redeem",
  SCHOOL: "school",
  SPEED: "speed",
  SHOPPING_CART: "shopping_cart",
  BED: "bed",
  BOLT: "bolt",
  MONITOR_HEART: "monitor_heart",
  PSYCHOLOGY: "psychology",
  WATER_DROP: "water_drop",
  FITNESS_CENTER: "fitness_center",
  SELF_IMPROVEMENT: "self_improvement",
  PICKLEBALL: "sports_tennis",
  DIRECTIONS_RUN: "directions_run",
  DIRECTIONS_WALK: "directions_walk",
  LOCAL_FIRE_DEPARTMENT: "local_fire_department",
  FAVORITE: "favorite",
  ECO: "eco",
  MEDICATION: "medication",
  SPORTS_SCORE: "sports_score",
  SHOPPING_BAG: "shopping_bag",
  CAKE: "cake",
  BOOK: "book",
  MENU_BOOK: "menu_book",
  LIBRARY_BOOKS: "library_books",
  RESTAURANT: "restaurant",
  COFFEE: "coffee",
  HOME: "home",
  CELEBRATION: "celebration",
  PETS: "pets",
  CONTENT_CUT: "content_cut",
  LUGGAGE: "luggage",
  FASTFOOD: "fastfood",
  AUTO_STORIES: "auto_stories",
  SENTIMENT_SATISFIED: "sentiment_satisfied",
  FAMILY_RESTROOM: "family_restroom",
  MOVIE: "movie",
  SPORTS_ESPORTS: "sports_esports",
  FRONT_HAND: "front_hand",
  PHONELINK_ERASE: "phonelink_erase",
  MIC: "mic",
  MUSIC_NOTE: "music_note",
  ALBUM: "album",
  SEND: "send",
  GROUP: "group",
  WAVING_HAND: "waving_hand",
  CALL: "call",
  WIFI: "wifi",
  FLIGHT: "flight",
  FLIGHT_TAKEOFF: "flight_takeoff",
  BUG_REPORT: "bug_report",
  DIRECTIONS_CAR: "directions_car",
  PUBLIC: "public",
  DARK_MODE: "dark_mode",
  BEDTIME: "bedtime",
  SHIELD: "shield",
  SECURITY: "security",
  AC_UNIT: "ac_unit",
  WB_SUNNY: "wb_sunny",
  WB_TWILIGHT: "wb_twilight",
  WAVES: "waves",
  AIR: "air",
  TROPHY: "emoji_events",
  PHOTO: "image",
  MAP: "map",
  CHECK_CIRCLE: "check_circle",
  CIRCLE: "circle",
  MINUS: "remove",
  PLUS: "add",
  REFRESH: "refresh",
};

function toSemanticName(sf: string): string {
  let s = sf.trim().toLowerCase();
  for (const suffix of [".circle.fill", ".square.fill", ".fill", ".circle", ".square"]) {
    if (s.endsWith(suffix)) {
      s = s.slice(0, -suffix.length);
      break;
    }
  }
  return s.replaceAll(".", "-").replace(/[^a-z0-9-]/g, "-").replace(/-+/g, "-").replace(/^-|-$/g, "");
}

// Parse SfSymbolMapper.kt for existing verified SF -> Material mappings
const sfToMaterial = new Map<string, string>();
try {
  const kt = readFileSync(mapperPath, "utf8");
  for (const m of kt.matchAll(/"([^"]+)"\s+to\s+AndroidIconKey\.([A-Z0-9_]+)/g)) {
    const [, sf, key] = m;
    const mat = ANDROID_KEY_TO_MATERIAL[key];
    if (mat) sfToMaterial.set(sf, mat);
  }
} catch {
  // Optional if android/ is absent
}

// Extract SF symbols used across all 142 templates
const seed = JSON.parse(readFileSync(seedPath, "utf8")) as { templates: Array<Record<string, unknown>> };
const templateSymbols = new Set<string>();
function walk(o: unknown): void {
  if (Array.isArray(o)) {
    for (const x of o) walk(x);
  } else if (o && typeof o === "object") {
    for (const [k, v] of Object.entries(o as Record<string, unknown>)) {
      if ((k === "sfSymbol" || k === "icon" || k === "fallbackSymbol") && typeof v === "string" && v.trim()) {
        templateSymbols.add(v.trim());
      } else {
        walk(v);
      }
    }
  }
}
for (const t of seed.templates) {
  const s = typeof t.spec === "object" && t.spec ? t.spec : JSON.parse(String(t.spec_json ?? "{}"));
  walk(s);
}

const icons = new Map<string, IconEntry>();

// Add all template symbols + mapper symbols
const allSourceSf = new Set<string>([...templateSymbols, ...sfToMaterial.keys()]);
for (const sf of [...allSourceSf].sort()) {
  const name = toSemanticName(sf);
  if (!name) continue;
  const material = sfToMaterial.get(sf) ?? "help";
  if (!icons.has(name)) {
    icons.set(name, { sf, material });
  }
}

// Curated canonical semantic names + extra icons (transit, weather, finance, fitness, UI, lifestyle)
const CURATED: Record<string, IconEntry> = {
  // Transit & mobility
  train: { sf: "tram.fill", material: "train" },
  subway: { sf: "tram.fill.tunnel", material: "subway" },
  bus: { sf: "bus.fill", material: "directions_bus" },
  car: { sf: "car.fill", material: "directions_car" },
  taxi: { sf: "car.side.fill", material: "local_taxi" },
  bike: { sf: "bicycle", material: "directions_bike" },
  scooter: { sf: "scooter", material: "electric_scooter" },
  walk: { sf: "figure.walk", material: "directions_walk" },
  run: { sf: "figure.run", material: "directions_run" },
  ferry: { sf: "ferry.fill", material: "directions_boat" },
  airplane: { sf: "airplane", material: "flight" },
  rocket: { sf: "paperplane.fill", material: "rocket_launch" },
  "airplane-takeoff": { sf: "airplane.departure", material: "flight_takeoff" },
  "airplane-landing": { sf: "airplane.arrival", material: "flight_land" },
  route: { sf: "point.topleft.down.curvedto.point.bottomright.up", material: "route" },
  compass: { sf: "safari.fill", material: "explore" },
  fuel: { sf: "fuelpump.fill", material: "local_gas_station" },
  parking: { sf: "parkingsign.circle.fill", material: "local_parking" },
  "ev-charger": { sf: "ev.charger.fill", material: "ev_station" },
  delay: { sf: "clock.badge.exclamationmark.fill", material: "schedule" },

  // Weather & nature
  drop: { sf: "drop.fill", material: "water_drop" },
  flame: { sf: "flame.fill", material: "local_fire_department" },
  bolt: { sf: "bolt.fill", material: "bolt" },
  leaf: { sf: "leaf.fill", material: "eco" },
  tree: { sf: "tree.fill", material: "park" },
  sun: { sf: "sun.max.fill", material: "wb_sunny" },
  sunrise: { sf: "sunrise.fill", material: "wb_twilight" },
  sunset: { sf: "sunset.fill", material: "wb_twilight" },
  moon: { sf: "moon.fill", material: "dark_mode" },
  "moon-stars": { sf: "moon.stars.fill", material: "bedtime" },
  cloud: { sf: "cloud.fill", material: "cloud" },
  "partly-cloudy": { sf: "cloud.sun.fill", material: "partly_cloudy_day" },
  rain: { sf: "cloud.rain.fill", material: "rainy" },
  storm: { sf: "cloud.bolt.rain.fill", material: "thunderstorm" },
  fog: { sf: "cloud.fog.fill", material: "foggy" },
  snow: { sf: "snowflake", material: "ac_unit" },
  wind: { sf: "wind", material: "air" },
  umbrella: { sf: "umbrella.fill", material: "umbrella" },
  thermometer: { sf: "thermometer.medium", material: "thermostat" },
  humidity: { sf: "humidity.fill", material: "humidity_percentage" },
  waves: { sf: "water.waves", material: "waves" },
  mountain: { sf: "mountain.2.fill", material: "landscape" },
  sparkles: { sf: "sparkles", material: "auto_awesome" },
  globe: { sf: "globe", material: "public" },

  // Time & calendar
  calendar: { sf: "calendar", material: "calendar_today" },
  "calendar-clock": { sf: "calendar.badge.clock", material: "event" },
  clock: { sf: "clock.fill", material: "schedule" },
  timer: { sf: "timer", material: "timer" },
  stopwatch: { sf: "stopwatch.fill", material: "timer" },
  alarm: { sf: "alarm.fill", material: "alarm" },
  hourglass: { sf: "hourglass", material: "hourglass_empty" },
  bell: { sf: "bell.fill", material: "notifications" },
  "bell-off": { sf: "bell.slash.fill", material: "notifications_off" },
  history: { sf: "clock.arrow.circlepath", material: "history" },
  repeat: { sf: "repeat", material: "repeat" },

  // Core UI & symbols
  star: { sf: "star.fill", material: "star" },
  heart: { sf: "heart.fill", material: "favorite" },
  "heart-pulse": { sf: "bolt.heart.fill", material: "monitor_heart" },
  check: { sf: "checkmark", material: "check" },
  "check-circle": { sf: "checkmark.circle.fill", material: "check_circle" },
  verified: { sf: "checkmark.seal.fill", material: "verified" },
  xmark: { sf: "xmark", material: "close" },
  "xmark-circle": { sf: "xmark.circle.fill", material: "cancel" },
  plus: { sf: "plus", material: "add" },
  minus: { sf: "minus", material: "remove" },
  refresh: { sf: "arrow.clockwise", material: "refresh" },
  gear: { sf: "gearshape.fill", material: "settings" },
  search: { sf: "magnifyingglass", material: "search" },
  filter: { sf: "line.3.horizontal.decrease.circle", material: "filter_list" },
  info: { sf: "info.circle.fill", material: "info" },
  warning: { sf: "exclamationmark.triangle.fill", material: "warning" },
  error: { sf: "exclamationmark.circle.fill", material: "error" },
  help: { sf: "questionmark.circle.fill", material: "help" },
  "arrow-up": { sf: "arrow.up", material: "arrow_upward" },
  "arrow-down": { sf: "arrow.down", material: "arrow_downward" },
  "arrow-right": { sf: "arrow.right", material: "arrow_forward" },
  "arrow-left": { sf: "arrow.left", material: "arrow_back" },
  "arrow-up-right": { sf: "arrow.up.right", material: "north_east" },
  "arrow-down-right": { sf: "arrow.down.right", material: "south_east" },
  circle: { sf: "circle", material: "circle" },
  dot: { sf: "circle.fill", material: "fiber_manual_record" },
  flag: { sf: "flag.fill", material: "flag" },
  bookmark: { sf: "bookmark.fill", material: "bookmark" },
  pin: { sf: "pin.fill", material: "push_pin" },
  map: { sf: "map.fill", material: "map" },
  location: { sf: "mappin.and.ellipse", material: "location_on" },
  eye: { sf: "eye.fill", material: "visibility" },
  "eye-off": { sf: "eye.slash.fill", material: "visibility_off" },
  trash: { sf: "trash.fill", material: "delete" },
  share: { sf: "square.and.arrow.up", material: "share" },
  download: { sf: "arrow.down.circle.fill", material: "download" },
  upload: { sf: "arrow.up.circle.fill", material: "upload" },
  copy: { sf: "doc.on.doc.fill", material: "content_copy" },
  undo: { sf: "arrow.uturn.backward", material: "undo" },

  // Productivity, work & docs
  briefcase: { sf: "briefcase.fill", material: "work" },
  folder: { sf: "folder.fill", material: "folder" },
  file: { sf: "doc.text.fill", material: "description" },
  note: { sf: "note.text", material: "sticky_note_2" },
  pencil: { sf: "pencil", material: "edit" },
  list: { sf: "list.bullet", material: "format_list_bulleted" },
  checklist: { sf: "checklist", material: "checklist" },
  clipboard: { sf: "doc.on.clipboard.fill", material: "assignment" },
  inbox: { sf: "tray.full.fill", material: "inbox" },
  archive: { sf: "archivebox.fill", material: "archive" },
  code: { sf: "chevron.left.forwardslash.chevron.right", material: "code" },
  terminal: { sf: "terminal.fill", material: "terminal" },
  bug: { sf: "ant.fill", material: "bug_report" },
  branch: { sf: "arrow.triangle.branch", material: "alt_route" },
  server: { sf: "server.rack", material: "dns" },
  database: { sf: "cylinder.split.1x2.fill", material: "database" },
  cpu: { sf: "cpu.fill", material: "memory" },
  wand: { sf: "wand.and.stars", material: "auto_fix_high" },
  quote: { sf: "quote.bubble.fill", material: "format_quote" },
  book: { sf: "book.fill", material: "menu_book" },
  books: { sf: "books.vertical.fill", material: "library_books" },
  newspaper: { sf: "newspaper.fill", material: "newspaper" },
  graduation: { sf: "graduationcap.fill", material: "school" },
  lightbulb: { sf: "lightbulb.fill", material: "lightbulb" },
  target: { sf: "target", material: "track_changes" },

  // Finance & commerce
  dollar: { sf: "dollarsign.circle.fill", material: "attach_money" },
  yen: { sf: "yensign.circle.fill", material: "currency_yen" },
  euro: { sf: "eurosign.circle.fill", material: "euro" },
  pound: { sf: "sterlingsign.circle.fill", material: "currency_pound" },
  banknote: { sf: "banknote.fill", material: "payments" },
  wallet: { sf: "wallet.bifold.fill", material: "account_balance_wallet" },
  "credit-card": { sf: "creditcard.fill", material: "credit_card" },
  bank: { sf: "building.columns.fill", material: "account_balance" },
  cart: { sf: "cart.fill", material: "shopping_cart" },
  bag: { sf: "bag.fill", material: "shopping_bag" },
  tag: { sf: "tag.fill", material: "sell" },
  gift: { sf: "gift.fill", material: "card_giftcard" },
  receipt: { sf: "receipt.fill", material: "receipt_long" },
  percent: { sf: "percent", material: "percent" },
  bitcoin: { sf: "bitcoinsign.circle.fill", material: "currency_bitcoin" },
  "chart-bar": { sf: "chart.bar.fill", material: "bar_chart" },
  "chart-line": { sf: "chart.xyaxis.line", material: "show_chart" },
  "chart-up": { sf: "chart.line.uptrend.xyaxis", material: "trending_up" },
  "chart-down": { sf: "chart.line.downtrend.xyaxis", material: "trending_down" },
  "chart-pie": { sf: "chart.pie.fill", material: "pie_chart" },
  speedometer: { sf: "speedometer", material: "speed" },

  // Fitness, health & mindfulness
  trophy: { sf: "trophy.fill", material: "emoji_events" },
  medal: { sf: "medal.fill", material: "military_tech" },
  dumbbell: { sf: "dumbbell.fill", material: "fitness_center" },
  soccer: { sf: "soccerball", material: "sports_soccer" },
  tennis: { sf: "tennisball.fill", material: "sports_tennis" },
  pickleball: { sf: "figure.pickleball", material: "sports_tennis" },
  basketball: { sf: "basketball.fill", material: "sports_basketball" },
  football: { sf: "football.fill", material: "sports_football" },
  baseball: { sf: "baseball.fill", material: "sports_baseball" },
  golf: { sf: "figure.golf", material: "sports_golf" },
  swim: { sf: "figure.pool.swim", material: "pool" },
  yoga: { sf: "figure.mind.and.body", material: "self_improvement" },
  footprints: { sf: "shoeprints.fill", material: "footprint" },
  bed: { sf: "bed.double.fill", material: "bed" },
  pill: { sf: "pills.fill", material: "medication" },
  stethoscope: { sf: "stethoscope", material: "stethoscope" },
  brain: { sf: "brain.head.profile", material: "psychology" },
  lungs: { sf: "lungs.fill", material: "pulmonology" },
  scale: { sf: "scalemass.fill", material: "monitor_weight" },

  // Food & home
  house: { sf: "house.fill", material: "home" },
  building: { sf: "building.2.fill", material: "apartment" },
  cup: { sf: "cup.and.saucer.fill", material: "coffee" },
  mug: { sf: "mug.fill", material: "local_cafe" },
  "fork-knife": { sf: "fork.knife", material: "restaurant" },
  takeout: { sf: "takeoutbag.and.cup.and.straw.fill", material: "fastfood" },
  wineglass: { sf: "wineglass.fill", material: "wine_bar" },
  cake: { sf: "birthday.cake.fill", material: "cake" },
  apple: { sf: "apple.logo", material: "nutrition" },
  carrot: { sf: "carrot.fill", material: "nutrition" },
  key: { sf: "key.fill", material: "key" },
  lock: { sf: "lock.fill", material: "lock" },
  unlock: { sf: "lock.open.fill", material: "lock_open" },
  shield: { sf: "shield.fill", material: "shield" },
  lamp: { sf: "lamp.desk.fill", material: "light" },
  "thermometer-sun": { sf: "sun.and.horizon.fill", material: "wb_twilight" },
  paw: { sf: "pawprint.fill", material: "pets" },
  party: { sf: "party.popper.fill", material: "celebration" },
  suitcase: { sf: "suitcase.fill", material: "luggage" },
  scissors: { sf: "scissors", material: "content_cut" },
  shirt: { sf: "tshirt.fill", material: "checkroom" },
  package: { sf: "shippingbox.fill", material: "inventory_2" },

  // People, media & tech
  person: { sf: "person.fill", material: "person" },
  people: { sf: "person.2.fill", material: "group" },
  family: { sf: "figure.and.child.holdinghands", material: "family_restroom" },
  smile: { sf: "face.smiling.fill", material: "sentiment_satisfied" },
  phone: { sf: "phone.fill", material: "call" },
  video: { sf: "video.fill", material: "videocam" },
  mail: { sf: "envelope.fill", material: "email" },
  message: { sf: "bubble.left.fill", material: "chat_bubble" },
  send: { sf: "paperplane.fill", material: "send" },
  music: { sf: "music.note", material: "music_note" },
  headphones: { sf: "headphones", material: "headphones" },
  speaker: { sf: "speaker.wave.2.fill", material: "volume_up" },
  mic: { sf: "mic.fill", material: "mic" },
  podcast: { sf: "waveform", material: "graphic_eq" },
  camera: { sf: "camera.fill", material: "photo_camera" },
  photo: { sf: "photo", material: "image" },
  film: { sf: "film.fill", material: "movie" },
  tv: { sf: "tv.fill", material: "tv" },
  play: { sf: "play.fill", material: "play_arrow" },
  pause: { sf: "pause.fill", material: "pause" },
  gamecontroller: { sf: "gamecontroller.fill", material: "sports_esports" },
  wifi: { sf: "wifi", material: "wifi" },
  bluetooth: { sf: "dot.radiowaves.left.and.right", material: "bluetooth" },
  battery: { sf: "battery.100percent", material: "battery_full" },
  "battery-charging": { sf: "battery.100percent.bolt", material: "battery_charging_full" },
  qrcode: { sf: "qrcode", material: "qr_code_2" },
  link: { sf: "link", material: "link" },
  laptop: { sf: "laptopcomputer", material: "laptop" },
  tablet: { sf: "ipad", material: "tablet" },
  watch: { sf: "applewatch", material: "watch" },
  antenna: { sf: "antenna.radiowaves.left.and.right", material: "cell_tower" },
  "doc-note": { sf: "doc.plaintext.fill", material: "article" },
};

// Prefer curated entries so canonical short names are clean and accurate
for (const [name, entry] of Object.entries(CURATED)) {
  icons.set(name, entry);
}

// Sort keys alphabetically for clean diffs
const sorted: Record<string, IconEntry> = {};
for (const key of [...icons.keys()].sort()) {
  sorted[key] = icons.get(key)!;
}

mkdirSync(dirname(outPath), { recursive: true });
writeFileSync(outPath, JSON.stringify(sorted, null, 2) + "\n", "utf8");

const keys = Object.keys(sorted);
const helpFallbacks = keys.filter((k) => sorted[k].material === "help");
console.log(`Wrote ${keys.length} icons to ${outPath}`);
console.log(`Material "help" entries (${helpFallbacks.length}): ${helpFallbacks.join(", ")}`);
