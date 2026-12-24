export type GuideFormat = "how-to" | "comparison" | "showcase" | "cookbook" | "playbook";

export const GUIDE_FORMAT_LABEL: Record<GuideFormat, string> = {
  "how-to": "How-To Guide",
  comparison: "Comparison",
  showcase: "Showcase",
  cookbook: "Prompt Cookbook",
  playbook: "Playbook",
};

export type GuideBlock =
  | { type: "prose"; paragraphs: string[] }
  | { type: "bullets"; items: string[] }
  | { type: "steps"; steps: { title: string; body: string; tip?: string }[] }
  | {
      type: "callout";
      tone: "info" | "tip" | "warning";
      title: string;
      body: string;
      copyValue?: string;
      copyLabel?: string;
    }
  | {
      type: "table";
      rowHeader?: string;
      caption?: string;
      columns: string[];
      rows: { label: string; values: string[] }[];
    }
  | { type: "widget"; templateId: string; caption?: string; showSizeSwitcher?: boolean }
  | { type: "widgetGrid"; items: { templateId: string; badge?: string; bestFor: string }[] }
  | {
      type: "prompts";
      items: { templateId: string; tag: string; title: string; prompt: string; tip?: string }[];
    };

export interface GuideSection {
  id: string;
  heading: string;
  blocks: GuideBlock[];
}

export interface GuideFaq {
  q: string;
  a: string;
}

export interface Guide {
  slug: string;
  format: GuideFormat;
  title: string;
  shortTitle: string;
  description: string;
  kicker: string;
  readTime: string;
  updated: string;
  tldr: { label: string; body: string; meta?: string[] };
  verdict?: {
    pickA: { name: string; subtitle: string; points: string[] };
    pickB: { name: string; subtitle: string; points: string[] };
  };
  sections: GuideSection[];
  faqs?: GuideFaq[];
  relatedLinks: { label: string; href: string }[];
}

export function collectGuideTemplateIds(guide: Guide): string[] {
  const ids = new Set<string>();
  for (const s of guide.sections) {
    for (const b of s.blocks) {
      if (b.type === "widget") ids.add(b.templateId);
      if (b.type === "widgetGrid") b.items.forEach((it) => ids.add(it.templateId));
      if (b.type === "prompts") b.items.forEach((it) => ids.add(it.templateId));
    }
  }
  return [...ids];
}

