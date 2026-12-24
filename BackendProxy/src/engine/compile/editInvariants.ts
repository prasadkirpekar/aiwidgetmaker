import { SPEC_ID_PATTERN, type Spec } from "../schema";
import type { CompileWarning } from "./types";

const RESIZE_PROMPT_RE = /\b(small|medium|large|bigger|smaller|resize|compact|wide|tall)\b/i;

function randomWidgetId(): string {
  const bytes = new Uint8Array(4);
  crypto.getRandomValues(bytes);
  const hex = Array.from(bytes, (b) => b.toString(16).padStart(2, "0")).join("");
  return `w-${hex}`;
}

export function applyEditInvariants(
  spec: Spec,
  mode: "build" | "edit",
  prompt: string,
  baseSpec?: Spec
): { spec: Spec; warnings: CompileWarning[] } {
  const warnings: CompileWarning[] = [];
  const next: Spec = { ...spec };

  if (mode === "edit" && baseSpec) {
    const pinnedId = baseSpec.id ?? randomWidgetId();
    if (next.id !== pinnedId) {
      warnings.push({
        path: "id",
        code: "id_pinned",
        message: `Pinned edited widget id from '${next.id ?? "(missing)"}' to base id '${pinnedId}'.`,
      });
      next.id = pinnedId;
    }

    if (next.family !== baseSpec.family && !RESIZE_PROMPT_RE.test(prompt)) {
      warnings.push({
        path: "family",
        code: "family_pinned",
        message: `Pinned family from '${next.family}' back to base family '${baseSpec.family}' (prompt did not request resize).`,
      });
      next.family = baseSpec.family;
    }
    return { spec: next, warnings };
  }

  if (!next.id || !SPEC_ID_PATTERN.test(next.id)) {
    next.id = randomWidgetId();
  }

  return { spec: next, warnings };
}
