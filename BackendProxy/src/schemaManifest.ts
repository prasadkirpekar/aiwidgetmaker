// Single-source Draft 2020-12 JSON Schema & runtime capability manifest for AI Widget Maker.
// Mirrors SharedKit WidgetSpec, WidgetLayoutShell, WidgetComputedExpression, and WidgetSpecValidator.

import { SIZE_PROFILES } from "./designCheck";
import { THEME_SWATCHES, VALID_THEMES } from "./themes";
import {
  VALID_ACTION_TYPES,
  VALID_COLORS,
  VALID_COMPUTED_OPS,
  VALID_FONTS,
  VALID_LAYOUT_SHELLS,
  VALID_LAYOUT_SLOTS,
  VALID_NODE_TYPES,
  VALID_TEXT_STYLES,
} from "./validate";

export const SCHEMA_VERSION = 1 as const;

export const LAYOUT_SHELL_GUIDES: Record<string, string> = {
  heroMetric:
    "Kicker header + bold hero metric (with optional side secondary on Medium) + bottom actions & footer.",
  splitRing:
    "Header + primary metric left / progress ring right + optional divider on Large + bottom actions & footer.",
  chartCard:
    "Header + metric (inline footer on Medium) + barChart/sparkline/heatmap secondary + bottom actions.",
  checklistCard:
    "Header + optional progress summary secondary + interactive checklist primary + bottom actions & footer.",
  countdownHero:
    "Header + big countdown/date primary + optional milestone/secondary + bottom actions & footer.",
  custom:
    "Bespoke rootNode layout (use for specialized boards like transit delays or multi-panel dashboards).",
};

export function buildCapabilityManifest() {
  return {
    schemaVersion: SCHEMA_VERSION,
    $id: "https://aiwidgetmaker.app/schema/widget-v1.json",
    limits: {
      maxTitleChars: 32,
      maxDepth: 6,
      maxNodes: 40,
      maxComponents: 16,
      maxComputed: 12,
      maxComputedDepth: 6,
      maxComputedNodes: 24,
      maxComputedArgs: 6,
      minFontPoints: 11,
    },
    layouts: Array.from(VALID_LAYOUT_SHELLS).map((name) => ({
      name,
      guide: LAYOUT_SHELL_GUIDES[name] ?? "",
    })),
    slots: Array.from(VALID_LAYOUT_SLOTS),
    computedOps: Array.from(VALID_COMPUTED_OPS),
    nodes: Array.from(VALID_NODE_TYPES),
    actions: Array.from(VALID_ACTION_TYPES),
    textStyles: Array.from(VALID_TEXT_STYLES),
    themes: Array.from(VALID_THEMES),
    themeSwatches: THEME_SWATCHES,
    colors: Array.from(VALID_COLORS),
    fonts: Array.from(VALID_FONTS),
    sizeProfiles: SIZE_PROFILES,
  };
}

export function buildWidgetJsonSchema() {
  return {
    $schema: "https://json-schema.org/draft/2020-12/schema",
    $id: "https://aiwidgetmaker.app/schema/widget-v1.json",
    title: "AI Widget Maker WidgetSpec v1",
    description:
      "Fail-closed declarative widget document with safe computed expressions and designer layout shells. Never contains executable code.",
    type: "object",
    required: ["schemaVersion", "title"],
    anyOf: [
      { required: ["rootNode"] },
      { required: ["layout", "slots"] },
    ],
    additionalProperties: false,
    properties: {
      schemaVersion: { const: SCHEMA_VERSION },
      id: { type: "string", minLength: 1, maxLength: 64 },
      title: { type: "string", minLength: 1, maxLength: 32 },
      kind: { enum: ["meeting", "launch", "pickleball", "water", "github", "custom"] },
      surfaceTheme: { enum: Array.from(VALID_THEMES) },
      backgroundGradientTo: { enum: Array.from(VALID_THEMES) },
      accentColor: { enum: Array.from(VALID_COLORS) },
      typographyScale: { enum: ["normal", "large"] },
      fontDesign: { enum: Array.from(VALID_FONTS) },
      customBgHex: { type: "string", pattern: "^#[0-9A-Fa-f]{6}$" },
      customBgEndHex: { type: "string", pattern: "^#[0-9A-Fa-f]{6}$" },
      customInkHex: { type: "string", pattern: "^#[0-9A-Fa-f]{6}$" },
      gradientDirection: { enum: ["vertical", "diagonal", "horizontal", "radial"] },
      borderStyle: { enum: ["none", "thin", "bold", "inset", "glow"] },
      backgroundPattern: { enum: ["none", "dots", "grid", "stripes"] },
      preferredFamily: { enum: ["small", "medium", "large"] },
      showProgress: { type: "boolean" },
      confirmWriteActions: { type: "boolean" },
      allowRoundedLocation: { type: "boolean" },
      pauseAfter7DaysInactive: { type: "boolean" },
      allowedDomains: { type: "array", items: { type: "string" } },
      refreshPolicy: { type: "object" },
      dataSourceBindings: { type: "array", items: { type: "object" } },
      accessorySummary: {
        type: "object",
        required: ["title"],
        properties: {
          title: { type: "string", minLength: 1, maxLength: 40 },
          titleBindKey: { type: "string" },
          subtitle: { type: "string" },
          subtitleBindKey: { type: "string" },
          sfSymbol: { type: "string", pattern: "^[A-Za-z0-9._-]{1,64}$" },
        },
        additionalProperties: false,
      },
      computed: {
        type: "object",
        maxProperties: 12,
        propertyNames: { pattern: "^[A-Za-z][A-Za-z0-9_]{0,31}$" },
        additionalProperties: { $ref: "#/$defs/computedExpr" },
      },
      layout: { enum: Array.from(VALID_LAYOUT_SHELLS) },
      slots: {
        type: "object",
        additionalProperties: false,
        properties: {
          header: { $ref: "#/$defs/node" },
          primary: { $ref: "#/$defs/node" },
          secondary: { $ref: "#/$defs/node" },
          actions: { $ref: "#/$defs/node" },
          footer: { $ref: "#/$defs/node" },
        },
      },
      components: {
        type: "object",
        maxProperties: 16,
        propertyNames: { pattern: "^[A-Za-z][A-Za-z0-9_-]{0,39}$" },
        additionalProperties: { $ref: "#/$defs/node" },
      },
      rootNode: { $ref: "#/$defs/node" },
    },
    $defs: {
      computedValue: {
        oneOf: [
          { type: ["number", "boolean", "null"] },
          { type: "string", maxLength: 64 },
          {
            type: "object",
            required: ["$bind"],
            additionalProperties: false,
            properties: { $bind: { type: "string", minLength: 1, maxLength: 80 } },
          },
          {
            type: "object",
            required: ["$expr"],
            additionalProperties: false,
            properties: { $expr: { $ref: "#/$defs/computedExpr" } },
          },
        ],
      },
      computedExpr: {
        type: "object",
        required: ["op", "args"],
        additionalProperties: false,
        properties: {
          op: { enum: Array.from(VALID_COMPUTED_OPS) },
          args: { type: "array", maxItems: 6, items: { $ref: "#/$defs/computedValue" } },
        },
      },
      node: {
        type: "object",
        required: ["type"],
        properties: {
          type: { enum: Array.from(VALID_NODE_TYPES) },
        },
        additionalProperties: true,
      },
    },
  };
}
