// Shared valid fixtures and conformance vectors used by both `bun run export-schema` and `bun test`.
import type { Capabilities, Spec, WidgetAction } from "../schema";
import { applyAction, evaluateDerived, initialState, interpolate } from "../runtime";

export const FIXED_NOW = new Date("2026-12-24T00:00:00.000Z");

export type FixtureDef = {
  id: string;
  mode: "build" | "edit";
  prompt: string;
  capabilities?: Capabilities;
  spec: Spec;
};

export const VALID_FIXTURES: FixtureDef[] = [
  {
    id: "01-tozai-manual",
    mode: "build",
    prompt: "Build a widget to track Tozai line train delays",
    spec: {
      format: 2,
      id: "w-tozai",
      title: "Tozai Line Delay",
      family: "medium",
      style: {
        theme: "cobalt",
        gradientTo: "plum",
        gradientDirection: "diagonal",
        accent: "amber",
        font: "geometric",
        border: "thin",
      },
      state: [{ key: "delayMin", type: "number", initial: 0, min: 0, max: 60 }],
      derived: [
        {
          key: "status",
          expr: {
            op: "if",
            args: [{ op: "gte", args: [{ ref: "delayMin" }, 1] }, "Delayed", "On time"],
          },
        },
      ],
      sources: [],
      layout: {
        shell: "heroMetric",
        slots: {
          header: {
            type: "hStack",
            children: [
              { type: "icon", name: "train", color: "amber", chip: true },
              { type: "text", content: "TOZAI LINE", style: "kicker", color: "amber" },
              { type: "spacer" },
              { type: "badge", label: "{status}", color: "amber" },
            ],
          },
          primary: { type: "text", content: "{delayMin} min", style: "metric" },
          actions: { type: "stepper", value: "delayMin", step: 1, unit: "min", color: "amber" },
        },
      },
    },
  },
  {
    id: "02-hydration-splitring",
    mode: "build",
    prompt: "Daily water tracker with quick add buttons",
    spec: {
      format: 2,
      id: "w-water-v2",
      title: "Daily Hydration",
      family: "medium",
      style: {
        theme: "emerald",
        gradientTo: "teal",
        gradientDirection: "vertical",
        accent: "mint",
        font: "rounded",
      },
      state: [
        { key: "ml", type: "number", initial: 1250, min: 0, max: 4000 },
        { key: "goal", type: "number", initial: 2000, min: 100, max: 6000 },
      ],
      derived: [
        {
          key: "remaining",
          expr: { op: "max", args: [0, { op: "sub", args: [{ ref: "goal" }, { ref: "ml" }] }] },
        },
        {
          key: "statusText",
          expr: {
            op: "if",
            args: [
              { op: "gte", args: [{ ref: "ml" }, { ref: "goal" }] },
              "Goal reached!",
              { op: "concat", args: [{ ref: "remaining" }, " ml left"] },
            ],
          },
        },
      ],
      sources: [],
      layout: {
        shell: "splitRing",
        slots: {
          header: {
            type: "hStack",
            spacing: 6,
            children: [
              { type: "icon", name: "drop", size: 13, color: "mint", chip: true },
              { type: "text", content: "HYDRATION", style: "kicker", color: "mint" },
              { type: "spacer" },
              { type: "actionButton", label: "Undo", tone: "undoPill", action: { type: "undo" } },
            ],
          },
          primary: {
            type: "vStack",
            spacing: 2,
            align: "leading",
            children: [
              { type: "text", content: "{ml} ml", style: "metric", maxLines: 1 },
              { type: "text", content: "{statusText}", style: "caption", color: "muted", maxLines: 1 },
            ],
          },
          secondary: { type: "progressRing", value: "ml", goal: "goal", unit: "ml", color: "mint" },
          actions: { type: "quickAddRow", value: "ml", amounts: [250, 500], unit: "ml", color: "mint" },
        },
      },
      accessory: { title: "{ml} ml", subtitle: "{remaining} left", icon: "drop" },
    },
  },
  {
    id: "03-focus-chartcard",
    mode: "build",
    prompt: "Weekly focus hours bar chart",
    spec: {
      format: 2,
      id: "w-focus-chart",
      title: "Focus Hours",
      family: "medium",
      style: {
        theme: "slate",
        gradientTo: "obsidian",
        gradientDirection: "diagonal",
        accent: "cyan",
        font: "humanist",
        border: "thin",
      },
      state: [
        { key: "hours", type: "number", initial: 28.5, min: 0, max: 100 },
        { key: "daily", type: "series", initial: [3, 5, 4.5, 6, 4, 3.5, 2.5] },
        { key: "days", type: "list", initial: ["M", "T", "W", "T", "F", "S", "S"] },
      ],
      layout: {
        shell: "chartCard",
        slots: {
          header: {
            type: "hStack",
            spacing: 6,
            children: [
              { type: "icon", name: "chart-bar", size: 13, color: "cyan", chip: true },
              { type: "text", content: "WEEKLY FOCUS", style: "kicker", color: "cyan" },
            ],
          },
          primary: { type: "text", content: "{hours} hrs", style: "metric", maxLines: 1 },
          secondary: {
            type: "barChart",
            values: "daily",
            labels: "days",
            maxBars: 7,
            color: "cyan",
            highlightColor: "amber",
          },
        },
      },
    },
  },
  {
    id: "04-morning-checklistcard",
    mode: "build",
    prompt: "Morning ritual checklist",
    spec: {
      format: 2,
      id: "w-morning-v2",
      title: "Morning Ritual",
      family: "medium",
      style: {
        theme: "cream",
        custom: { bg: "#FBF7EE", bgEnd: "#F2EAD7", ink: "#1C1917" },
        gradientDirection: "vertical",
        accent: "teal",
        font: "rounded",
        border: "inset",
      },
      state: [
        {
          key: "habits",
          type: "checklist",
          initial: [
            { label: "Hydrate", done: true },
            { label: "Mobility", done: true },
            { label: "Meditate", done: false },
            { label: "Top 3 Plan", done: false },
          ],
        },
      ],
      derived: [
        { key: "doneCount", expr: { op: "countDone", args: [{ ref: "habits" }] } },
        { key: "totalCount", expr: { op: "length", args: [{ ref: "habits" }] } },
      ],
      layout: {
        shell: "checklistCard",
        slots: {
          header: {
            type: "hStack",
            spacing: 6,
            children: [
              { type: "icon", name: "sun", size: 13, color: "amber", chip: true },
              { type: "text", content: "MORNING RITUAL", style: "kicker", color: "teal" },
              { type: "spacer" },
              { type: "badge", label: "{doneCount} of {totalCount}", color: "teal" },
            ],
          },
          secondary: {
            type: "dotMatrix",
            dots: 4,
            value: "doneCount",
            goal: "totalCount",
            color: "teal",
          },
          primary: { type: "checklist", items: "habits", checkedColor: "teal" },
        },
      },
    },
  },
  {
    id: "05-launch-countdownhero",
    mode: "build",
    prompt: "Launch countdown to Jan 14",
    spec: {
      format: 2,
      id: "w-launch-v2",
      title: "Launch Countdown",
      family: "medium",
      style: {
        theme: "berry",
        gradientTo: "plum",
        gradientDirection: "diagonal",
        accent: "amber",
        font: "geometric",
      },
      state: [{ key: "launchDate", type: "date", initial: "2027-01-14T00:00:00.000Z" }],
      derived: [{ key: "daysLeft", expr: { op: "daysUntil", args: [{ ref: "launchDate" }] } }],
      layout: {
        shell: "countdownHero",
        slots: {
          header: {
            type: "hStack",
            spacing: 6,
            children: [
              { type: "icon", name: "flag", size: 13, color: "amber", chip: true },
              { type: "text", content: "SHIP DAY", style: "kicker", color: "amber" },
              { type: "spacer" },
              { type: "badge", label: "{launchDate}", color: "amber" },
            ],
          },
          primary: { type: "text", content: "{daysLeft} days", style: "metric" },
          secondary: { type: "relativeDate", date: "launchDate", style: "relative", color: "muted" },
        },
      },
    },
  },
  {
    id: "06-espresso-stack",
    mode: "build",
    prompt: "Espresso dial-in lab with dose stepper and taste picker",
    spec: {
      format: 2,
      id: "w-espresso-v2",
      title: "Espresso Dial-In",
      family: "medium",
      style: {
        theme: "obsidian",
        custom: { bg: "#1A1412", bgEnd: "#29201B", ink: "#FAF5F0" },
        gradientDirection: "diagonal",
        accent: "amber",
        font: "mono",
        border: "thin",
      },
      state: [
        { key: "dose", type: "number", initial: 18, min: 14, max: 22 },
        { key: "taste", type: "choice", options: ["Sour", "Sweet", "Bitter"], initial: "Sweet" },
      ],
      derived: [{ key: "yieldG", expr: { op: "mul", args: [{ ref: "dose" }, 2] } }],
      layout: {
        shell: "stack",
        slots: {
          primary: {
            type: "vStack",
            spacing: 7,
            align: "leading",
            children: [
              {
                type: "hStack",
                spacing: 6,
                children: [
                  { type: "icon", name: "cup", size: 13, color: "amber", chip: true },
                  { type: "text", content: "DIAL-IN LAB", style: "kicker", color: "amber" },
                  { type: "spacer" },
                  { type: "badge", label: "1:2 Ratio", color: "amber" },
                ],
              },
              {
                type: "hStack",
                spacing: 10,
                children: [
                  {
                    type: "vStack",
                    spacing: 2,
                    align: "leading",
                    surface: "amber",
                    children: [
                      { type: "text", content: "{dose}g : {yieldG}g", style: "headline", maxLines: 1 },
                      { type: "text", content: "28s · 93°C", style: "caption", color: "muted" },
                    ],
                  },
                  {
                    type: "vStack",
                    spacing: 6,
                    align: "leading",
                    children: [
                      { type: "stepper", value: "dose", step: 0.5, unit: "g", color: "amber" },
                      { type: "statePicker", value: "taste", color: "mint" },
                    ],
                  },
                ],
              },
            ],
          },
        },
      },
    },
  },
  {
    id: "07-pickleball-scoregrid",
    mode: "build",
    prompt: "Pickleball scoreboard with Wins, Losses and Undo",
    spec: {
      format: 2,
      id: "w-pickleball-v2",
      title: "Pickleball Score",
      family: "medium",
      style: { theme: "lime", accent: "green", font: "rounded" },
      state: [
        { key: "wins", type: "number", initial: 4, min: 0, max: 99 },
        { key: "losses", type: "number", initial: 2, min: 0, max: 99 },
      ],
      layout: {
        shell: "stack",
        slots: {
          primary: {
            type: "vStack",
            spacing: 8,
            align: "leading",
            children: [
              {
                type: "hStack",
                spacing: 6,
                children: [
                  { type: "icon", name: "pickleball", size: 13, color: "green", chip: true },
                  { type: "text", content: "PICKLEBALL", style: "kicker", color: "green" },
                  { type: "spacer" },
                  { type: "actionButton", label: "Undo", tone: "undoPill", action: { type: "undo" } },
                ],
              },
              {
                type: "scoreGrid",
                left: {
                  label: "Wins",
                  value: "wins",
                  color: "green",
                  action: { type: "increment", key: "wins", step: 1 },
                },
                right: {
                  label: "Losses",
                  value: "losses",
                  color: "coral",
                  action: { type: "increment", key: "losses", step: 1 },
                },
              },
            ],
          },
        },
      },
    },
  },
  {
    id: "08-calendar-meeting",
    mode: "build",
    prompt: "Morning calendar meeting brief with countdown and Join button",
    capabilities: {
      platform: "ios",
      sources: { calendar: "granted", reminders: "denied", health: "unavailable", weather: "available" },
      custom: [],
    },
    spec: {
      format: 2,
      id: "w-meeting-v2",
      title: "Meeting Prep",
      family: "medium",
      style: {
        theme: "cobalt",
        gradientTo: "slate",
        gradientDirection: "diagonal",
        accent: "cyan",
        font: "grotesk",
      },
      sources: [{ id: "cal", kind: "calendar", refresh: "15min" }],
      state: [
        { key: "meetingTitle", type: "text", initial: "Design Review", from: { source: "cal", field: "meetingTitle" } },
        { key: "inMinutes", type: "text", initial: "In 18m", from: { source: "cal", field: "inMinutes" } },
        { key: "meetingTime", type: "text", initial: "10:00 AM", from: { source: "cal", field: "meetingTime" } },
        { key: "eventCount", type: "number", initial: 3, from: { source: "cal", field: "eventCount" } },
      ],
      layout: {
        shell: "heroMetric",
        slots: {
          header: {
            type: "hStack",
            spacing: 6,
            children: [
              { type: "icon", name: "calendar", size: 13, color: "cyan", chip: true },
              { type: "text", content: "{inMinutes}", style: "kicker", color: "cyan" },
              { type: "spacer" },
              { type: "badge", label: "{eventCount} today", color: "cyan" },
            ],
          },
          primary: {
            type: "vStack",
            spacing: 2,
            align: "leading",
            children: [
              { type: "text", content: "{meetingTitle}", style: "headline", maxLines: 1 },
              { type: "text", content: "{meetingTime}", style: "caption", color: "muted", maxLines: 1 },
            ],
          },
          actions: {
            type: "hStack",
            spacing: 6,
            children: [
              { type: "actionButton", label: "Refresh", tone: "subtle", action: { type: "refresh" } },
              { type: "actionButton", label: "Join", tone: "primary", action: { type: "openURL", url: "https://meet.google.com/new" } },
            ],
          },
        },
      },
    },
  },
  {
    id: "09-custom-rest-transit",
    mode: "build",
    prompt: "Tozai line delay using my own transit API",
    capabilities: {
      platform: "ios",
      sources: { calendar: "denied", reminders: "denied", health: "unavailable", weather: "available" },
      custom: [
        {
          id: "myOdpt",
          kind: "rest",
          name: "Tokyo ODPT (My Key)",
          fields: [
            { name: "delayMin", type: "number" },
            { name: "statusText", type: "text" },
          ],
        },
      ],
    },
    spec: {
      format: 2,
      id: "w-odpt-custom",
      title: "Tozai Live",
      family: "medium",
      style: { theme: "sky", accent: "amber", font: "geometric" },
      sources: [{ id: "transit", kind: "myOdpt", refresh: "15min" }],
      state: [
        { key: "delayMin", type: "number", initial: 2, min: 0, max: 120, from: { source: "transit", field: "delayMin" } },
        { key: "statusText", type: "text", initial: "Minor delay", from: { source: "transit", field: "statusText" } },
      ],
      layout: {
        shell: "heroMetric",
        slots: {
          header: {
            type: "hStack",
            spacing: 6,
            children: [
              { type: "icon", name: "train", size: 13, color: "amber", chip: true },
              { type: "text", content: "TOZAI LIVE", style: "kicker", color: "amber" },
              { type: "spacer" },
              { type: "badge", label: "{statusText}", color: "amber" },
            ],
          },
          primary: { type: "text", content: "{delayMin} min", style: "metric" },
          actions: { type: "actionButton", label: "Refresh", tone: "subtle", action: { type: "refresh" } },
        },
      },
    },
  },
  {
    id: "10-small-counter",
    mode: "build",
    prompt: "Compact small coffee counter",
    spec: {
      format: 2,
      id: "w-coffee-sm",
      title: "Espresso Counter",
      family: "small",
      style: { theme: "amber", accent: "coral", font: "rounded" },
      state: [{ key: "cups", type: "number", initial: 2, min: 0, max: 12 }],
      layout: {
        shell: "heroMetric",
        slots: {
          header: {
            type: "hStack",
            spacing: 4,
            children: [
              { type: "icon", name: "cup", size: 12, color: "coral", chip: true },
              { type: "text", content: "COFFEE", style: "kicker", color: "coral" },
            ],
          },
          primary: { type: "text", content: "{cups} cups", style: "metric" },
          actions: {
            type: "actionButton",
            label: "+1 Cup",
            tone: "primary",
            action: { type: "increment", key: "cups", step: 1 },
          },
        },
      },
    },
  },
  {
    id: "11-large-habit-heatmap",
    mode: "build",
    prompt: "Large coding streak with heatmap and daily checklist",
    spec: {
      format: 2,
      id: "w-streak-lg",
      title: "Code Streak",
      family: "large",
      style: { theme: "slate", gradientTo: "cobalt", gradientDirection: "vertical", accent: "mint", font: "mono" },
      state: [
        { key: "streak", type: "number", initial: 14, min: 0, max: 365 },
        { key: "heat", type: "series", initial: [1, 2, 0, 3, 2, 4, 3, 2, 3, 4, 1, 2, 3, 4] },
        {
          key: "tasks",
          type: "checklist",
          initial: [
            { label: "Review PRs", done: true },
            { label: "Ship feature", done: false },
          ],
        },
      ],
      layout: {
        shell: "chartCard",
        slots: {
          header: {
            type: "hStack",
            spacing: 6,
            children: [
              { type: "icon", name: "code", size: 14, color: "mint", chip: true },
              { type: "text", content: "CODE STREAK", style: "kicker", color: "mint" },
              { type: "spacer" },
              { type: "badge", label: "{streak}d", color: "mint" },
            ],
          },
          primary: { type: "heatmap", values: "heat", columns: 7, color: "mint", maxIntensity: 4 },
          secondary: { type: "checklist", items: "tasks", checkedColor: "mint" },
        },
      },
    },
  },
];

