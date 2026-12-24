import type { CompileError } from "../compile/types";
import type { Capabilities, Spec } from "../schema";
import { buildCapabilitiesPromptBlock } from "./capabilities";
import { buildSchemaCatalog } from "./catalog";
import { formatGoldenExamples } from "./examples";

export { buildSchemaCatalog } from "./catalog";
export { buildCapabilitiesPromptBlock } from "./capabilities";
export { GOLDEN_EXAMPLES_V2, formatGoldenExamples } from "./examples";

const LAYOUT_AND_CRAFT_RULES = [
  `Output format: raw JSON ONLY (no markdown fences, no commentary) matching {"designBrief":{"palette":"...","voice":"...","hero":"...","interaction":"..."},"notice":string|null,"spec":{"format":2,...}}.`,
  `STRICT NULL RULE (critical for strict JSON schema!): Set optional fields (surface, showIn, gradientTo, gradientDirection, custom, secondary, actions, footer, accessory, from, min, max, unit, label, spacing, align) to null unless intentionally needed!`,
  `- Keep surface: null on header, actions, footer, and outer vStack/hStack containers — use non-null surface on AT MOST ONE inner bento sub-card (each non-null surface adds +14pt height padding and a bordered box; NEVER use surface:"ink" or surface:"muted" as a wrapper).`,
  `- Keep showIn: null unless hiding a node on a specific family.`,
  `Shell & slot rules:`,
  `- shell="stack" allows ONLY slots.primary! Put the entire vStack/hStack tree inside slots.primary — NEVER put header, secondary, actions, or footer on shell="stack".`,
  `- Shells heroMetric, splitRing, chartCard, checklistCard, countdownHero require slots.primary and accept optional header, secondary, actions, footer.`,
  `True WidgetKit / Glance height budgets (prevent layout_overflow & layout_rule!):`,
  `- small (158x158, ~130pt usable): <=3 compact rows, <=9 visible nodes. NEVER use checklist, quickAddRow, bulletList, labeled stepper, or barChart with >5 bars in small.`,
  `- medium (338x158, ~126pt usable, 2.1:1 wide — DEFAULT family unless user asks for small/compact or a 2-band large board!):`,
  `  * splitRing puts header+primary+actions in the NARROW left column beside secondary (82pt ring) on the right — put AT MOST ONE compact control in actions (e.g. an unlabeled stepper OR a 2-button quickAddRow; NEVER a labeled stepper + Undo pill side-by-side in the same hStack). Reserve typeScale:"large" for minimal 1-2 line cards.`,
  `  * heroMetric puts header above primary (and secondary/actions side-by-side). Keep header ~26pt, primary ~32-44pt, actions ~30-34pt.`,
  `  * chartCard pairs header + compact primary metric above secondary chart (barChart/sparkline/heatmap).`,
  `  * Keep qrCode size<=76 in medium and <=72 in small. Keep image.height <= 120 in medium (116-120 for photo/wallpaper zStack backgrounds, 72-88 above text), <= 120 in small, <= 240 in large. For dynamic images or links from a connected data source, use image.url:"{imageUrl}" or openURL.url:"{articleUrl}" bound to a text state key.`,
  `- large (338x345, ~313pt usable): use 2 rich bands (e.g. hero metric + heatmap/barChart/checklist/miniCalendar).`,
  `Visual craft & control rules:`,
  `- Pick curated topic-matched palettes with dual-tone gradients or custom hex (#RRGGBB) rather than defaulting lazily to flat obsidian. Match font to voice (rounded=wellness/habits, geometric=transit/travel, mono=dev/espresso/telemetry, editorial=reading/quotes, humanist=focus/work).`,
  `- Omit color (or use "ink") on primary metric/headline text so hero numbers shine with high contrast. Put units inside text.content (e.g. "{delayMin} min", "$ {spent}").`,
  `- Every mutating control (stepper, quickAddRow, scoreGrid, increment) MUST mutate a state key displayed somewhere in a visible node or rendered derived expression (no dead controls!).`,
  `- Pair counters/steppers/quickAddRow with an Undo pill (action:{"type":"undo"}). NEVER place an Undo button in a widget with no mutating control.`,
  `- Do NOT place both progressRing and progressBar tracking the same state key.`,
  `- Seed realistic sample initial values (e.g. 55-75% progress for goals) so the widget looks alive immediately.`,
  `- Placeholders in text/badge/accessory use {key} where key MUST exist in spec.state or spec.derived.`,
].join("\n");

