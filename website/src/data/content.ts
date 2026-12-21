export type TemplateKind =
  | "water"
  | "pickleball"
  | "meeting"
  | "countdown"
  | "github"
  | "mcp"
  | "health"
  | "run";

export interface Template {
  slug: string;
  title: string;
  desc: string;
  category: "Productivity" | "Developer" | "Calendar & Health" | "Free · Local";
  kind: TemplateKind;
  prompt: string;
  binds: string[];
  featured?: boolean;
}

export const TEMPLATES: Template[] = [
  {
    slug: "water-tracker",
    title: "Water Tracker",
    desc: "Daily hydration ring with an 8-cup tap tracker and a big +1 button.",
    category: "Free · Local",
    kind: "water",
    prompt: "Daily hydration water ring with 8-cup tap tracker and +1 button.",
    binds: ["Local counter snapshot", "Increment + undo AppIntents", "Wraps cleanly at goal"],
    featured: true,
  },
  {
    slug: "pickleball-scoreboard",
    title: "Pickleball Scoreboard",
    desc: "Wins and losses at a glance, recorded with one tap each. Undo included.",
    category: "Free · Local",
    kind: "pickleball",
    prompt: "Pickleball scoreboard tracking wins, losses, and one-tap Undo.",
    binds: ["Local score snapshot", "Win / loss AppIntents", "Undo history stack"],
  },
  {
    slug: "next-meeting",
    title: "Next Calendar Meeting",
    desc: "Your next meeting, a 24-minute countdown, prep bullets, and Join.",
    category: "Calendar & Health",
    kind: "meeting",
    prompt: "Morning meeting brief with countdown, prep bullets, and a Join button.",
    binds: ["Apple Calendar (EventKit, read-only)", "Local prep bullets", "Join via allowed domain"],
  },
  {
    slug: "launch-countdown",
    title: "Launch Countdown",
    desc: "Days remaining as a dot matrix, with a tappable launch checklist.",
    category: "Productivity",
    kind: "countdown",
    prompt: "Launch countdown with days remaining and a tappable checklist.",
    binds: ["Local date + checklist", "Toggle task AppIntent", "Tasks-left label updates live"],
  },
  {
    slug: "github-prs-ci",
    title: "GitHub PRs & CI Status",
    desc: "Open pull requests and checks, glanceable from your Home Screen.",
    category: "Developer",
    kind: "github",
    prompt: "GitHub PRs and CI status widget with open count and green checks.",
    binds: ["GitHub PAT in Keychain (read-only)", "Rate-limit keeps last snapshot"],
  },
  {
    slug: "remote-mcp-ops",
    title: "Remote MCP Ops Feed",
    desc: "Read-only tools from your own MCP server, refreshed honestly.",
    category: "Developer",
    kind: "mcp",
    prompt: "Remote MCP ops feed showing read-only tool results from my server.",
    binds: ["Stateless MCP over POST", "Read-only tools only", "8s timeout, cached fallback"],
  },
  {
    slug: "health-steps",
    title: "Health Steps & Rings",
    desc: "Today's steps and rings — refreshed while your iPhone is unlocked.",
    category: "Calendar & Health",
    kind: "health",
    prompt: "Health steps and activity rings that refresh when unlocked.",
    binds: ["Apple Health (read-only)", "When-Unlocked cadence", "Locked shows last snapshot"],
  },
  {
    slug: "run-window",
    title: "Run Window Forecast",
    desc: "The best hour to run today, from Open-Meteo at rounded ~1 km location.",
    category: "Calendar & Health",
    kind: "run",
    prompt: "Run window forecast for today using free Open-Meteo weather.",
    binds: ["Open-Meteo (no key)", "~1 km rounded location", "Hourly honest cadence"],
  },
];

export const TEMPLATE_CATEGORIES = [
  "All",
  "Free · Local",
  "Productivity",
  "Developer",
  "Calendar & Health",
] as const;

export interface FaqGroup {
  id: string;
  title: string;
  items: { q: string; a: string }[];
}

