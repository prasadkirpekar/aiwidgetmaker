import { z } from "zod";
import { ActionSchema } from "./actions";
import { ExprSchema } from "./expr";
import { IconNameSchema } from "./icons";
import {
  ButtonToneSchema,
  ColorTokenSchema,
  DateStyleSchema,
  FamilySchema,
  GaugeStyleSchema,
  ImageFitSchema,
  KeySchema,
  StackAlignSchema,
  TextStyleSchema,
} from "./tokens";

const showInField = z
  .array(FamilySchema)
  .min(1)
  .max(3)
  .optional()
  .describe("Optional visibility filter by widget size hint.");

export const ActivityRingItemSchema = z
  .object({
    label: z.string().min(1).max(24).describe("Ring label."),
    value: KeySchema.describe("Numeric state/derived key for current value."),
    goal: KeySchema.describe("Numeric state/derived key for goal value (>0)."),
    color: ColorTokenSchema.describe("Ring color token."),
  })
  .describe("Single ring entry in activityRings.");

export const StackedBarSegmentSchema = z
  .object({
    label: z.string().min(1).max(24).describe("Segment label."),
    value: KeySchema.describe("Numeric state/derived key for segment magnitude."),
    color: ColorTokenSchema.describe("Segment color token."),
  })
  .describe("Single segment in stackedBar.");

export const ScoreTileSchema = z
  .object({
    label: z.string().min(1).max(24).describe("Tile label."),
    value: KeySchema.describe("Numeric state/derived key displayed on the tile."),
    color: ColorTokenSchema.optional().describe("Optional tile accent color."),
    action: ActionSchema.describe("Action executed when the tile is tapped."),
  })
  .describe("Interactive score tile in scoreGrid.");

export const CoordOperandSchema = z
  .union([
    z.number().finite(),
    z.object({ ref: KeySchema.describe("Numeric state/derived key for coordinate.") }),
  ])
  .describe("Coordinate literal or numeric state/derived reference.");

export type WidgetNode = {
  type: string;
  showIn?: Array<"small" | "medium" | "large">;
  [key: string]: unknown;
};

