export interface CatalogTemplate {
  id: string;
  title: string;
  category: string;
  description: string;
  sortOrder: number;
  family: "small" | "medium" | "large";
  spec: Record<string, unknown>;
}

export interface CatalogTemplateMeta {
  id: string;
  title: string;
  category: string;
  description: string;
  showcaseFamily: "small" | "medium" | "large";
  surfaceTheme: string;
  accentColor: string;
  fontDesign: string;
  sortOrder: number;
}

export interface CategoryHub {
  slug: string;
  category: string;
  headline: string;
  description: string;
  intro: string;
}

export const CATEGORY_HUBS: CategoryHub[] = [
  {
    slug: "habits",
    category: "Habits",
    headline: "Custom Habit Widgets for iPhone",
    description:
      "Track water, workouts, reading, skincare, and daily streaks right on your iPhone Home Screen with interactive custom habit widgets.",
    intro:
      "One-tap habit counters, progress rings, and streak trackers built to keep your daily routines visible without opening an app.",
  },
  {
    slug: "aesthetic",
    category: "Aesthetic",
    headline: "Aesthetic Custom iPhone Widgets",
    description:
      "Minimal quotes, warm paper cards, year progress bars, and calm typography widgets tailored for Light, Dark, and Tinted Home Screens.",
    intro:
      "Curated typography pairs, calm gradients, and subtle textures designed to look cohesive across Light, Dark, and Tinted iOS themes.",
  },
  {
    slug: "productivity",
    category: "Productivity",
    headline: "Custom Productivity Widgets for iPhone",
    description:
      "Pomodoro timers, top-3 checklists, focus charts, and sprint calendars — interactive custom productivity widgets for iPhone.",
    intro:
      "Keep priorities, focus sprints, and project milestones one glance away on your Home Screen and check items off directly.",
  },
  {
    slug: "countdowns",
    category: "Countdowns",
    headline: "Custom Countdown Widgets for iPhone",
    description:
      "Live countdown widgets for trips, launches, exams, birthdays, and milestones with dot matrices and checklists for iPhone.",
    intro:
      "Count down days and hours to every milestone with dot-matrix progress, packing checklists, and clean date cards.",
  },
  {
    slug: "finance",
    category: "Finance",
    headline: "Custom Finance & Budget Widgets",
    description:
      "Savings jars, daily budgets, no-spend streaks, and MRR charts — interactive custom finance widgets stored privately on your iPhone.",
    intro:
      "Track spending caps, savings goals, and side-project metrics cleanly on your Home Screen with quick-add taps and zero account syncing.",
  },
  {
    slug: "fun-and-social",
    category: "Fun & Social",
    headline: "Fun & Social Custom iPhone Widgets",
    description:
      "Scoreboards, pet feeding logs, guest Wi-Fi QR cards, game nights, and saved spots — playful custom widgets for your iPhone.",
    intro:
      "Playful trackers, shareable QR codes, and everyday reminders that make your Home Screen feel genuinely personal.",
  },
];

export const CATEGORY_HUB_BY_CATEGORY = new Map(CATEGORY_HUBS.map((h) => [h.category, h]));
export const CATEGORY_HUB_BY_SLUG = new Map(CATEGORY_HUBS.map((h) => [h.slug, h]));

export const CATALOG_CATEGORIES = [
  "All",
  "Habits",
  "Aesthetic",
  "Productivity",
  "Countdowns",
  "Finance",
  "Fun & Social",
] as const;

export function prettifyTheme(theme: string): string {
  return theme.charAt(0).toUpperCase() + theme.slice(1);
}

export function prettifyFamily(family: string): string {
  if (family === "small") return "Small (2×2)";
  if (family === "large") return "Large (4×4)";
  return "Medium (4×2)";
}

/** Extracts plain-English feature highlights from a template's spec for SEO pages. */
export function describeTemplateFeatures(spec: Record<string, unknown>): string[] {
  const types = new Set<string>();
  function walk(node: unknown) {
    if (!node || typeof node !== "object") return;
    const n = node as Record<string, unknown>;
    if (typeof n.type === "string") types.add(n.type);
    if (Array.isArray(n.children)) n.children.forEach(walk);
    if (n.child) walk(n.child);
    if (n.show) walk(n.show);
    if (n.otherwise) walk(n.otherwise);
  }
  const layout = spec.layout as { slots?: Record<string, unknown> } | undefined;
  const slots = layout?.slots;
  if (slots && typeof slots === "object") {
    for (const slotName of ["header", "primary", "secondary", "actions", "footer"]) {
      if (slots[slotName]) walk(slots[slotName]);
    }
  } else if (spec.rootNode) {
    walk(spec.rootNode);
  }
  const features: string[] = [];
  if (types.has("actionButton") || types.has("quickAddRow") || types.has("stepper")) {
    features.push("Interactive tap buttons update your counts directly from the Home Screen");
  }
  if (types.has("checklist")) {
    features.push("Tappable checklist rows let you mark items done without opening the app");
  }
  if (types.has("toggleButton") || types.has("statePicker")) {
    features.push("One-tap state switcher updates live on every tap");
  }
  if (types.has("progressRing") || types.has("progressBar") || types.has("gauge") || types.has("activityRings")) {
    features.push("Visual progress indicator recalculates instantly as values change");
  }
  if (types.has("barChart") || types.has("sparkline") || types.has("heatmap") || types.has("stackedBar")) {
    features.push("Built-in chart summarizes trends cleanly at a glance");
  }
  if (types.has("miniCalendar") || types.has("weekStrip")) {
    features.push("Smart calendar view adapts cleanly across Small (1-week), Medium (2-week), and Large (full month)");
  }
  if (types.has("relativeDate")) {
    features.push("Live countdown timer updates automatically as the date approaches");
  }
  if (types.has("qrCode")) {
    features.push("Scannable QR card right on your Home Screen");
  }
  if (types.has("mapSnapshot")) {
    features.push("Saved map pin snapshot with floating status badge");
  }
  if (features.length === 0) {
    features.push("Crisp native layout engineered for iOS Light, Dark, and Tinted Home Screens");
  }
  return features;
}

export function sampleCustomizePrompt(title: string, category: string, theme: string): string {
  return `Customize the "${title}" ${category.toLowerCase()} widget: keep its layout, switch the theme to ${theme.toLowerCase()}, add a clear daily goal, and use larger bold numbers.`;
}
