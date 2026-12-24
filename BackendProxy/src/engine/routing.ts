import type { ResolvedAIConfig } from "../types";

const STYLE_ONLY_KEYWORD_RE =
  /\b(theme|color|colour|accent|gradient|background|bg|font|typeface|serif|mono|rounded|geometric|editorial|grotesk|humanist|typewriter|engraved|elegant|border|pattern|title|rename|heading|dark|light|obsidian|slate|cream|cobalt|berry|lime|teal|sky|amber|plum|emerald|larger\s+text|bigger\s+text|normal\s+text|type\s*scale)\b/i;

const STRUCTURAL_OR_DATA_RE =
  /\b(redesign|rebuild|scratch|track|monitor|add|remove|delete|drop|replace|convert|turn\s+into|swap|layout|shell|slot|section|column|split|bento|grid|chart|sparkline|heatmap|bar|ring|gauge|checklist|todo|to-do|list|bullet|button|stepper|picker|dropdown|drop-down|toggle|score|counter|quick\s*add|qr|image|photo|map|calendar|meeting|reminder|health|weather|source|api|rss|mcp|delay|train|transit|habit|timer|countdown|metric|state|derived|formula|when|condition|undo|refresh)\b/i;

/**
 * Strict allowlist: routes edits to the fast/cheap model ONLY when the request
 * clearly asks for style/theme/font/title tweaks and has zero structural words.
 */
export function isStyleOnlyEdit(prompt: string): boolean {
  const trimmed = prompt.trim();
  if (trimmed.length === 0 || trimmed.length > 120) return false;
  return STYLE_ONLY_KEYWORD_RE.test(trimmed) && !STRUCTURAL_OR_DATA_RE.test(trimmed);
}

export function selectHostedModel(
  aiCfg: ResolvedAIConfig,
  mode: "build" | "edit" | "repair",
  prompt: string
): { model: string; affinityKey: string } {
  if (mode === "edit" && isStyleOnlyEdit(prompt)) {
    return { model: aiCfg.fastEdit, affinityKey: "aiwm-v2-edit-style" };
  }
  if (mode === "repair") {
    return { model: aiCfg.primary, affinityKey: "aiwm-v2-repair" };
  }
  if (mode === "edit") {
    return { model: aiCfg.primary, affinityKey: "aiwm-v2-edit" };
  }
  return { model: aiCfg.primary, affinityKey: "aiwm-v2-build" };
}
