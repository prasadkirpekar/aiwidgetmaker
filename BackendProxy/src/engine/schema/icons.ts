import { z } from "zod";
import iconsRegistry from "../../../../shared/icons.json";

export type IconRegistryEntry = { sf: string; material: string };

export const ICONS_REGISTRY = iconsRegistry as Record<string, IconRegistryEntry>;
export const ICON_NAMES = Object.keys(ICONS_REGISTRY) as [string, ...string[]];
export const ICON_NAME_SET = new Set<string>(ICON_NAMES);

export const IconNameSchema = z
  .string()
  .min(1)
  .max(48)
  .describe(
    "Semantic cross-platform icon name from shared/icons.json (e.g. 'train', 'drop', 'calendar', 'flame', 'trophy'). Validated against ICON_NAMES by the compiler."
  );
