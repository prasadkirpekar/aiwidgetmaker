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
    binds: ["Tracks your daily count", "One-tap +1 & undo", "Resets cleanly at your goal"],
    featured: true,
  },
  {
    slug: "pickleball-scoreboard",
    title: "Pickleball Scoreboard",
    desc: "Wins and losses at a glance, recorded with one tap each. Undo included.",
    category: "Free · Local",
    kind: "pickleball",
    prompt: "Pickleball scoreboard tracking wins, losses, and one-tap Undo.",
    binds: ["Saved on your iPhone", "One-tap Win / Loss buttons", "Includes instant Undo"],
  },
  {
    slug: "next-meeting",
    title: "Next Calendar Meeting",
    desc: "Your next meeting, a 24-minute countdown, prep bullets, and Join.",
    category: "Calendar & Health",
    kind: "meeting",
    prompt: "Morning meeting brief with countdown, prep bullets, and a Join button.",
    binds: ["Apple Calendar (read-only)", "Private on-device prep notes", "Safe one-tap Join link"],
  },
  {
    slug: "launch-countdown",
    title: "Launch Countdown",
    desc: "Days remaining as a dot matrix, with a tappable launch checklist.",
    category: "Productivity",
    kind: "countdown",
    prompt: "Launch countdown with days remaining and a tappable checklist.",
    binds: ["Date countdown + checklist", "Check off right on Home Screen", "Remaining count updates live"],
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
    desc: "The best hour to run today, from Open-Meteo by city or place — no GPS needed.",
    category: "Calendar & Health",
    kind: "run",
    prompt: "Run window forecast for today using free Open-Meteo weather.",
    binds: ["Open-Meteo (no key)", "City or place — no GPS needed", "Hourly honest cadence"],
  },
];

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
        q: "Can I build widgets using ChatGPT, Claude, or Gemini?",
        a: "Yes. Connect our remote MCP endpoint (https://aiwidgetmaker.app/mcp) as a ChatGPT Plugin, Claude Connector, or Google Gemini Custom Connector (or Gemini CLI). It requires zero login and zero API keys, validates your widget, shows a live preview, and returns a one-tap link that opens straight in AI Widget Maker. Temporary links expire after 24 hours; imported widgets stay permanently on your iPhone.",
      },
      {
        q: "How do Widget AI credits work?",
        a: "Sign in with Apple (anonymous ID only — no email or name) to claim 9 free starter credits. Building a new widget with built-in Widget AI uses 3 credits and editing uses 1 credit. Optional non-expiring consumable packs (60, 240, or 800 credits) are available anytime with zero subscriptions or auto-renewals. You can delete your account and credit balance anytime in Settings → Account → Delete Account.",
      },
      {
        q: "Do I need an account or an API key to start?",
        a: "No. The Local Builder, 140+ templates, and ChatGPT/Claude/Gemini imports work without an API key. Sign in with Apple is only needed for hosted Widget AI credits.",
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
        a: "In Settings you can add an OpenAI, Anthropic, or Google Gemini API key. Your key is stored exclusively in your iPhone's iOS Keychain and never touches our servers: provider calls go directly from your iPhone to your chosen provider, and widget structure checks on our server never store your BYOK prompts or outputs.",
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
    version: "v2.0",
    title: "Widget Engine v2, Live Weather & Connect Any API",
    body: "Rebuilt on Widget Engine v2 with 11 curated fonts, 276 crisp icons, and compiler-verified layouts across all 142 templates. Connect live Open-Meteo Weather (by city or place name — no GPS permission required), custom REST APIs & JSON feeds with Keychain headers or query keys, RSS/Atom feeds, read-only Remote MCP servers, and Apple Shortcuts data pushes — plus 9 free Widget AI starter credits and 3-tier BYOK model curation.",
    chips: ["Widget Engine v2", "Weather + REST + RSS + MCP", "Apple Shortcuts data", "142 v2 templates", "9 starter credits"],
  },
  {
    version: "v1.3",
    title: "Single-pass flagship widget engine, Apple-HIG layouts & 3-tier BYOK",
    body: "Upgraded Widget AI to single-pass flagship design with Apple-HIG concentric margins, automatic contrast protection, 2-column split rings, 14x2 square streak heatmaps, equal-width bento checklists, and smooth curved sparklines. Added 3-tier BYOK model curation (Recommended / Balanced / Lightweight) with instant homepage auto-selection, and updated Widget AI credits to 9 free starter credits (3 credits per new widget, 1 credit per edit).",
    chips: ["Apple-HIG layouts", "3-tier BYOK", "9 starter credits", "3 cr build / 1 cr edit"],
  },
  {
    version: "v1.2",
    title: "ChatGPT, Claude & Gemini import + smarter layouts",
    body: "Design widgets right inside ChatGPT, Claude, or Google Gemini and open them on your iPhone in one tap. Every widget automatically adapts across Small, Medium, and Large — with live progress, remaining totals, and badges that react on every tap, 140+ templates, and a new 4-step live Customize onboarding.",
    chips: ["ChatGPT Plugin", "Claude Connector", "Gemini Setup", "140+ templates", "Live updates"],
  },
  {
    version: "v1.1",
    title: "Widget AI credits & 140+ templates",
    body: "Launched hosted Widget AI with anonymous Sign in with Apple (5 free starter credits, optional non-expiring 60 / 240 / 800 credit packs, zero subscriptions) and expanded the Template Gallery to 140+ live templates.",
    chips: ["Widget AI", "5 starter credits", "140+ templates"],
  },
  {
    version: "v1.0",
    title: "Widget Studio ships",
    body: "Describe a widget in any language in the Unified Studio and watch it appear as a live, interactive card — Cobalt, Berry, Lime, and Adaptive surfaces included, with Small/Medium/Large and Lock Screen sizes.",
    chips: ["Unified Studio", "One-tap interactive", "Light / Dark / Tinted"],
  },
  {
    version: "Gallery",
    title: "Template Gallery",
    body: "Launched with eight initial offline templates — later expanded to 140+ live templates in v1.1/v1.2 — covering habits, countdowns, scores, meetings, and finance.",
    chips: ["Initial 8 → 140+", "Works offline", "Use · Customize"],
  },
  {
    version: "BYOK",
    title: "Bring your own key",
    body: "OpenAI, Anthropic, and Google Gemini — keys stay securely on your iPhone, sent directly to your provider, with fast/smart model choices and automatic fixes if a reply looks off.",
    chips: ["Keychain-only keys", "$0 app fee forever", "401 handled inline"],
  },
  {
    version: "Data + MCP",
    title: "Data sources & Remote MCP",
    body: "Live read-only Apple Calendar & Reminders on device, plus our roadmap for Health (when unlocked), rounded-location Open-Meteo weather, personal API tokens, and external read-only MCP sources.",
    chips: ["Calendar live", "Roadmap marked", "Cached fallbacks"],
  },
];

export const SUPPORT_EMAIL = "support@aiwidgetmaker.app";
export const APP_STORE_URL = "https://apps.apple.com/app/ai-widget-maker/id6847517404";