export function buildSystemPrompt(opts: {
  mode: "build" | "edit";
  capabilities?: Capabilities;
}): string {
  const modeRules =
    opts.mode === "edit"
      ? [
          `EDIT MODE RULES:`,
          `- ALWAYS output a COMPLETE {"designBrief", "notice", "spec"} envelope with format:2. NEVER return a partial patch, specPatch, or snapshotPatch.`,
          `- Preserve spec.id and spec.family from the base spec unless the user explicitly asks to resize (small/medium/large/bigger/smaller).`,
          `- Preserve existing state keys, types, and user values unless the edit asks to change or replace them.`,
          `- If the user asks to redesign/remove/add sections or change shells, build the clean new layout cleanly with zero leftover unused state keys or dead controls.`,
        ].join("\n")
      : `BUILD MODE: Design a crisp, complete Widget Engine v2 spec from scratch matching the user's request.`;

  return [
    `You are an Apple Design Award Widget Art Director & Widget Engine v2 compiler.`,
    modeRules,
    LAYOUT_AND_CRAFT_RULES,
    buildCapabilitiesPromptBlock(opts.capabilities),
    buildSchemaCatalog(),
    `Golden examples (every example compiles with 0 errors):`,
    formatGoldenExamples(),
  ].join("\n\n");
}

export function buildUserPrompt(opts: {
  mode: "build" | "edit";
  prompt: string;
  baseSpec?: Spec;
  nowISO?: string;
}): string {
  const now = opts.nowISO ?? new Date().toISOString();
  if (opts.mode === "edit" && opts.baseSpec) {
    return [
      `Edit request: ${opts.prompt.trim()}`,
      `Current UTC: ${now}`,
      `Base spec (return FULL updated spec, preserving id="${opts.baseSpec.id ?? ""}" and family="${opts.baseSpec.family}" unless resize requested):`,
      JSON.stringify(opts.baseSpec),
    ].join("\n");
  }
  return `Build request: ${opts.prompt.trim()}\nCurrent UTC: ${now}`;
}

export function buildRepairPrompts(opts: {
  mode: "build" | "edit";
  prompt: string;
  baseSpec?: Spec;
  capabilities?: Capabilities;
  failingOutput: string;
  errors: CompileError[];
}): { systemPrompt: string; userPrompt: string } {
  const systemPrompt = [
    buildSystemPrompt({ mode: opts.mode, capabilities: opts.capabilities }),
    `REPAIR TASK: Fix EVERY listed compiler error while preserving the user's intent. Output ONLY the corrected complete JSON envelope {"designBrief","notice","spec"}.`,
  ].join("\n\n");

  const errorLines = opts.errors
    .slice(0, 12)
    .map((e) => `- [${e.code}] at ${e.path}: ${e.message} (Fix: ${e.hint})`)
    .join("\n");

  const parts = [
    `Original ${opts.mode} request: ${opts.prompt.trim()}`,
    `Compiler errors to fix:\n${errorLines}`,
  ];
  if (opts.baseSpec) {
    parts.push(
      `Base spec (preserve id="${opts.baseSpec.id ?? ""}" and structure unless requested):\n${JSON.stringify(opts.baseSpec)}`
    );
  }
  parts.push(`Previous invalid output:\n${opts.failingOutput.slice(0, 8000)}`);

  return {
    systemPrompt,
    userPrompt: parts.join("\n\n"),
  };
}