export type ExpressionVector = {
  name: string;
  input: {
    now: string;
    state: Spec["state"];
    derived: NonNullable<Spec["derived"]>;
  };
  expected: Record<string, unknown>;
};

export function buildExpressionVectors(): ExpressionVector[] {
  const cases: Array<{
    name: string;
    state: Spec["state"];
    derived: NonNullable<Spec["derived"]>;
  }> = [
    { name: "add-integers", state: [{ key: "a", type: "number", initial: 4 }, { key: "b", type: "number", initial: 7 }], derived: [{ key: "r", expr: { op: "add", args: [{ ref: "a" }, { ref: "b" }] } }] },
    { name: "add-variadic", state: [], derived: [{ key: "r", expr: { op: "add", args: [1, 2, 3, 4] } }] },
    { name: "sub-positive", state: [{ key: "goal", type: "number", initial: 2000 }, { key: "ml", type: "number", initial: 1250 }], derived: [{ key: "r", expr: { op: "sub", args: [{ ref: "goal" }, { ref: "ml" }] } }] },
    { name: "mul-ratio", state: [{ key: "dose", type: "number", initial: 18 }], derived: [{ key: "r", expr: { op: "mul", args: [{ ref: "dose" }, 2] } }] },
    { name: "div-normal", state: [], derived: [{ key: "r", expr: { op: "div", args: [10, 4] } }] },
    { name: "div-by-zero", state: [], derived: [{ key: "r", expr: { op: "div", args: [10, 0] } }] },
    { name: "min-values", state: [], derived: [{ key: "r", expr: { op: "min", args: [9, 3, 7] } }] },
    { name: "max-clamp-zero", state: [], derived: [{ key: "r", expr: { op: "max", args: [0, -15] } }] },
    { name: "round-default", state: [], derived: [{ key: "r", expr: { op: "round", args: [3.6] } }] },
    { name: "round-2dp", state: [], derived: [{ key: "r", expr: { op: "round", args: [3.14159, 2] } }] },
    { name: "concat-mixed", state: [{ key: "n", type: "number", initial: 750 }], derived: [{ key: "r", expr: { op: "concat", args: [{ ref: "n" }, " ml left"] } }] },
    { name: "concat-decimal", state: [], derived: [{ key: "r", expr: { op: "concat", args: [1.5, " km"] } }] },
    { name: "concat-integer-format", state: [], derived: [{ key: "r", expr: { op: "concat", args: [2.0, " min"] } }] },
    { name: "coalesce-first-non-empty", state: [{ key: "a", type: "text", initial: "" }, { key: "b", type: "text", initial: "Fallback" }], derived: [{ key: "r", expr: { op: "coalesce", args: [{ ref: "a" }, { ref: "b" }] } }] },
    { name: "coalesce-skip-null", state: [], derived: [{ key: "r", expr: { op: "coalesce", args: [null, "", "OK"] } }] },
    { name: "if-true-branch", state: [{ key: "d", type: "number", initial: 5 }], derived: [{ key: "r", expr: { op: "if", args: [{ op: "gte", args: [{ ref: "d" }, 1] }, "Delayed", "On time"] } }] },
    { name: "if-false-branch", state: [{ key: "d", type: "number", initial: 0 }], derived: [{ key: "r", expr: { op: "if", args: [{ op: "gte", args: [{ ref: "d" }, 1] }, "Delayed", "On time"] } }] },
    { name: "length-checklist", state: [{ key: "c", type: "checklist", initial: [{ label: "A", done: true }, { label: "B", done: false }, { label: "C", done: true }] }], derived: [{ key: "r", expr: { op: "length", args: [{ ref: "c" }] } }] },
    { name: "length-text", state: [{ key: "s", type: "text", initial: "Tokyo" }], derived: [{ key: "r", expr: { op: "length", args: [{ ref: "s" }] } }] },
    { name: "length-series", state: [{ key: "arr", type: "series", initial: [1, 2, 3, 4] }], derived: [{ key: "r", expr: { op: "length", args: [{ ref: "arr" }] } }] },
    { name: "count-done", state: [{ key: "c", type: "checklist", initial: [{ label: "A", done: true }, { label: "B", done: false }, { label: "C", done: true }] }], derived: [{ key: "r", expr: { op: "countDone", args: [{ ref: "c" }] } }] },
    { name: "eq-true", state: [{ key: "mode", type: "text", initial: "Pro" }], derived: [{ key: "r", expr: { op: "eq", args: [{ ref: "mode" }, "Pro"] } }] },
    { name: "eq-false", state: [], derived: [{ key: "r", expr: { op: "eq", args: [1, 2] } }] },
    { name: "gte-equal", state: [], derived: [{ key: "r", expr: { op: "gte", args: [5, 5] } }] },
    { name: "lte-true", state: [], derived: [{ key: "r", expr: { op: "lte", args: [3, 5] } }] },
    { name: "and-true", state: [], derived: [{ key: "r", expr: { op: "and", args: [true, true] } }] },
    { name: "and-false", state: [], derived: [{ key: "r", expr: { op: "and", args: [true, false] } }] },
    { name: "or-true", state: [], derived: [{ key: "r", expr: { op: "or", args: [false, true] } }] },
    { name: "not-false", state: [], derived: [{ key: "r", expr: { op: "not", args: [false] } }] },
    { name: "exists-empty-string", state: [{ key: "t", type: "text", initial: "" }], derived: [{ key: "r", expr: { op: "exists", args: [{ ref: "t" }] } }] },
    { name: "exists-non-empty", state: [{ key: "t", type: "text", initial: "Hi" }], derived: [{ key: "r", expr: { op: "exists", args: [{ ref: "t" }] } }] },
    { name: "days-until-future", state: [{ key: "d", type: "date", initial: "2027-01-14T00:00:00.000Z" }], derived: [{ key: "r", expr: { op: "daysUntil", args: [{ ref: "d" }] } }] },
    { name: "days-until-past", state: [{ key: "d", type: "date", initial: "2026-12-20T00:00:00.000Z" }], derived: [{ key: "r", expr: { op: "daysUntil", args: [{ ref: "d" }] } }] },
    {
      name: "derived-dependency-order",
      state: [{ key: "x", type: "number", initial: 10 }],
      derived: [
        { key: "b", expr: { op: "mul", args: [{ ref: "a" }, 3] } },
        { key: "a", expr: { op: "add", args: [{ ref: "x" }, 5] } },
      ],
    },
  ];

  const baseShell = VALID_FIXTURES[0].spec;
  return cases.map((c) => {
    const spec: Spec = { ...baseShell, state: c.state, derived: c.derived };
    const st = initialState(spec);
    return {
      name: c.name,
      input: { now: FIXED_NOW.toISOString(), state: c.state, derived: c.derived },
      expected: evaluateDerived(spec, st.values, FIXED_NOW),
    };
  });
}

