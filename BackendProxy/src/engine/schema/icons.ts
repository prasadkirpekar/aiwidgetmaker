import { z } from "zod";
import iconsRegistry from "../../../../shared/icons.json";

export type IconRegistryEntry = { sf: string; material: string };

export const ICONS_REGISTRY = iconsRegistry as Record<string, IconRegistryEntry>;
export const ICON_NAMES = Object.keys(ICONS_REGISTRY) as [string, ...string[]];
export const ICON_NAME_SET = new Set<string>(ICON_NAMES);

export const SF_SYMBOL_RE = /^sf:[a-z0-9]+(?:\.[a-z0-9]+)*$/;

export function isValidIconName(name: string): boolean {
  return ICON_NAME_SET.has(name) || SF_SYMBOL_RE.test(name);
}

export const IconNameSchema = z
  .string()
  .min(1)
  .max(64)
  .describe(
    "Semantic icon name from shared/icons.json (e.g. 'train', 'drop', 'calendar', 'flame') OR any Apple SF Symbol prefixed with 'sf:' (e.g. 'sf:figure.run', 'sf:cup.and.heat.waves')."
  );