export const GUIDES: Guide[] = [
  /* ---------- 1. HOW-TO ---------- */
  {
    slug: "how-to-make-custom-iphone-widgets",
    format: "how-to",
    title: "How to Make Custom iPhone Widgets (Step-by-Step Guide)",
    shortTitle: "How to Make Custom iPhone Widgets",
    description:
      "Step-by-step guide to creating custom interactive iPhone Home Screen and Lock Screen widgets with AI — no coding or subscriptions required.",
    kicker: "HOW-TO GUIDE",
    readTime: "5 min read",
    updated: "2026-12-22",
    tldr: {
      label: "TL;DR",
      body: "Pick any of 142 live templates or describe a widget in one sentence (in any language), choose Small, Medium, or Large, and pin it via Apple's Home Screen widget picker. Takes about 60 seconds — zero coding and zero subscriptions.",
      meta: ["iPhone & iPad", "142 templates", "~60s setup", "No subscription"],
    },
    sections: [
      {
        id: "what-you-can-build",
        heading: "Try a live custom widget first",
        blocks: [
          {
            type: "prose",
            paragraphs: [
              "Unlike static photo widgets, modern iOS lets you tap buttons, track counters, and check off tasks straight from your Home Screen without opening an app. Try tapping +1 and switching S / M / L on the live preview below.",
            ],
          },
          {
            type: "widget",
            templateId: "hab-water-ring",
            showSizeSwitcher: true,
            caption: "Hydration Ring — tap +1 inside and switch Small, Medium, and Large.",
          },
        ],
      },
      {
        id: "step-by-step",
        heading: "Step-by-step: create & pin your widget",
        blocks: [
          {
            type: "steps",
            steps: [
              {
                title: "Start from a template or one sentence",
                body: "Open AI Widget Maker and either pick from 142 ready-made designs or describe the widget you want — in English, 日本語, Español, Français, 한국어, or any language.",
                tip: "Use the free offline Local Builder, hosted Widget AI (9 free starter credits), your own API key (BYOK), or ChatGPT & Claude.",
              },
              {
                title: "Pick the size that fits your layout",
                body: "Small (2×2) and Medium (4×2) share the same compact height, while Large (4×4) gives room for full month calendars and longer checklists.",
              },
              {
                title: "Customize theme, font & goals",
                body: "Adjust colors, typography, and targets manually for free — or ask AI to tweak the design in chat until it looks right on Light, Dark, or Tinted Home Screens.",
              },
              {
                title: "Add it from Apple's Home Screen picker",
                body: "Long-press an empty Home Screen area → tap Edit (or +) → search AI Widget Maker → pick your size → tap Add Widget. Then long-press the widget → Edit Widget to choose your design.",
              },
            ],
          },
        ],
      },
      {
        id: "size-guide",
        heading: "Which iPhone widget size should you pick?",
        blocks: [
          {
            type: "table",
            rowHeader: "Size",
            caption: "Standard iPhone widget dimensions and best-fit layouts.",
            columns: ["Dimensions", "Best For", "Layout Tip"],
            rows: [
              { label: "Small (2×2)", values: ["158×158 pt", "One metric, ring, or +1 counter", "Keep it to 1–3 clean rows"] },
              { label: "Medium (4×2)", values: ["338×158 pt", "Side-by-side stats, 2-week calendars, checklists", "Same height as Small — just wider"] },
              { label: "Large (4×4)", values: ["338×345 pt", "Full month calendars, 6-item checklists, charts", "Great for morning dashboards"] },
              { label: "Lock Screen", values: ["Inline / Circular / Rect", "Glanceable rings, countdowns, next meeting", "Shows one sharp fact above/below clock"] },
            ],
          },
        ],
      },
      {
        id: "common-mistakes",
        heading: "Common mistakes to avoid",
        blocks: [
          {
            type: "callout",
            tone: "tip",
            title: "Don't cram a Large layout into Medium",
            body: "Medium is the exact same vertical height as Small on iPhone. Calendar grids automatically simplify to a 2-week strip in Medium and a 1-week strip in Small — preview all three sizes before pinning.",
          },
          {
            type: "bullets",
            items: [
              "Skipping Edit Widget after adding — newly pinned widgets show a generic prompt until you pick your saved design.",
              "Expecting 5-minute background polling — iOS enforces a daily reload budget across all widgets (~40–70 reloads/day). Use manual taps or hourly/auto cadences.",
              "Paying a recurring subscription when you only need local trackers, templates, or ChatGPT/Claude imports.",
            ],
          },
        ],
      },
    ],
    faqs: [
      {
        q: "Can an app add a widget to my iPhone Home Screen automatically?",
        a: "No. Apple does not allow any iOS app to pin a widget automatically. Long-pressing the Home Screen and choosing Edit → Add Widget is required by iOS.",
      },
      {
        q: "Do I need an API key or subscription to make custom widgets?",
        a: "No. The Local Builder, all 142 templates, Calendar & Reminders integration, and ChatGPT/Claude/Gemini import work with zero subscriptions and zero API keys.",
      },
      {
        q: "Can I create widgets in languages other than English?",
        a: "Yes. Both built-in Widget AI and ChatGPT/Claude/Gemini understand prompts in any language and can label your widget in the language you write.",
      },
    ],
    relatedLinks: [
      { label: "Browse 142 custom widgets", href: "/gallery/" },
      { label: "Try the Prompt Cookbook", href: "/guides/ai-widget-prompts-cookbook/" },
      { label: "Download AI Widget Maker", href: "/download/" },
    ],
  },

  /* ---------- 2. HOW-TO (CHATGPT & CLAUDE) ---------- */
  {
    slug: "build-iphone-widgets-with-chatgpt",
    format: "how-to",
    title: "Can ChatGPT Make iPhone Widgets? Yes — Here's How (2026)",
    shortTitle: "Can ChatGPT Make iPhone Widgets?",
    description:
      "Yes — ChatGPT can create interactive iPhone Home Screen widgets using the free AI Widget Maker MCP plugin. Copy one URL, describe a widget in any language, and import in one tap.",
    kicker: "CHATGPT & CLAUDE",
    readTime: "4 min read",
    updated: "2026-12-24",
    tldr: {
      label: "DIRECT ANSWER",
      body: "ChatGPT cannot install widgets on your iPhone natively out of the box — but by connecting the free AI Widget Maker MCP endpoint (https://aiwidgetmaker.app/mcp), ChatGPT designs, validates, and builds native interactive iPhone & iPad widgets you import in one tap with zero API keys and zero extra fees.",
      meta: ["Auth: None", "Zero API keys", "24h temp links", "One-tap import"],
    },
    sections: [
      {
        id: "direct-answer",
        heading: "Can ChatGPT actually make widgets for iPhone?",
        blocks: [
          {
            type: "prose",
            paragraphs: [
              "Out of the box, ChatGPT cannot talk to Apple's WidgetKit or place anything directly onto your iPhone Home Screen. Asking standard ChatGPT for a widget usually gives you a static mockup or code you would have to compile yourself in Xcode.",
              "By connecting the free AI Widget Maker remote MCP server (https://aiwidgetmaker.app/mcp), ChatGPT can generate validated, native SwiftUI/WidgetKit interactive widgets — counters, checklists, countdowns, and trackers — and give you a one-tap link that imports straight into your iPhone with zero WebViews, zero API keys, and zero subscriptions.",
            ],
          },
        ],
      },
      {
        id: "connection-link",
        heading: "1. Copy the remote connection link",
        blocks: [
          {
            type: "callout",
            tone: "info",
            title: "Use this exact URL in ChatGPT, Claude, or Gemini CLI",
            body: "No account sign-in or password required. The server validates every widget layout before returning your preview link.",
            copyValue: "https://aiwidgetmaker.app/mcp",
            copyLabel: "Copy MCP link",
          },
          {
            type: "table",
            rowHeader: "Assistant",
            caption: "Assistant compatibility overview (ChatGPT, Claude & Gemini).",
            columns: ["Setup Type", "Where to Add It", "Status"],
            rows: [
              { label: "ChatGPT", values: ["Plugin", "Settings → Apps & Connectors (Developer Mode)", "Supported"] },
              { label: "Claude", values: ["Connector", "Settings → Connectors → Add custom connector", "Supported"] },
              { label: "Google Gemini", values: ["Custom MCP / CLI", "Gemini Enterprise or ~/.gemini/settings.json", "Manual setup (no public directory)"] },
            ],
          },
          {
            type: "steps",
            steps: [
              {
                title: "ChatGPT (Plugin) — click-by-click setup",
                body: "Open ChatGPT on web or desktop → go to Settings → Apps & Connectors → enable Developer Mode if prompted → click Create / Add custom MCP. Enter Name: AI Widget Maker, URL: https://aiwidgetmaker.app/mcp, Authentication: None → Save, then start a chat. Shortcut: https://aiwidgetmaker.app/chatgpt",
              },
              {
                title: "Claude (Connector) — click-by-click setup",
                body: "Open Claude on web or desktop → go to Settings → Connectors → Add custom connector. Enter Name: AI Widget Maker, URL: https://aiwidgetmaker.app/mcp, Authentication: None → Add. Shortcut (opens modal directly): https://aiwidgetmaker.app/claude",
              },
              {
                title: "Google Gemini (Custom MCP / CLI)",
                body: "Google does not offer a public connector directory yet. Run `gemini extensions install https://github.com/prasadkirpekar/aiwidgetmaker-plugin`, or add https://aiwidgetmaker.app/mcp to ~/.gemini/settings.json or Gemini Enterprise custom MCP connections. Setup page: https://aiwidgetmaker.app/gemini",
              },
            ],
          },
        ],
      },
      {
        id: "steps",
        heading: "2. Build, tweak, and import in 3 steps",
        blocks: [
          {
            type: "steps",
            steps: [
              {
                title: "Ask for the widget you want",
                body: "Chat normally in any language. Mention what metric or checklist you want, your preferred theme (obsidian, cream, cobalt, lime, berry), and button actions.",
              },
              {
                title: "Preview and iterate in place",
                body: "The assistant validates your layout, shows a live preview across S / M / L, and returns a share link. Ask for tweaks like “change the theme to emerald” and the exact same link updates.",
              },
              {
                title: "Tap once on iPhone to save forever",
                body: "Open the link on your iPhone to import straight into AI Widget Maker. Temporary share links expire after 24 hours; imported widgets stay permanently on your device.",
              },
            ],
          },
        ],
      },
      {
        id: "starter-prompts",
        heading: "3. Copy a prompt to test right now",
        blocks: [
          {
            type: "prose",
            paragraphs: [
              "Each card below is a real interactive preview — tap buttons inside, then copy the prompt straight into ChatGPT or Claude.",
            ],
          },
          {
            type: "prompts",
            items: [
              {
                templateId: "hab-reading-pages",
                tag: "HABITS",
                title: "Daily Reading Tracker",
                prompt: "Create a daily reading tracker widget with a warm cream theme, progress bar toward 100 pages, and +10 / +25 page buttons.",
              },
              {
                templateId: "pro-pomodoro",
                tag: "PRODUCTIVITY",
                title: "Pomodoro Focus Blocks",
                prompt: "Build a compact Pomodoro sprint counter widget for my iPhone Small Home Screen with +1 and Undo buttons.",
              },
            ],
          },
        ],
      },
    ],
    faqs: [
      {
        q: "Can ChatGPT make widgets for iPhone?",
        a: "Yes — while ChatGPT can't install WidgetKit widgets directly on its own, connecting the free AI Widget Maker MCP endpoint (https://aiwidgetmaker.app/mcp) lets ChatGPT design, validate, and deliver native interactive iPhone & iPad widgets you import in one tap.",
      },
      {
        q: "Can ChatGPT make widgets without a paid Claude subscription?",
        a: "Yes. Anthropic's built-in Claude iOS widgets beta requires Claude Pro, Max, or Ultra. With AI Widget Maker's MCP endpoint, you can build custom iPhone widgets from ChatGPT, Claude (including Free), or Gemini CLI — with zero subscriptions.",
      },
      {
        q: "Does connecting AI Widget Maker to ChatGPT or Claude cost extra?",
        a: "No. You use your existing ChatGPT or Claude account with zero separate API keys and zero AI Widget Maker fees.",
      },
      {
        q: "How long do generated import links stay active?",
        a: "Temporary links expire automatically after 24 hours. Once you open a link in AI Widget Maker, your widget is saved locally on your iPhone forever.",
      },
      {
        q: "Does Google Gemini have a public connector directory?",
        a: "Not yet. You can still connect https://aiwidgetmaker.app/mcp manually in Gemini CLI or Gemini Enterprise custom connections.",
      },
    ],
    relatedLinks: [
      { label: "12 Best Claude iOS Widgets (prompts)", href: "/guides/best-claude-ios-widgets/" },
      { label: "Claude iOS Widgets vs AI Widget Maker", href: "/guides/claude-ios-widgets-vs-ai-widget-maker/" },
      { label: "ChatGPT, Claude & Gemini setup page", href: "/plugins/" },
      { label: "Explore full Prompt Cookbook", href: "/guides/ai-widget-prompts-cookbook/" },
    ],
  },

  /* ---------- 3. COMPARISON ---------- */
  {
    slug: "ai-widget-maker-vs-widgetsmith",
    format: "comparison",
    title: "AI Widget Maker vs Widgetsmith: Honest Comparison (2026)",
    shortTitle: "AI Widget Maker vs Widgetsmith",
    description:
      "Honest side-by-side comparison of AI Widget Maker and Widgetsmith on pricing, AI generation, interactivity, privacy, and templates.",
    kicker: "COMPARISON",
    readTime: "5 min read",
    updated: "2026-12-22",
    tldr: {
      label: "SHORT ANSWER",
      body: "Widgetsmith shines for photo-heavy aesthetic packs and manual theme editing. AI Widget Maker is built for creating custom interactive trackers, checklists, and dashboards from a sentence — with ChatGPT/Claude import, BYOK privacy, and zero subscriptions.",
      meta: ["Updated Dec 2026", "Zero subscriptions", "Side-by-side table"],
    },
    verdict: {
      pickA: {
        name: "Pick AI Widget Maker if…",
        subtitle: "Best for interactive utility + AI speed",
        points: [
          "You want to describe custom widgets in any language instead of building layouts by hand.",
          "You want live interactive taps (+1, Undo, checklists, state toggles) on the Home Screen.",
          "You already pay for ChatGPT or Claude and want zero API keys or subscriptions.",
          "You prefer optional non-expiring credit packs or BYOK ($0 app fee).",
        ],
      },
      pickB: {
        name: "Pick Widgetsmith if…",
        subtitle: "Best for photo collages & classic themes",
        points: [
          "Your priority is curated aesthetic photo albums, custom fonts, and decorative themes.",
          "You prefer dragging sliders manually through classic theme packs.",
          "You don't need prompt-based creation, BYOK keys, or ChatGPT/Claude import.",
        ],
      },
    },
    sections: [
      {
        id: "comparison-table",
        heading: "Side-by-side comparison",
        blocks: [
          {
            type: "table",
            caption: "Key differences across pricing, interactivity, creation flow, and privacy.",
            columns: ["AI Widget Maker", "Widgetsmith"],
            rows: [
              { label: "Subscription model", values: ["None — zero subscriptions", "Optional recurring membership"] },
              { label: "Free starter experience", values: ["Local Builder + 142 templates + MCP import", "Core free widgets + paid themes"] },
              { label: "Create with AI prompts", values: ["Yes (any language, built-in AI or ChatGPT/Claude)", "No"] },
              { label: "Interactive Home Screen taps", values: ["Counters, Undo, checklists, toggles, state pickers", "Limited / launcher-focused"] },
              { label: "Bring Your Own API Key (BYOK)", values: ["OpenAI, Anthropic, Gemini ($0 app fee)", "Not supported"] },
              { label: "ChatGPT / Claude import", values: ["Yes — one-tap Universal Link", "No"] },
              { label: "Photo-heavy collage themes", values: ["Roadmap / minimal focus", "Strong core feature"] },
              { label: "Calendar & Reminders", values: ["On-device, read-only", "Supported (some features paid)"] },
              { label: "Tracking & account requirement", values: ["No account for local/BYOK/MCP", "Optional account"] },
            ],
          },
        ],
      },
      {
        id: "pricing-diff",
        heading: "Pricing: zero subscriptions vs memberships",
        blocks: [
          {
            type: "prose",
            paragraphs: [
              "AI Widget Maker avoids recurring bills completely. The Local Builder, all 142 templates, on-device Calendar & Reminders, and ChatGPT/Claude/Gemini import are included free forever.",
              "When you want built-in one-tap AI inside the app, anonymous Sign in with Apple gives you 9 free starter credits. Optional consumable packs (60, 240, or 800 credits) never expire and never auto-renew — or bring your own API key at $0 app fee.",
            ],
          },
        ],
      },
      {
        id: "interactive-example",
        heading: "What native interactive widgets feel like",
        blocks: [
          {
            type: "prose",
            paragraphs: [
              "Try checking items off inside this real Productivity template — every button updates live using pre-compiled native SwiftUI components on iPhone (never slow web views).",
            ],
          },
          {
            type: "widget",
            templateId: "pro-weekly-review",
            showSizeSwitcher: true,
            caption: "Weekly Review — switch between L (6 rows), M (compact 2-column pills), and S.",
          },
        ],
      },
    ],
    faqs: [
      {
        q: "Can AI Widget Maker replace Widgetsmith completely?",
        a: "For custom trackers, countdowns, checklists, habit rings, and AI-designed layouts, yes. If you mainly use custom photo slideshows and curated aesthetic icon packs, you may still prefer keeping Widgetsmith alongside it.",
      },
      {
        q: "Is AI Widget Maker really free with no subscription?",
        a: "Yes. Zero subscriptions, zero auto-renewals, and zero tiers. Only optional built-in AI credit packs are paid — and you can bypass them completely with BYOK or ChatGPT/Claude import.",
      },
    ],
    relatedLinks: [
      { label: "See full pricing breakdown", href: "/pricing/" },
      { label: "Compare BYOK API providers", href: "/byok/" },
      { label: "Browse all 142 templates", href: "/gallery/" },
    ],
  },

  /* ---------- 4. SHOWCASE ---------- */
  {
    slug: "best-custom-lock-screen-widgets",
    format: "showcase",
    title: "Best Custom Widgets for iPhone Home & Lock Screen",
    shortTitle: "Best Custom Widgets Showcase",
    description:
      "6 standout custom iPhone widget designs you can tap live right here — rings, countdowns, QR cards, checklists, and minimal quotes.",
    kicker: "SHOWCASE",
    readTime: "4 min read",
    updated: "2026-12-22",
    tldr: {
      label: "CURATED PICK",
      body: "Start clean: pair 1 glanceable Small widget (ring or countdown), 1 actionable Medium widget (checklist or quick-add budget), and 1 calm Aesthetic card. Every widget below is live — tap buttons inside to test it.",
      meta: ["6 live picks", "Tap to test", "S / M / L"],
    },
    sections: [
      {
        id: "lock-screen-tips",
        heading: "How to keep Lock Screen & Home Screen uncluttered",
        blocks: [
          {
            type: "table",
            rowHeader: "Slot",
            caption: "Quick pairing guide for Lock Screen slots.",
            columns: ["Ideal Content", "Example"],
            rows: [
              { label: "Inline (above clock)", values: ["One short fact", "5/8 cups · Launch in 14d"] },
              { label: "Circular", values: ["Daily % progress ring", "Hydration, reading, steps"] },
              { label: "Rectangular", values: ["1 title + 1 subtitle", "Next meeting or top task"] },
            ],
          },
        ],
      },
      {
        id: "live-showcase",
        heading: "6 live custom widgets to try right now",
        blocks: [
          {
            type: "widgetGrid",
            items: [
              { templateId: "hab-water-ring", badge: "Habits", bestFor: "One-tap 8-cup daily hydration ring — great as a Small anchor or Lock Screen circle." },
              { templateId: "pro-top-three", badge: "Productivity", bestFor: "Only today's 3 priorities, checkable right from the Home Screen with live remaining count." },
              { templateId: "aes-stoic-morning", badge: "Aesthetic", bestFor: "Warm editorial paper quote card that calms busy Home Screens in Light or Dark mode." },
              { templateId: "fin-skip-delivery", badge: "Finance", bestFor: "Turn skipped takeout orders into visible savings with quick +$ taps." },
              { templateId: "pro-sprint-cal", badge: "Calendar", bestFor: "Shows a full month on Large, a compact 2-week strip on Medium, and 1-week on Small." },
              { templateId: "fun-guest-wifi", badge: "Fun & Social", bestFor: "Scannable Guest Wi-Fi QR card right on your Home Screen when friends visit." },
            ],
          },
        ],
      },
    ],
    faqs: [
      {
        q: "Do all AI Widget Maker designs automatically work on Lock Screen?",
        a: "Yes. Every widget spec carries a compact summary (title, subtitle, symbol) so iOS renders a clean Lock Screen companion without extra setup.",
      },
      {
        q: "Can I mix Light, Dark, and Tinted Home Screens?",
        a: "Yes. All curated themes maintain readable contrast across iOS Light, Dark, and Tinted modes.",
      },
    ],
    relatedLinks: [
      { label: "Aesthetic widgets", href: "/gallery/aesthetic/" },
      { label: "Habit widgets", href: "/gallery/habits/" },
      { label: "Countdown widgets", href: "/gallery/countdowns/" },
    ],
  },

  /* ---------- 5. PROMPT COOKBOOK (NEW) ---------- */
  {
    slug: "ai-widget-prompts-cookbook",
    format: "cookbook",
    title: "8 Copy-Paste AI Prompts for Custom iPhone Widgets",
    shortTitle: "AI Widget Prompts Cookbook",
    description:
      "Copy-paste prompts paired with live interactive previews — works in AI Widget Maker, ChatGPT, Claude, or Gemini in any language.",
    kicker: "PROMPT COOKBOOK",
    readTime: "4 min read",
    updated: "2026-12-22",
    tldr: {
      label: "HOW TO USE",
      body: "Tap any preview to play with it, click Copy prompt, and paste it into AI Widget Maker, ChatGPT, or Claude. Swap the goal, colors, or language (日本語, Español, Français, etc.) to make it yours in seconds.",
      meta: ["8 live recipes", "1-tap copy", "Any language"],
    },
    sections: [
      {
        id: "recipes",
        heading: "Live widget recipes (copy & customize)",
        blocks: [
          {
            type: "prompts",
            items: [
              {
                templateId: "hab-water-ring",
                tag: "HABITS",
                title: "Hydration Ring",
                prompt: "Create a Small cobalt hydration widget with a circular progress ring toward 8 cups, a +1 button, and a clean water drop icon.",
                tip: "Try changing 8 cups to 2000 ml or adding a +250 ml quick-add row.",
              },
              {
                templateId: "fin-budget-split",
                tag: "FINANCE",
                title: "Monthly Budget Split",
                prompt: "Build a Medium budget tracker showing $3,240 of $4,500 spent, a stacked bar for Fixed/Food/Fun with legend, and +$10 / +$25 / +$50 quick-add buttons.",
              },
              {
                templateId: "hab-skincare-am",
                tag: "HABITS",
                title: "Morning Skincare Checklist",
                prompt: "Make a soft cream AM skincare widget with a live remaining count badge and a 4-item checklist: Cleanser, Vitamin C, Moisturizer, SPF 50.",
              },
              {
                templateId: "aes-stoic-morning",
                tag: "AESTHETIC",
                title: "Editorial Daily Quote",
                prompt: "Design a calm Georgia-serif quote card on warm paper cream with a subtle amber accent badge and space for a daily Marcus Aurelius quote.",
              },
              {
                templateId: "fin-savings-jar",
                tag: "FINANCE",
                title: "Savings Jar Goal",
                prompt: "Create an emerald savings jar widget tracking dollars saved toward a $1,000 trip with bold numbers and +$25 / +$50 buttons.",
              },
              {
                templateId: "hab-pushups",
                tag: "FITNESS",
                title: "100 Push-Ups Counter",
                prompt: "Make a bold lime Small workout widget counting push-ups toward 100 reps with a crisp +10 tap button.",
              },
              {
                templateId: "fun-pet-fed",
                tag: "HOME & PETS",
                title: "Pet Feeding Log",
                prompt: "Build a friendly checklist widget called 'Did I Feed Mochi?' with Morning kibble, Evening wet food, and Fresh water checkboxes plus a remaining badge.",
              },
              {
                templateId: "pro-weekly-review",
                tag: "PRODUCTIVITY",
                title: "Weekly Reset Dashboard",
                prompt: "Create a Large cream weekly review checklist with 6 GTD tasks, a tasks-left badge in the header, and a Completed progress bar at the bottom.",
              },
            ],
          },
        ],
      },
      {
        id: "prompt-formula",
        heading: "Formula for writing great widget prompts",
        blocks: [
          {
            type: "callout",
            tone: "tip",
            title: "Size + Goal + Controls + Theme = Great first draft",
            body: "Example: “[Medium] [coffee budget] with [$10/$25 quick-add buttons] and a [warm amber theme].” You can write it in any language and tweak one detail per follow-up message.",
          },
        ],
      },
    ],
    relatedLinks: [
      { label: "Use prompts in ChatGPT & Claude", href: "/plugins/" },
      { label: "Browse all 142 templates", href: "/gallery/" },
      { label: "How to make custom widgets", href: "/guides/how-to-make-custom-iphone-widgets/" },
    ],
  },

  /* ---------- 6. PLAYBOOK / EXPLAINER (NEW) ---------- */
  {
    slug: "why-iphone-widgets-dont-refresh-every-5-minutes",
    format: "playbook",
    title: "Why iPhone Widgets Don’t Refresh Every 5 Minutes",
    shortTitle: "Widget Refresh Limits Playbook",
    description:
      "Honest explanation of Apple WidgetKit reload budgets, why apps can't guarantee 5-minute polling, and how to fix stale widgets.",
    kicker: "PLAYBOOK",
    readTime: "3 min read",
    updated: "2026-12-22",
    tldr: {
      label: "DIRECT ANSWER",
      body: "Apple enforces a system-wide daily reload budget across all widgets (~40–70 reloads per day depending on usage and battery). Instant updates DO happen whenever you tap an interactive button inside a widget — only silent background polling is throttled by iOS.",
      meta: ["Apple WidgetKit limit", "Tap = instant", "Battery friendly"],
    },
    sections: [
      {
        id: "cadences",
        heading: "Honest refresh cadences explained",
        blocks: [
          {
            type: "table",
            rowHeader: "Mode",
            caption: "How each refresh mode behaves on iOS.",
            columns: ["Speed", "When to Use It"],
            rows: [
              { label: "Tap / Interactive", values: ["Instant (0s)", "Counters, Undo, checklists, toggles — never uses background budget"] },
              { label: "Auto (iOS)", values: ["~30–60 min", "Most daily widgets; iOS decides exact wake timing"] },
              { label: "Hourly", values: ["~60 min", "Weather, summaries, or feeds where hourly is plenty"] },
              { label: "When Unlocked", values: ["On unlock", "Apple Health / protected data unavailable while locked"] },
            ],
          },
          {
            type: "callout",
            tone: "warning",
            title: "Why we don't promise '5-minute live background updates'",
            body: "Any iOS widget app advertising guaranteed 5-minute background refreshes hits the exact same Apple WidgetKit ceiling — iOS silently stops reloading it partway through the day. Showing cached last-good data and honest cadences keeps your widgets reliable.",
          },
        ],
      },
      {
        id: "fix-stale",
        heading: "Troubleshooting checklist for a stale widget",
        blocks: [
          {
            type: "steps",
            steps: [
              {
                title: "Open the app once",
                body: "If an app hasn't been opened for 7 days, cloud polling pauses automatically so your battery and API budget aren't wasted. Opening the app resumes it immediately.",
              },
              {
                title: "Check Low Power Mode & Background App Refresh",
                body: "Low Power Mode aggressively slows down iOS widget timelines. Your cached snapshot stays readable until normal power resumes.",
              },
              {
                title: "Check API keys or rate limits (401 / 429)",
                body: "For BYOK or data sources, an expired key (401) or rate limit (429) triggers an inline banner while keeping your last good numbers intact.",
              },
            ],
          },
        ],
      },
    ],
    faqs: [
      {
        q: "Do interactive button taps count against the WidgetKit background budget?",
        a: "No. Tapping +1, Undo, a toggle, or a checklist row executes directly and refreshes that widget right away.",
      },
      {
        q: "Will a stale widget erase my data or go blank?",
        a: "No. AI Widget Maker always keeps your last valid cached snapshot visible so a rate limit, timeout, or locked phone never blanks out your Home Screen.",
      },
    ],
    relatedLinks: [
      { label: "Full Support FAQ", href: "/support/faq/" },
      { label: "Data sources & roadmap", href: "/data-sources/" },
      { label: "BYOK setup & error handling", href: "/byok/" },
    ],
  },

  /* ---------- 7. COMPARISON: CLAUDE iOS WIDGETS ---------- */
  {
    slug: "claude-ios-widgets-vs-ai-widget-maker",
    format: "comparison",
    title: "Claude iOS Widgets vs AI Widget Maker: Honest Comparison (2026)",
    shortTitle: "Claude iOS Widgets vs AI Widget Maker",
    description:
      "Side-by-side comparison of Anthropic's Claude iOS widgets beta and AI Widget Maker on pricing, subscriptions, background token usage, offline privacy, ChatGPT & BYOK support, and interactive templates.",
    kicker: "COMPARISON",
    readTime: "6 min read",
    updated: "2026-12-23",
    tldr: {
      label: "SHORT ANSWER",
      body: "Claude's built-in iOS widgets beta is convenient if you already pay for Claude Pro, Max, or Ultra and rely on Claude's cloud connectors. AI Widget Maker is built for everyone else — zero subscriptions, 142 free offline templates, native interactive taps that burn zero AI tokens, on-device Calendar & Reminders privacy, BYOK ($0 app fee), and a live remote MCP server that works with ChatGPT, Claude, and Gemini CLI.",
      meta: ["Updated Dec 2026", "Zero subscriptions", "Side-by-side table", "iPhone & iPad"],
    },
    verdict: {
      pickA: {
        name: "Pick AI Widget Maker if…",
        subtitle: "Best for zero subscriptions, offline taps & multi-AI flexibility",
        points: [
          "You want zero monthly subscription — 142 free offline templates, 5 starter AI credits, optional non-expiring packs ($1.99–$9.99), or BYOK at $0 app fee.",
          "You want local interactive widgets (+1, Undo, checklists, countdowns) that never burn AI tokens or pause after 7 days.",
          "You want on-device read-only Apple Calendar & Reminders that stay private on your iPhone.",
          "You want to design widgets in any language with ChatGPT (Plugin), Claude (Connector), Gemini (Custom MCP), or in-app AI.",
        ],
      },
      pickB: {
        name: "Pick Claude iOS Widgets if…",
        subtitle: "Best if you already pay for Claude Pro, Max, or Ultra",
        points: [
          "You already subscribe to Claude Pro ($20/mo), Max ($100/mo), or Ultra ($200/mo).",
          "You want widgets pulling live data directly from Claude's cloud connectors.",
          "You also want Android 12+ widget support inside the same Claude app.",
        ],
      },
    },
    sections: [
      {
        id: "comparison-table",
        heading: "Side-by-side comparison",
        blocks: [
          {
            type: "table",
            rowHeader: "Feature",
            caption:
              "Key differences across subscriptions, background token usage, privacy, AI provider support, and interactivity.",
            columns: ["AI Widget Maker", "Claude iOS Widgets (Beta)"],
            rows: [
              {
                label: "Subscription required",
                values: [
                  "None — zero subscriptions",
                  "Yes — Claude Pro ($20/mo), Max ($100/mo), or Ultra ($200/mo)",
                ],
              },
              {
                label: "Free tier experience",
                values: [
                  "142 offline templates + 5 starter credits + BYOK + MCP import",
                  "Not available on Claude Free",
                ],
              },
              {
                label: "Background token / usage drain",
                values: [
                  "Zero tokens for local interactive widgets",
                  "Counts against Claude plan usage limits (up to 30 queries/day)",
                ],
              },
              {
                label: "7-day inactivity pause",
                values: [
                  "Never pauses — runs natively on-device",
                  "Pauses background refresh if Claude isn't opened for 7 days",
                ],
              },
              {
                label: "AI providers supported",
                values: [
                  "In-app AI, BYOK (OpenAI, Anthropic, Gemini) & Remote MCP",
                  "Claude only",
                ],
              },
              {
                label: "ChatGPT & Gemini workflows",
                values: [
                  "Yes — ChatGPT Plugin, Claude Connector & Gemini Custom MCP",
                  "No",
                ],
              },
              {
                label: "On-device Apple Calendar & Reminders",
                values: [
                  "Yes — read-only on your iPhone, never uploaded",
                  "Via cloud connectors only",
                ],
              },
              {
                label: "Native interactive Home Screen taps",
                values: [
                  "Counters, +1/Undo, checklists, toggles & state pickers",
                  "Dynamic links & connector actions",
                ],
              },
              {
                label: "Platforms",
                values: [
                  "Native iPhone & iPad (SwiftUI + WidgetKit)",
                  "iPhone, iPad & Android 12+",
                ],
              },
              {
                label: "Template library",
                values: [
                  "142 free ready-to-use templates",
                  "Chat-generated from scratch",
                ],
              },
            ],
          },
        ],
      },
      {
        id: "pricing-and-tokens",
        heading: "Subscriptions & background token usage",
        blocks: [
          {
            type: "prose",
            paragraphs: [
              "Anthropic's built-in Claude iOS widgets beta charges no separate add-on fee, but it requires an active paid tier — Claude Pro ($20/mo, or $17/mo billed annually), Max ($100/mo), or Ultra ($200/mo). Every build, edit, and background data refresh (up to 30 queries per day per device) also counts against your plan's usage allowance, and background updates pause if you don't open Claude for 7 consecutive days.",
              "AI Widget Maker takes the opposite approach: zero subscriptions, zero auto-renewals, and zero usage drain on your Home Screen. All 142 templates, on-device Calendar & Reminders, and remote MCP imports are free forever. Hosted in-app AI includes 9 free starter credits via anonymous Sign in with Apple, with optional non-expiring packs ($1.99 for 60, $4.99 for 240, or $9.99 for 800 credits) — or plug in your own OpenAI, Anthropic, or Google Gemini API key (BYOK) at $0 app fee.",
              "Because AI Widget Maker compiles your generated layout into a validated native SwiftUI & WidgetKit spec, local interactive taps (+1, Undo, checklists, toggles, countdowns) execute directly on your iPhone with zero AI calls, zero background tokens, and no \"Usage limit reached\" screens.",
            ],
          },
        ],
      },
      {
        id: "live-interactive-examples",
        heading: "Try native zero-token widgets right now",
        blocks: [
          {
            type: "prose",
            paragraphs: [
              "Test real interactive widgets from the 142-template catalog below. Every tap updates locally and instantly on iPhone & iPad — no background AI query required and no inactivity pause.",
            ],
          },
          {
            type: "widget",
            templateId: "hab-water-ring",
            showSizeSwitcher: true,
            caption: "Hydration Ring — tap +1 and switch Small, Medium, and Large.",
          },
          {
            type: "widgetGrid",
            items: [
              {
                templateId: "pro-pomodoro",
                badge: "Zero tokens",
                bestFor: "One-tap deep focus blocks that run fully offline",
              },
              {
                templateId: "fun-pet-fed",
                badge: "Interactive",
                bestFor: "Shared meal checklist so nobody double-feeds your pet",
              },
            ],
          },
        ],
      },
      {
        id: "use-both-together",
        heading: "Can you use Claude AND AI Widget Maker together?",
        blocks: [
          {
            type: "prose",
            paragraphs: [
              "Yes — you don't have to pick just one. AI Widget Maker exposes a live, no-auth remote MCP server that connects directly to Claude (Connector), ChatGPT (Plugin), and Gemini (Custom MCP). Describe the widget you want in chat in any language, iterate until it looks right, and tap the one-tap Universal Link to save it permanently on your iPhone or iPad.",
              "Temporary MCP draft links expire automatically after 24 hours, and once imported your widget runs natively on-device forever — zero API keys and zero ongoing token usage.",
            ],
          },
          {
            type: "callout",
            tone: "tip",
            title: "Remote MCP Endpoint",
            body: "Claude: Settings → Connectors → Add custom connector · ChatGPT: Settings → Apps & Connectors · Auth: None. Need click-by-click steps? See aiwidgetmaker.app/claude or aiwidgetmaker.app/chatgpt.",
            copyValue: "https://aiwidgetmaker.app/mcp",
            copyLabel: "Copy MCP URL",
          },
        ],
      },
    ],
    faqs: [
      {
        q: "Is there a free alternative to Claude iOS widgets?",
        a: "Yes. AI Widget Maker is free to download with zero subscriptions, 142 free offline templates, 9 free starter AI credits, free remote MCP import, and Bring Your Own Key (BYOK) at $0 app fee forever.",
      },
      {
        q: "Do AI Widget Maker widgets burn AI tokens in the background?",
        a: "No. Local interactive widgets (counters, progress rings, checklists, toggles, and countdowns) run natively on your iPhone using SwiftUI and WidgetKit — zero AI tokens, zero query caps, and no 7-day inactivity pause.",
      },
      {
        q: "Can I make custom iPhone widgets with ChatGPT instead of Claude?",
        a: "Yes. AI Widget Maker works with ChatGPT (Plugin), Claude (Connector), and Gemini (Custom MCP) via https://aiwidgetmaker.app/mcp, as well as built-in AI and BYOK right inside the iOS app in any language.",
      },
      {
        q: "Does AI Widget Maker work offline?",
        a: "Yes. All 142 templates, manual editing, and local interactive widgets work completely offline on iPhone & iPad once created or imported.",
      },
    ],
    relatedLinks: [
      { label: "12 Best Claude iOS Widgets (prompts)", href: "/guides/best-claude-ios-widgets/" },
      { label: "Can ChatGPT make iPhone widgets?", href: "/guides/build-iphone-widgets-with-chatgpt/" },
      { label: "ChatGPT, Claude & Gemini MCP setup", href: "/plugins/" },
      { label: "Browse all 142 templates", href: "/gallery/" },
    ],
  },

  /* ---------- 8. SHOWCASE: 12 BEST CLAUDE iOS WIDGETS ---------- */
  {
    slug: "best-claude-ios-widgets",
    format: "showcase",
    title: "12 Best Claude iOS Widgets to Build (Live Previews & Prompts)",
    shortTitle: "12 Best Claude iOS Widgets",
    description:
      "The 12 best Claude iOS widget ideas for iPhone & iPad — interactive trackers, checklists, countdowns, and scoreboards with live tappable previews and copy-paste prompts (works on Claude Free too via MCP).",
    kicker: "SHOWCASE · 12 IDEAS",
    readTime: "7 min read",
    updated: "2026-12-24",
    tldr: {
      label: "TRY ALL 12 LIVE",
      body: "Every widget below is a live interactive preview you can tap right now. Copy any prompt into Claude's iOS widgets beta — or connect https://aiwidgetmaker.app/mcp to build and import all 12 on Claude Free with zero subscriptions and zero background token drain.",
      meta: ["12 live widgets", "Copy-paste prompts", "Works on Claude Free", "iPhone & iPad"],
    },
    sections: [
      {
        id: "habits-and-focus",
        heading: "Daily habits & deep focus",
        blocks: [
          {
            type: "prose",
            paragraphs: [
              "The best Claude iOS widgets solve a tiny action you repeat ten times a day — logging a cup of water, checking off a focus block, or reading ten pages before bed. Tap inside any live card below, then copy the prompt straight into Claude (or ChatGPT).",
            ],
          },
          {
            type: "prompts",
            items: [
              {
                templateId: "hab-water-ring",
                tag: "HABITS · SMALL",
                title: "Hydration Ring",
                prompt:
                  "Create a Small cobalt hydration ring widget tracking 8 cups of water per day with a live progress ring, +1 button, and Undo.",
                tip: "Works offline — zero AI tokens used when you tap +1.",
              },
              {
                templateId: "pro-pomodoro",
                tag: "FOCUS · SMALL",
                title: "Pomodoro Focus Blocks",
                prompt:
                  "Build a dark obsidian Pomodoro focus tracker showing completed 25-minute blocks out of 8 with a progress bar and a +1 button.",
              },
              {
                templateId: "hab-reading-pages",
                tag: "HABITS · MEDIUM",
                title: "Reading Goal Progress",
                prompt:
                  "Design a warm cream reading tracker widget toward a 100-page goal with a clean progress bar and +10 / +25 page quick-add buttons.",
              },
              {
                templateId: "aes-stoic-morning",
                tag: "AESTHETIC · MEDIUM",
                title: "Daily Stoic Quote",
                prompt:
                  "Make an editorial warm-paper quote widget showing a short Marcus Aurelius reminder with subtle typography and zero clutter.",
              },
            ],
          },
        ],
      },
      {
        id: "work-and-money",
        heading: "Productivity, goals & money",
        blocks: [
          {
            type: "prose",
            paragraphs: [
              "Keep your top three tasks, weekly reset checklist, or monthly budget right on your Home Screen — without handing your bank login or private calendar over to a cloud connector.",
            ],
          },
          {
            type: "prompts",
            items: [
              {
                templateId: "pro-top-three",
                tag: "PRODUCTIVITY · MEDIUM",
                title: "Top 3 Priorities",
                prompt:
                  "Build a clean minimal Top 3 Priorities checklist widget with tappable checkboxes and a live badge showing how many tasks remain.",
              },
              {
                templateId: "pro-weekly-review",
                tag: "PRODUCTIVITY · LARGE",
                title: "Weekly Review Checklist",
                prompt:
                  "Create a Large weekly reset checklist widget with 6 tappable rows, completion count, and a clean light surface.",
              },
              {
                templateId: "fin-budget-split",
                tag: "FINANCE · MEDIUM",
                title: "Monthly Budget Split",
                prompt:
                  "Make a slate monthly budget widget breaking spending into Fixed, Food, and Fun with a stacked bar, trend badge, and quick-add buttons.",
              },
              {
                templateId: "pro-mrr-spark",
                tag: "PRODUCTIVITY · SMALL",
                title: "MRR Sparkline",
                prompt:
                  "Design a sleek obsidian metric widget showing monthly revenue with a lime sparkline graph and percentage delta badge.",
              },
            ],
          },
        ],
      },
      {
        id: "fun-and-countdowns",
        heading: "Scoreboards, countdowns & everyday life",
        blocks: [
          {
            type: "prose",
            paragraphs: [
              "Some of the most fun AI-generated widgets are the hyper-specific ones you would never find in a generic widget pack — a court-side pickleball scoreboard, a shared pet-feeding log, or a clean weekend countdown.",
            ],
          },
          {
            type: "prompts",
            items: [
              {
                templateId: "fun-pickleball",
                tag: "FUN & SOCIAL · MEDIUM",
                title: "Pickleball Scoreboard",
                prompt:
                  "Create a bright lime pickleball scoreboard widget with separate Wins and Losses counters, win percentage, and a one-tap Undo button.",
              },
              {
                templateId: "cnt-friday",
                tag: "COUNTDOWN · SMALL",
                title: "Weekend Hype Countdown",
                prompt:
                  "Build a bold berry countdown widget counting down to Friday with a compact progress bar and energetic typography.",
              },
              {
                templateId: "fin-savings-jar",
                tag: "FINANCE · SMALL",
                title: "Savings Jar Goal",
                prompt:
                  "Make a warm cream savings jar widget tracking progress toward a $1,000 goal with a +$50 quick-add button and progress bar.",
              },
              {
                templateId: "fun-pet-fed",
                tag: "FUN & SOCIAL · MEDIUM",
                title: "Did I Feed Mochi?",
                prompt:
                  "Design a warm cream pet meal tracker widget with tappable Breakfast, Dinner, and Treats checkboxes so nobody double-feeds the pet.",
              },
            ],
          },
        ],
      },
      {
        id: "run-without-token-drain",
        heading: "How to run these on Claude Free (with zero token drain)",
        blocks: [
          {
            type: "prose",
            paragraphs: [
              "Anthropic's built-in Claude iOS widgets beta requires a paid Pro ($20/mo), Max ($100/mo), or Ultra ($200/mo) plan, counts background refreshes against your usage cap (up to 30 queries per day), and pauses updates if you don't open Claude for 7 days.",
              "Connect AI Widget Maker's free remote MCP server below to build any of these 12 widgets in any language using Claude (Connector), ChatGPT (Plugin), or Gemini (Custom MCP) — then tap once to save them permanently on your iPhone or iPad. Once imported, every local widget runs natively in SwiftUI & WidgetKit completely offline with zero token drain and zero subscriptions. All 12 are also included ready-made inside the app's 142 free templates.",
            ],
          },
          {
            type: "callout",
            tone: "tip",
            title: "Free Remote MCP Endpoint for Claude, ChatGPT & Gemini",
            body: "Claude: Settings → Connectors → Add custom connector · ChatGPT: Settings → Apps & Connectors · Auth: None. Need click-by-click steps? See aiwidgetmaker.app/claude or aiwidgetmaker.app/chatgpt.",
            copyValue: "https://aiwidgetmaker.app/mcp",
            copyLabel: "Copy MCP URL",
          },
        ],
      },
    ],
    faqs: [
      {
        q: "What are the best Claude iOS widgets to build first?",
        a: "Daily one-tap trackers (like Hydration Ring and Pomodoro Focus Blocks), a Top 3 Priorities checklist, a Pickleball Scoreboard, and a clean countdown widget are the fastest to use every single day — and all 12 previews above work directly on your Home Screen.",
      },
      {
        q: "Can I build these widgets on Claude Free?",
        a: "Not with Anthropic's built-in beta (which requires Pro, Max, or Ultra). However, you can connect AI Widget Maker's free MCP URL (https://aiwidgetmaker.app/mcp) or pick all 12 directly from the 142 free offline templates inside AI Widget Maker with zero subscriptions.",
      },
      {
        q: "Do interactive widgets use Claude tokens when I tap them?",
        a: "No when imported into AI Widget Maker. Local counters, checklists, progress rings, and countdowns execute natively on your iPhone via SwiftUI & WidgetKit — zero AI tokens, zero query limits, and no 7-day inactivity pause.",
      },
      {
        q: "Can I use the same prompts in ChatGPT?",
        a: "Yes. Every prompt on this page works in any language inside ChatGPT (Plugin), Claude (Connector), Gemini (Custom MCP), or directly inside AI Widget Maker.",
      },
    ],
    relatedLinks: [
      { label: "Claude iOS Widgets vs AI Widget Maker", href: "/guides/claude-ios-widgets-vs-ai-widget-maker/" },
      { label: "Can ChatGPT make iPhone widgets?", href: "/guides/build-iphone-widgets-with-chatgpt/" },
      { label: "Browse all 142 templates", href: "/gallery/" },
      { label: "ChatGPT, Claude & Gemini MCP setup", href: "/plugins/" },
    ],
  },
];

export const GUIDE_BY_SLUG = new Map(GUIDES.map((g) => [g.slug, g]));
