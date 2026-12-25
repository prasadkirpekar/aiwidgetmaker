import { z } from "zod";
import { KeySchema } from "./tokens";

export const StateFromSchema = z
  .object({
    source: KeySchema.describe("ID of a declared source in spec.sources."),
    field: z
      .string()
      .min(1)
      .max(64)
      .describe("Field name provided by that source's manifest or custom source definition."),
  })
  .describe("Optional live data binding into a declared source.");

export const ChecklistItemSchema = z
  .object({
    label: z.string().min(1).max(40).describe("Checklist item label (1..40 chars)."),
    done: z.boolean().describe("Whether this item starts checked."),
  })
  .describe("Checklist entry with label and done flag.");

export const NumberStateDeclSchema = z
  .object({
    key: KeySchema.describe("Unique state key."),
    type: z.literal("number"),
    initial: z.number().finite().describe("Initial/preview numeric value."),
    min: z.number().finite().optional().describe("Optional lower bound for increments."),
    max: z.number().finite().optional().describe("Optional upper bound for increments."),
    from: StateFromSchema.optional(),
  })
  .describe("Numeric state variable.");

export const TextStateDeclSchema = z
  .object({
    key: KeySchema.describe("Unique state key."),
    type: z.literal("text"),
    initial: z.string().max(200).describe("Initial/preview text value (<=200 chars)."),
    from: StateFromSchema.optional(),
  })
  .describe("Text state variable.");

export const FlagStateDeclSchema = z
  .object({
    key: KeySchema.describe("Unique state key."),
    type: z.literal("flag"),
    initial: z.boolean().describe("Initial/preview boolean state."),
    from: StateFromSchema.optional(),
  })
  .describe("Boolean toggle state variable.");

export const ChoiceStateDeclSchema = z
  .object({
    key: KeySchema.describe("Unique state key."),
    type: z.literal("choice"),
    options: z
      .array(z.string().min(1).max(20))
      .min(2)
      .max(6)
      .describe("Allowed choice labels (2..6 items, each 1..20 chars)."),
    initial: z.string().min(1).max(20).describe("Initial selected option (must be in options)."),
    from: StateFromSchema.optional(),
  })
  .describe("Enumerated choice state variable.");

export const DateStateDeclSchema = z
  .object({
    key: KeySchema.describe("Unique state key."),
    type: z.literal("date"),
    initial: z
      .string()
      .nullable()
      .describe("Initial ISO-8601 timestamp string or null."),
    from: StateFromSchema.optional(),
  })
  .describe("Timestamp/date state variable.");

export const ListStateDeclSchema = z
  .object({
    key: KeySchema.describe("Unique state key."),
    type: z.literal("list"),
    initial: z
      .array(z.string().max(120))
      .max(20)
      .describe("Initial list of strings (<=20 items)."),
    from: StateFromSchema.optional(),
  })
  .describe("String list state variable.");

export const SeriesStateDeclSchema = z
  .object({
    key: KeySchema.describe("Unique state key."),
    type: z.literal("series"),
    initial: z
      .array(z.number().finite())
      .max(60)
      .describe("Initial numeric series (<=60 items; used by charts, heatmaps, and highlightedDays)."),
    from: StateFromSchema.optional(),
  })
  .describe("Numeric series state variable.");

export const ChecklistStateDeclSchema = z
  .object({
    key: KeySchema.describe("Unique state key."),
    type: z.literal("checklist"),
    initial: z
      .array(ChecklistItemSchema)
      .min(0)
      .max(12)
      .describe("Initial checklist entries (1..12 items for manual widgets; 0..12 allowed when bound to a live source via 'from')."),
    from: StateFromSchema.optional(),
  })
  .describe("Interactive checklist state variable.");

export const StateDeclSchema = z
  .discriminatedUnion("type", [
    NumberStateDeclSchema,
    TextStateDeclSchema,
    FlagStateDeclSchema,
    ChoiceStateDeclSchema,
    DateStateDeclSchema,
    ListStateDeclSchema,
    SeriesStateDeclSchema,
    ChecklistStateDeclSchema,
  ])
  .describe("Typed state declaration; the single place widget data lives.");

export type ChecklistItem = z.infer<typeof ChecklistItemSchema>;
export type StateDecl = z.infer<typeof StateDeclSchema>;
export type StateFrom = z.infer<typeof StateFromSchema>;
