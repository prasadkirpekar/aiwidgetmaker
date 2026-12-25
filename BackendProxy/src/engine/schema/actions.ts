import { z } from "zod";
import { KeySchema, NumOperandSchema } from "./tokens";

export const ActionArgSchema = z
  .object({
    name: z.string().min(1).max(40).describe("Argument name."),
    value: z
      .union([z.string(), z.number().finite(), z.boolean()])
      .describe("Argument literal value."),
  })
  .describe("Named argument passed to a confirmWrite action.");

export const SetValueSchema = z
  .union([z.string().max(200), z.number().finite(), z.boolean()])
  .describe("Target value for set action (choice option, number, text, or flag).");

export const LeafActionSchema = z
  .discriminatedUnion("type", [
    z
      .object({
        type: z.literal("increment"),
        key: KeySchema.describe("Number state key to increment/decrement."),
        step: z.number().finite().describe("Non-zero delta applied per tap."),
        wrap: z.boolean().optional().describe("Wrap to min when exceeding max (else clamp)."),
      })
      .describe("Increment or decrement a numeric state key."),
    z
      .object({
        type: z.literal("toggleItem"),
        key: KeySchema.describe("Checklist state key."),
        index: z.number().int().min(0).describe("Zero-based item index inside the checklist."),
      })
      .describe("Toggle done state for a checklist entry."),
    z
      .object({
        type: z.literal("toggleFlag"),
        key: KeySchema.describe("Flag state key to flip."),
      })
      .describe("Flip a boolean flag state key."),
    z
      .object({
        type: z.literal("cycle"),
        key: KeySchema.describe("Choice state key to advance to next option."),
      })
      .describe("Cycle a choice state key through its options."),
    z
      .object({
        type: z.literal("set"),
        key: KeySchema.describe("State key to update (choice, number, text, or flag)."),
        value: SetValueSchema,
      })
      .describe("Set a state key directly to a typed value."),
    z
      .object({
        type: z.literal("reset"),
        keys: z
          .array(KeySchema)
          .min(1)
          .max(24)
          .optional()
          .describe("Optional subset of state keys to reset to initial values (omit to reset all manual state keys)."),
      })
      .describe("Reset one or more state keys back to their declared initial values."),
    z
      .object({
        type: z.literal("pushSeries"),
        key: KeySchema.describe("Series state key to append to."),
        value: NumOperandSchema.describe("Numeric literal or numeric state/derived key to append."),
        maxLength: z
          .number()
          .int()
          .min(2)
          .max(60)
          .optional()
          .describe("Maximum rolling series length (default 14, max 60)."),
      })
      .describe("Append a numeric value to a rolling series state key."),
  ])
  .describe("Single state-mutating action usable standalone or inside batch.");

export type LeafWidgetAction = z.infer<typeof LeafActionSchema>;

export const ActionSchema = z
  .discriminatedUnion("type", [
    ...LeafActionSchema.options,
    z
      .object({
        type: z.literal("batch"),
        actions: z
          .array(LeafActionSchema)
          .min(1)
          .max(4)
          .describe("1..4 state-mutating actions executed atomically in order as a single undo step."),
      })
      .describe("Run multiple state mutations atomically on a single tap."),
    z
      .object({
        type: z.literal("undo"),
      })
      .describe("Undo the most recent mutating state action."),
    z
      .object({
        type: z.literal("openURL"),
        url: z.string().min(1).max(512).describe("HTTPS URL to open (may contain {key} placeholders)."),
      })
      .describe("Open an external HTTPS URL."),
    z
      .object({
        type: z.literal("refresh"),
      })
      .describe("Trigger a data refresh (valid only when spec.sources is non-empty)."),
    z
      .object({
        type: z.literal("askAI"),
      })
      .describe("Open the widget inside the app's AI editor."),
    z
      .object({
        type: z.literal("confirmWrite"),
        source: KeySchema.describe("Source ID owning the write action."),
        write: z.string().min(1).max(64).describe("Write tool name declared in the source manifest."),
        args: z.array(ActionArgSchema).max(8).optional().describe("Optional write arguments."),
      })
      .describe("Confirmable write action on a live source (tap twice to execute)."),
  ])
  .describe("Interactive action executed when a control is tapped.");

export type WidgetAction = z.infer<typeof ActionSchema>;