export type PlaceholderVector = {
  name: string;
  input: {
    template: string;
    values: Record<string, unknown>;
    derived: Record<string, unknown>;
    stateTypes?: Record<string, string>;
  };
  expected: string;
};

export function buildPlaceholderVectors(): PlaceholderVector[] {
  const cases: PlaceholderVector["input"][] = [
    { template: "{ml} ml", values: { ml: 1250 }, derived: {} },
    { template: "{ratio}x", values: { ratio: 1.5 }, derived: {} },
    { template: "{ratio}x", values: { ratio: 2.0 }, derived: {} },
    { template: "{ratio}x", values: { ratio: 3.14159 }, derived: {} },
    { template: "Due {d}", values: { d: "2027-01-14T00:00:00.000Z" }, derived: {}, stateTypes: { d: "date" } },
    { template: "Due {d}", values: { d: null }, derived: {}, stateTypes: { d: "date" } },
    { template: "Tags: {tags}", values: { tags: ["Work", "Urgent", "iOS"] }, derived: {} },
    { template: "Done {tasks}", values: { tasks: [{ label: "A", done: true }, { label: "B", done: false }, { label: "C", done: true }] }, derived: {} },
    { template: "Mode: {active}", values: { active: true }, derived: {} },
    { template: "Mode: {active}", values: { active: false }, derived: {} },
    { template: "Note: {note}", values: { note: null }, derived: {} },
    { template: "Missing {unknownKey}", values: {}, derived: {} },
    { template: "{a} → {b}", values: { a: "Tozai" }, derived: { b: "Otemachi" } },
    { template: "{v}", values: { v: "state" }, derived: { v: "derived" } },
    { template: "No placeholders here", values: { x: 1 }, derived: {} },
    { template: "{series}", values: { series: [1, 2.5, 3] }, derived: {} },
    { template: "{done} of {total}", values: {}, derived: { done: 2, total: 4 } },
  ];

  const names = [
    "integer-number",
    "one-decimal-number",
    "whole-float-as-int",
    "rounded-two-decimals",
    "iso-date-formatted",
    "null-date-dash",
    "list-comma-joined",
    "checklist-ratio",
    "flag-on",
    "flag-off",
    "null-value-dash",
    "unknown-token-preserved",
    "state-and-derived",
    "derived-overrides-state",
    "plain-literal",
    "series-comma-joined",
    "multiple-placeholders",
  ];

  return cases.map((input, i) => ({
    name: names[i],
    input,
    expected: interpolate(
      input.template,
      input.values as Record<string, never>,
      input.derived as Record<string, never>,
      input.stateTypes
    ),
  }));
}