export const FAQ_GROUPS: FaqGroup[] = [
  {
    id: "getting-started",
    title: "Getting Started",
    items: [
      {
        q: "How do I add a widget to my Home Screen?",
        a: "Long-press an empty area on your Home Screen, tap Edit (or +) in the top-left, search for AI Widget Maker, choose Small (2×2), Medium (4×2), or Large (4×4), and tap Add Widget. Then long-press the widget and tap Edit Widget to pick which design to display. iOS has no API that lets an app pin a widget for you — the picker is the honest way in.",
      },
      {
        q: "Which widget sizes are supported?",
        a: "On iPhone: Small (2×2), Medium (4×2), and Large (4×4), plus Lock Screen circular, rectangular, and inline accessories. Extra Large (4×6) is iPad-only, so we never offer it on iPhone.",
      },
      {
        q: "Do I need an account or an API key to start?",
        a: "No. The Local Builder and the offline Template Gallery work immediately, with no account and no key. Adding your own AI key (BYOK) is optional and always $0 in app fees.",
      },
    ],
  },
  {
    id: "refresh",
    title: "Refresh & Limits",
    items: [
      {
        q: "Why doesn't my widget refresh every 5 minutes?",
        a: "Apple's WidgetKit enforces a system-wide daily reload budget (roughly 40–70 reloads per day across all your widgets). AI Widget Maker uses honest cadences instead: Auto (iOS) at ~30–60 minutes, Hourly, and Manual / Tap. Anything promising fixed 5-minute background refreshes would be lying to you.",
      },
      {
        q: "My widget says “Paused” — what happened?",
        a: "If the app hasn't been opened for 7 days, cloud polling pauses to respect WidgetKit budgets. Your last cached data stays readable at no cost. Open the app once and polling resumes.",
      },
      {
        q: "Health data seems stale while my phone is locked.",
        a: "That's iOS behaving as designed: HealthKit is unavailable while the device is locked. Health widgets refresh when unlocked and cleanly show the last unlocked snapshot in the meantime — never an error screen.",
      },
    ],
  },
  {
    id: "byok-privacy",
    title: "BYOK & Privacy",
    items: [
      {
        q: "How does BYOK Mode work?",
        a: "In Settings you can add an Anthropic, Google Gemini, OpenAI, or custom/OpenAI-compatible key. The key is stored only in your iPhone's iOS Keychain, and requests go directly from your device to your chosen provider — no intermediary server ever sees your key.",
      },
      {
        q: "What happens if my key is invalid (401)?",
        a: "You get an inline “Invalid Key (401)” banner on that provider so you can fix or remove it. Your existing widgets keep their last cached snapshot — nothing blanks out.",
      },
      {
        q: "Is my calendar sent to an AI provider?",
        a: "Only with your explicit consent, and only the widget you choose to summarise. Calendar and Reminders access is read-only and local by default; unlinked data is never transmitted. See the Privacy Policy for the full disclosure.",
      },
    ],
  },
  {
    id: "offline-errors",
    title: "Offline & Errors",
    items: [
      {
        q: "Can I use AI Widget Maker completely offline?",
        a: "Yes. The Local Builder, Template Gallery, interactive taps (+1, checklist, scores, undo), and cached widgets all work offline. AI features simply wait until you're back.",
      },
      {
        q: "I hit a GitHub rate limit (429). Now what?",
        a: "The widget keeps showing its last good snapshot and shows a “Rate limit 429” badge with Retry / Fix in Studio actions. Adjust the cadence or token scope in the app and it recovers.",
      },
      {
        q: "A Remote MCP request timed out. Did I lose data?",
        a: "No. MCP calls use a short 8-second stateless request; on timeout the widget keeps its last good data. Write tools are blocked outright when a source is set to read-only — before any request is sent.",
      },
    ],
  },
];

export const CHANGELOG = [
  {
    version: "v1.0",
    title: "Widget Studio ships",
    body: "Describe a widget in plain English in the Unified Studio and watch it appear as a live, interactive card — Cobalt, Berry, Lime, and Adaptive surfaces included, with Small/Medium/Large and Lock Screen sizes.",
    chips: ["Unified Studio", "AppIntents taps", "Light / Dark / Tinted"],
  },
  {
    version: "Gallery",
    title: "Template Gallery",
    body: "Eight offline templates you can Use as-is (free) or Customize in the Studio with AI — Water Tracker, Pickleball, Meeting Prep, Launch Countdown, GitHub, Remote MCP, Health, and Run Window.",
    chips: ["8 templates", "Works offline", "Use · Customize"],
  },
  {
    version: "BYOK",
    title: "Bring your own key",
    body: "Anthropic, Google Gemini, OpenAI, and custom endpoints — keys in iOS Keychain, direct from your device, dual Builder/Refresh model routing, and an automatic JSON-repair retry when a model misbehaves.",
    chips: ["Keychain-only keys", "$0 app fee forever", "401 handled inline"],
  },
  {
    version: "Data + MCP",
    title: "Data sources & Remote MCP",
    body: "Calendar & Reminders, Health (when unlocked), rounded-location Open-Meteo, personal API tokens, and stateless read-only Remote MCP over POST — all cached honestly when limits hit.",
    chips: ["Read-only by default", "Stateless MCP", "Cached fallbacks"],
  },
];

export const SUPPORT_EMAIL = "support@aiwidgetmaker.app";
