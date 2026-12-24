import { z } from "zod";

export const KEY_PATTERN = /^[a-zA-Z][a-zA-Z0-9_]{0,31}$/;
export const HEX_COLOR_PATTERN = /^#[0-9A-Fa-f]{6}$/;
export const SPEC_ID_PATTERN = /^[a-z][a-z0-9-]{2,47}$/;

export const KeySchema = z
  .string()
  .regex(KEY_PATTERN)
  .describe("Identifier matching ^[a-zA-Z][a-zA-Z0-9_]{0,31}$.");

export const HexColorSchema = z
  .string()
  .regex(HEX_COLOR_PATTERN)
  .describe("Six-digit hex color string #RRGGBB.");

export const ThemeTokenSchema = z
  .enum([
    "adaptive",
    "obsidian",
    "slate",
    "cream",
    "cobalt",
    "berry",
    "lime",
    "teal",
    "sky",
    "amber",
    "plum",
    "emerald",
  ])
  .describe("Surface background theme token.");

export const ColorTokenSchema = z
  .enum([
    "ink",
    "muted",
    "accent",
    "blue",
    "indigo",
    "purple",
    "pink",
    "coral",
    "red",
    "orange",
    "amber",
    "yellow",
    "lime",
    "green",
    "mint",
    "teal",
    "cyan",
  ])
  .describe("Semantic foreground/accent color token.");

export const FontTokenSchema = z
  .enum([
    "system",
    "rounded",
    "serif",
    "mono",
    "geometric",
    "humanist",
    "grotesk",
    "editorial",
    "typewriter",
    "engraved",
    "elegant",
  ])
  .describe("Cross-platform semantic font style token.");

export const GradientDirectionSchema = z
  .enum(["vertical", "diagonal", "horizontal", "radial"])
  .describe("Gradient direction when gradientTo or custom.bgEnd is set.");

export const BorderStyleSchema = z
  .enum(["none", "thin", "bold", "inset", "glow"])
  .describe("Widget outer border style.");

export const PatternTokenSchema = z
  .enum(["none", "dots", "grid", "stripes"])
  .describe("Subtle background pattern overlay.");

export const TypeScaleSchema = z
  .enum(["normal", "large"])
  .describe("Global typography scale factor.");

export const FamilySchema = z
  .enum(["small", "medium", "large"])
  .describe("Size hint (small ~158x158 / 2x2, medium ~338x158 / 4x2, large ~338x345 / 4x4).");

export const TextStyleSchema = z
  .enum(["caption", "kicker", "body", "headline", "metric"])
  .describe("Semantic text style token.");

export const ButtonToneSchema = z
  .enum(["whitePill", "primary", "subtle", "undoPill"])
  .describe("Action button visual style.");

export const GaugeStyleSchema = z
  .enum(["arc", "linear"])
  .describe("Gauge visual style.");

export const DateStyleSchema = z
  .enum(["relative", "timer", "offset"])
  .describe("Relative date display style.");

export const ImageFitSchema = z
  .enum(["fill", "fit"])
  .describe("Image content scaling mode.");

export const RefreshCadenceSchema = z
  .enum(["15min", "30min", "hourly", "daily", "manual"])
  .describe("Best-effort background refresh cadence.");

export const StackAlignSchema = z
  .enum(["leading", "center", "trailing"])
  .describe("Cross-axis alignment inside stack containers.");

export const ShellSchema = z
  .enum([
    "heroMetric",
    "splitRing",
    "chartCard",
    "checklistCard",
    "countdownHero",
    "stack",
  ])
  .describe(
    "Layout shell. Use 'stack' for a free-form tree inside slots.primary only; other shells place named slots automatically."
  );

export const StateTypeSchema = z
  .enum([
    "number",
    "text",
    "flag",
    "choice",
    "date",
    "list",
    "series",
    "checklist",
  ])
  .describe("Typed state value kind.");

export type ThemeToken = z.infer<typeof ThemeTokenSchema>;
export type ColorToken = z.infer<typeof ColorTokenSchema>;
export type FontToken = z.infer<typeof FontTokenSchema>;
export type Family = z.infer<typeof FamilySchema>;
export type TextStyle = z.infer<typeof TextStyleSchema>;
export type ButtonTone = z.infer<typeof ButtonToneSchema>;
export type Shell = z.infer<typeof ShellSchema>;
export type StateType = z.infer<typeof StateTypeSchema>;