export type ActionVector = {
  name: string;
  input: {
    state: Spec["state"];
    actions: WidgetAction[];
  };
  expected: {
    values: Record<string, unknown>;
    undoLength: number;
  };
};

export function buildActionVectors(): ActionVector[] {
  const cases: Array<{ name: string; state: Spec["state"]; actions: WidgetAction[] }> = [
    { name: "increment-basic", state: [{ key: "n", type: "number", initial: 2, min: 0, max: 10 }], actions: [{ type: "increment", key: "n", step: 3 }] },
    { name: "increment-clamp-max", state: [{ key: "n", type: "number", initial: 8, min: 0, max: 10 }], actions: [{ type: "increment", key: "n", step: 5 }] },
    { name: "increment-clamp-min", state: [{ key: "n", type: "number", initial: 1, min: 0, max: 10 }], actions: [{ type: "increment", key: "n", step: -5 }] },
    { name: "increment-wrap-high", state: [{ key: "n", type: "number", initial: 9, min: 0, max: 10 }], actions: [{ type: "increment", key: "n", step: 2, wrap: true }] },
    { name: "increment-wrap-low", state: [{ key: "n", type: "number", initial: 0, min: 0, max: 10 }], actions: [{ type: "increment", key: "n", step: -1, wrap: true }] },
    { name: "increment-noop-at-max", state: [{ key: "n", type: "number", initial: 10, min: 0, max: 10 }], actions: [{ type: "increment", key: "n", step: 1 }] },
    { name: "toggle-item-on", state: [{ key: "c", type: "checklist", initial: [{ label: "A", done: false }, { label: "B", done: true }] }], actions: [{ type: "toggleItem", key: "c", index: 0 }] },
    { name: "toggle-item-off", state: [{ key: "c", type: "checklist", initial: [{ label: "A", done: false }, { label: "B", done: true }] }], actions: [{ type: "toggleItem", key: "c", index: 1 }] },
    { name: "toggle-item-oob-noop", state: [{ key: "c", type: "checklist", initial: [{ label: "A", done: false }] }], actions: [{ type: "toggleItem", key: "c", index: 5 }] },
    { name: "toggle-flag-true", state: [{ key: "f", type: "flag", initial: false }], actions: [{ type: "toggleFlag", key: "f" }] },
    { name: "toggle-flag-twice", state: [{ key: "f", type: "flag", initial: false }], actions: [{ type: "toggleFlag", key: "f" }, { type: "toggleFlag", key: "f" }] },
    { name: "cycle-advance", state: [{ key: "m", type: "choice", options: ["Low", "Med", "High"], initial: "Low" }], actions: [{ type: "cycle", key: "m" }] },
    { name: "cycle-wrap", state: [{ key: "m", type: "choice", options: ["Low", "Med", "High"], initial: "High" }], actions: [{ type: "cycle", key: "m" }] },
    { name: "set-valid-option", state: [{ key: "m", type: "choice", options: ["Low", "Med", "High"], initial: "Low" }], actions: [{ type: "set", key: "m", value: "High" }] },
    { name: "set-invalid-noop", state: [{ key: "m", type: "choice", options: ["Low", "Med", "High"], initial: "Low" }], actions: [{ type: "set", key: "m", value: "Extreme" }] },
    { name: "undo-reverts-increment", state: [{ key: "n", type: "number", initial: 4, min: 0, max: 10 }], actions: [{ type: "increment", key: "n", step: 2 }, { type: "undo" }] },
    { name: "undo-empty-noop", state: [{ key: "n", type: "number", initial: 4 }], actions: [{ type: "undo" }] },
    { name: "non-mutating-refresh", state: [{ key: "n", type: "number", initial: 4 }], actions: [{ type: "refresh" }] },
  ];

  const baseShell = VALID_FIXTURES[0].spec;
  return cases.map((c) => {
    const spec: Spec = { ...baseShell, state: c.state };
    let st = initialState(spec);
    for (const act of c.actions) st = applyAction(spec, st, act);
    return {
      name: c.name,
      input: { state: c.state, actions: c.actions },
      expected: { values: st.values, undoLength: st.undo.length },
    };
  });
}
