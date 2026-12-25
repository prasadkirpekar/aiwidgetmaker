import { z } from "zod";
import { DerivedDeclSchema } from "./expr";
import { IconNameSchema } from "./icons";
import { NodeSchema } from "./nodes";
import { SourceDeclSchema } from "./sources";
import { StateDeclSchema } from "./state";
import {
  BorderStyleSchema,
  ColorValueSchema,
  FamilySchema,
  FontTokenSchema,
  GradientDirectionSchema,
  HexColorSchema,
  KeySchema,
  NumOperandSchema,
  PatternTokenSchema,
  SPEC_ID_PATTERN,
  ThemeTokenSchema,
  TypeScaleSchema,
  type Shell,
} from "./tokens";

export const CustomPaletteSchema = z
  .object({
    bg: HexColorSchema.optional().describe("Custom background start hex color."),
    bgEnd: HexColorSchema.optional().describe("Custom background end hex color."),
    bgStops: z
      .array(HexColorSchema)
      .min(2)
      .max(4)
      .optional()
      .describe("Optional multi-stop gradient hex colors (2..4 stops)."),
    bgAngle: z
      .number()
      .min(0)
      .max(360)
      .optional()
      .describe("Optional gradient angle in degrees (0=top->bottom, 90=left->right)."),
    ink: HexColorSchema.optional().describe("Custom primary ink hex color."),
    accent: HexColorSchema.optional().describe("Custom accent hex color override."),
  })
  .describe("Optional custom palette hex overrides.");

export const StyleSchema = z
  .object({
    theme: ThemeTokenSchema,
    gradientTo: ThemeTokenSchema.optional().describe("Optional secondary gradient theme."),
    gradientDirection: GradientDirectionSchema.optional(),
    accent: ColorValueSchema.optional().describe("Primary accent color token or #RRGGBB hex."),
    font: FontTokenSchema.optional().describe("Semantic font style."),
    custom: CustomPaletteSchema.optional(),
    border: BorderStyleSchema.optional(),
    pattern: PatternTokenSchema.optional(),
    typeScale: TypeScaleSchema.optional(),
  })
  .describe("Visual theme, typography, gradient, and border styling.");

export const LayoutSlotsSchema = z
  .object({
    header: NodeSchema.optional().describe("Top row (kicker, icon chip, status badge, or Undo pill)."),
    primary: NodeSchema.describe("Primary content node (required). For shell 'stack', put the full tree here."),
    secondary: NodeSchema.optional().describe("Secondary band (ring, chart, calendar, or dotMatrix)."),
    actions: NodeSchema.optional().describe("Interactive control row (stepper, quickAddRow, actionButton, statePicker)."),
    footer: NodeSchema.optional().describe("Optional subtle footer line."),
  })
  .describe("Named content slots placed by the layout shell.");

export const StackLayoutSlotsSchema = z
  .looseObject({
    primary: NodeSchema.describe("Full free-form node tree for stack shell. Do NOT include header, secondary, actions, or footer on 'stack'."),
  })
  .describe("Slot container for 'stack' shell — ONLY slots.primary is allowed.");

export const LayoutSchema: z.ZodType<{ shell: Shell; slots: LayoutSlots }> = z
  .discriminatedUnion("shell", [
    z
      .object({
        shell: z.literal("heroMetric"),
        slots: LayoutSlotsSchema,
      })
      .describe("Hero metric shell placing header, primary, secondary, actions, and footer."),
    z
      .object({
        shell: z.literal("splitRing"),
        slots: LayoutSlotsSchema,
      })
      .describe("Two-column shell placing header/primary/actions left and secondary ring right on medium."),
    z
      .object({
        shell: z.literal("chartCard"),
        slots: LayoutSlotsSchema,
      })
      .describe("Chart card shell pairing header+primary metric above secondary chart."),
    z
      .object({
        shell: z.literal("checklistCard"),
        slots: LayoutSlotsSchema,
      })
      .describe("Checklist shell rendering a compact 2x2 bento grid with optional dotMatrix."),
    z
      .object({
        shell: z.literal("countdownHero"),
        slots: LayoutSlotsSchema,
      })
      .describe("Countdown shell centering a hero relative countdown metric."),
    z
      .object({
        shell: z.literal("stack"),
        slots: StackLayoutSlotsSchema,
      })
      .describe("Free-form stack shell. ONLY slots.primary is allowed; put the entire vStack/hStack tree inside slots.primary."),
  ])
  .describe("Single unified widget layout model.") as unknown as z.ZodType<{ shell: Shell; slots: LayoutSlots }>;

export const AccessoryProgressSchema = z
  .object({
    value: KeySchema.describe("Numeric state/derived key for Lock Screen progress ring/bar."),
    goal: NumOperandSchema.describe("Numeric goal key OR positive literal."),
  })
  .describe("Optional Lock Screen circular/rectangular progress gauge.");

export const AccessorySchema = z
  .object({
    title: z.string().min(1).max(40).describe("Lock-screen accessory title; supports {key}."),
    subtitle: z.string().max(40).optional().describe("Optional accessory subtitle; supports {key}."),
    icon: IconNameSchema.optional(),
    progress: AccessoryProgressSchema.optional(),
  })
  .describe("Optional iOS lock-screen accessory summary.");

export const SpecSchema = z
  .object({
    format: z.literal(2).describe("Widget spec format version (always 2)."),
    id: z
      .string()
      .regex(SPEC_ID_PATTERN)
      .optional()
      .describe("Widget identifier (assigned/pinned by server on build/edit)."),
    title: z.string().min(1).max(32).describe("Human-readable widget title (1..32 chars)."),
    family: FamilySchema,
    style: StyleSchema,
    state: z
      .array(StateDeclSchema)
      .max(24)
      .describe("All typed widget state declarations (max 24)."),
    derived: z
      .array(DerivedDeclSchema)
      .max(12)
      .optional()
      .describe("Optional reactive derived expressions (max 12, acyclic)."),
    sources: z
      .array(SourceDeclSchema)
      .max(4)
      .optional()
      .describe("Optional live data sources (empty for manual widgets)."),
    layout: LayoutSchema,
    accessory: AccessorySchema.optional(),
  })
  .describe("Canonical Widget Engine v2 specification.");

export const DesignBriefSchema = z
  .object({
    palette: z.string().min(1).max(200).describe("Chosen palette and contrast rationale."),
    voice: z.string().min(1).max(120).describe("Chosen typography voice and tone."),
    hero: z.string().min(1).max(200).describe("Primary visual focal element."),
    interaction: z.string().min(1).max(200).describe("Primary user tap interaction."),
  })
  .describe("Art-direction rationale generated before the spec.");

export const ModelEnvelopeSchema = z
  .object({
    designBrief: DesignBriefSchema,
    notice: z
      .string()
      .max(240)
      .nullable()
      .describe("Honest user-facing note when requested live data is unavailable, else null."),
    spec: SpecSchema,
  })
  .describe("Structured JSON envelope returned by the AI model.");

export type Spec = z.infer<typeof SpecSchema>;
export type Style = z.infer<typeof StyleSchema>;
export type Layout = z.infer<typeof LayoutSchema>;
export type LayoutSlots = z.infer<typeof LayoutSlotsSchema>;
export type DesignBrief = z.infer<typeof DesignBriefSchema>;
export type ModelEnvelope = z.infer<typeof ModelEnvelopeSchema>;