export const NodeSchema: z.ZodType<WidgetNode> = z.lazy(() =>
  z
    .discriminatedUnion("type", [
      // Containers & spacing
      z
        .object({
          type: z.literal("vStack"),
          spacing: z.number().min(0).max(40).optional().describe("Vertical gap in points."),
          align: StackAlignSchema.optional(),
          surface: ColorTokenSchema.optional().describe("Optional frosted bento surface tint."),
          children: z.array(NodeSchema).max(16).describe("Child nodes stacked vertically."),
          showIn: showInField,
        })
        .describe("Vertical stack container."),
      z
        .object({
          type: z.literal("hStack"),
          spacing: z.number().min(0).max(40).optional().describe("Horizontal gap in points."),
          surface: ColorTokenSchema.optional().describe("Optional frosted bento surface tint."),
          children: z.array(NodeSchema).max(16).describe("Child nodes arranged horizontally."),
          showIn: showInField,
        })
        .describe("Horizontal stack container."),
      z
        .object({
          type: z.literal("zStack"),
          align: StackAlignSchema.optional(),
          surface: ColorTokenSchema.optional().describe("Optional frosted bento surface tint."),
          children: z.array(NodeSchema).max(12).describe("Overlaid child nodes."),
          showIn: showInField,
        })
        .describe("Layered overlay container."),
      z
        .object({
          type: z.literal("grid"),
          columns: z.number().int().min(1).max(4).describe("Grid column count (1..4)."),
          spacing: z.number().min(0).max(32).optional().describe("Cell gap in points."),
          children: z.array(NodeSchema).max(16).describe("Grid cells."),
          showIn: showInField,
        })
        .describe("Uniform multi-column grid container."),
      z
        .object({
          type: z.literal("spacer"),
          showIn: showInField,
        })
        .describe("Flexible empty space."),
      z
        .object({
          type: z.literal("divider"),
          showIn: showInField,
        })
        .describe("Subtle hairline divider."),

      // Media
      z
        .object({
          type: z.literal("icon"),
          name: IconNameSchema,
          size: z.number().min(10).max(64).optional().describe("Icon size in points (10..64)."),
          color: ColorTokenSchema.optional(),
          chip: z.boolean().optional().describe("Render inside a soft tinted rounded chip."),
          showIn: showInField,
        })
        .describe("Semantic cross-platform icon."),
      z
        .object({
          type: z.literal("image"),
          url: z.string().min(1).max(512).describe("HTTPS URL or template containing {key}."),
          width: z.number().min(16).max(360).optional(),
          height: z.number().min(16).max(360).optional(),
          cornerRadius: z.number().min(0).max(180).optional(),
          fit: ImageFitSchema.optional(),
          circular: z.boolean().optional(),
          fallbackIcon: IconNameSchema.optional(),
          showIn: showInField,
        })
        .describe("Remote image loaded over HTTPS."),
      z
        .object({
          type: z.literal("qrCode"),
          content: z.string().min(1).max(512).describe("QR payload literal or {key} placeholder."),
          size: z.number().min(36).max(220).optional().describe("Square QR code size in points."),
          color: ColorTokenSchema.optional(),
          showIn: showInField,
        })
        .describe("Scannable QR code."),
      z
        .object({
          type: z.literal("mapSnapshot"),
          latitude: CoordOperandSchema,
          longitude: CoordOperandSchema,
          label: z.string().max(40).optional(),
          width: z.number().min(40).max(360).optional(),
          height: z.number().min(40).max(240).optional(),
          cornerRadius: z.number().min(0).max(40).optional(),
          showIn: showInField,
        })
        .describe("Static map snapshot centered at coordinates."),

      // Text & lists
      z
        .object({
          type: z.literal("text"),
          content: z.string().max(240).describe("Text content; interpolate state/derived via {key}."),
          style: TextStyleSchema,
          maxLines: z.number().int().min(1).max(6).optional(),
          color: ColorTokenSchema.optional(),
          showIn: showInField,
        })
        .describe("Formatted text label."),
      z
        .object({
          type: z.literal("badge"),
          label: z.string().min(1).max(48).describe("Badge label; interpolate via {key}."),
          color: ColorTokenSchema,
          showIn: showInField,
        })
        .describe("Compact tinted pill badge."),
      z
        .object({
          type: z.literal("deltaBadge"),
          value: KeySchema.describe("Numeric state/derived key representing signed delta."),
          suffix: z.string().max(12).optional().describe("Unit suffix (e.g. '%', ' pts')."),
          positiveColor: ColorTokenSchema.optional(),
          negativeColor: ColorTokenSchema.optional(),
          showIn: showInField,
        })
        .describe("Positive/negative delta pill badge."),
      z
        .object({
          type: z.literal("bulletList"),
          items: KeySchema.describe("List state/derived key of bullet strings."),
          fallback: z.array(z.string().max(80)).max(8).optional().describe("Fallback items if empty."),
          showIn: showInField,
        })
        .describe("Compact bulleted text list."),

      // Progress
      z
        .object({
          type: z.literal("dotMatrix"),
          dots: z.number().int().min(1).max(20).describe("Total dot count (1..20)."),
          value: KeySchema.describe("Numeric completed count key."),
          goal: KeySchema.describe("Numeric goal/total key."),
          color: ColorTokenSchema.optional(),
          showIn: showInField,
        })
        .describe("Segmented dot progress indicator."),
      z
        .object({
          type: z.literal("progressBar"),
          value: KeySchema.describe("Numeric current value key."),
          goal: KeySchema.describe("Numeric target value key (>0)."),
          label: z.string().max(64).optional().describe("Optional label; supports {key}."),
          color: ColorTokenSchema.optional(),
          showIn: showInField,
        })
        .describe("Linear tracked progress bar."),
      z
        .object({
          type: z.literal("progressRing"),
          value: KeySchema.describe("Numeric current value key."),
          goal: KeySchema.describe("Numeric target value key (>0)."),
          unit: z.string().max(16).optional().describe("Short unit label inside ring."),
          color: ColorTokenSchema.optional(),
          showIn: showInField,
        })
        .describe("Circular hero progress ring."),
      z
        .object({
          type: z.literal("activityRings"),
          rings: z.array(ActivityRingItemSchema).min(1).max(3).describe("1..3 concentric rings."),
          size: z.number().min(36).max(140).optional().describe("Outer ring diameter in points."),
          showIn: showInField,
        })
        .describe("Concentric multi-metric activity rings."),
      z
        .object({
          type: z.literal("gauge"),
          value: KeySchema.describe("Numeric current value key."),
          min: z.number().finite().optional().describe("Minimum value (default 0)."),
          max: z.number().finite().describe("Maximum value (> min)."),
          label: z.string().max(24).optional().describe("Optional label; supports {key}."),
          unit: z.string().max(16).optional(),
          style: GaugeStyleSchema.optional(),
          color: ColorTokenSchema.optional(),
          showIn: showInField,
        })
        .describe("Arc or linear gauge bound to a numeric value."),

      // Charts
      z
        .object({
          type: z.literal("barChart"),
          values: KeySchema.describe("Series state/derived key with >=2 numbers."),
          labels: KeySchema.optional().describe("Optional list state/derived key of bar labels."),
          maxBars: z.number().int().min(2).max(14).optional(),
          color: ColorTokenSchema.optional(),
          highlightColor: ColorTokenSchema.optional(),
          barColors: z.array(ColorTokenSchema).max(14).optional(),
          showIn: showInField,
        })
        .describe("Vertical bar chart."),
      z
        .object({
          type: z.literal("sparkline"),
          values: KeySchema.describe("Series state/derived key with >=2 numbers."),
          color: ColorTokenSchema.optional(),
          filled: z.boolean().optional(),
          height: z.number().min(16).max(120).optional(),
          showIn: showInField,
        })
        .describe("Smooth trend sparkline."),
      z
        .object({
          type: z.literal("heatmap"),
          values: KeySchema.describe("Series state/derived key of intensity values."),
          columns: z.number().int().min(3).max(14).describe("Column count (3..14)."),
          color: ColorTokenSchema.optional(),
          maxIntensity: z.number().positive().optional(),
          showIn: showInField,
        })
        .describe("Grid intensity heatmap."),
      z
        .object({
          type: z.literal("stackedBar"),
          segments: z.array(StackedBarSegmentSchema).min(2).max(6).describe("2..6 proportional segments."),
          height: z.number().min(6).max(28).optional(),
          legend: z.boolean().optional(),
          showIn: showInField,
        })
        .describe("Horizontal proportional stacked bar."),

      // Calendar & dates
      z
        .object({
          type: z.literal("weekStrip"),
          highlightedDays: KeySchema.optional().describe("Optional series state key of day-of-month numbers (1..31) to highlight."),
          color: ColorTokenSchema.optional(),
          showIn: showInField,
        })
        .describe("7-day horizontal calendar strip."),
      z
        .object({
          type: z.literal("miniCalendar"),
          highlightedDays: KeySchema.optional().describe("Optional series state key of day-of-month numbers (1..31) to highlight."),
          color: ColorTokenSchema.optional(),
          showIn: showInField,
        })
        .describe("Compact calendar grid (2-week in medium, full month in large)."),
      z
        .object({
          type: z.literal("relativeDate"),
          date: KeySchema.describe("Date state/derived key."),
          style: DateStyleSchema.optional(),
          fallback: z.string().max(48).optional(),
          color: ColorTokenSchema.optional(),
          showIn: showInField,
        })
        .describe("Live relative countdown or offset timestamp."),

      // Interactive
      z
        .object({
          type: z.literal("scoreGrid"),
          left: ScoreTileSchema,
          right: ScoreTileSchema,
          showIn: showInField,
        })
        .describe("Dual full-height tap-to-score tiles."),
      z
        .object({
          type: z.literal("checklist"),
          items: KeySchema.describe("Checklist state key."),
          checkedColor: ColorTokenSchema.optional(),
          showIn: showInField,
        })
        .describe("Interactive checkable bento list."),
      z
        .object({
          type: z.literal("actionButton"),
          label: z.string().min(1).max(28).describe("Button label (1..28 chars)."),
          tone: ButtonToneSchema.optional(),
          color: ColorTokenSchema.optional(),
          action: ActionSchema,
          showIn: showInField,
        })
        .describe("Interactive tap button."),
      z
        .object({
          type: z.literal("toggleButton"),
          label: z.string().min(1).max(28).describe("Toggle button label."),
          value: KeySchema.describe("Flag state key toggled by tap."),
          onLabel: z.string().max(16).optional(),
          offLabel: z.string().max(16).optional(),
          onColor: ColorTokenSchema.optional(),
          offColor: ColorTokenSchema.optional(),
          icon: IconNameSchema.optional(),
          showIn: showInField,
        })
        .describe("Two-state boolean toggle button."),
      z
        .object({
          type: z.literal("stepper"),
          value: KeySchema.describe("Number state key adjusted by -/+."),
          label: z.string().max(24).optional(),
          step: z.number().finite().positive().max(10000).describe("Positive increment per tap."),
          unit: z.string().max(16).optional(),
          color: ColorTokenSchema.optional(),
          showIn: showInField,
        })
        .describe("Minus/plus numeric stepper control."),
      z
        .object({
          type: z.literal("quickAddRow"),
          value: KeySchema.describe("Number state key incremented by amount buttons."),
          amounts: z
            .array(z.number().finite())
            .min(2)
            .max(4)
            .describe("2..4 non-zero quick-add deltas."),
          unit: z.string().max(12).optional(),
          color: ColorTokenSchema.optional(),
          showIn: showInField,
        })
        .describe("Row of quick-add buttons for a numeric state key."),
      z
        .object({
          type: z.literal("statePicker"),
          value: KeySchema.describe("Choice state key cycled/selected by tap."),
          color: ColorTokenSchema.optional(),
          showIn: showInField,
        })
        .describe("Compact segmented picker for a choice state key."),

      // Conditional
      z
        .object({
          type: z.literal("when"),
          condition: ExprSchema.describe("Boolean expression determining which branch renders."),
          show: NodeSchema.describe("Node rendered when condition evaluates to true."),
          otherwise: NodeSchema.optional().describe("Optional node rendered when condition is false."),
          showIn: showInField,
        })
        .describe("Conditional node branch."),
    ])
    .describe("Widget UI AST node.")
);
