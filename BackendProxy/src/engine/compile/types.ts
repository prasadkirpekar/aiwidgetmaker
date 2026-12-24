import type { Capabilities, DesignBrief, Spec } from "../schema";
import type { WidgetState } from "../runtime";

export const ERROR_CODES = [
  "parse",
  "schema",
  "unknown_ref",
  "type_mismatch",
  "duplicate_key",
  "invalid_option",
  "expr_arity",
  "expr_type",
  "expr_depth",
  "expr_cycle",
  "source_unavailable",
  "unknown_field",
  "calendar_not_requested",
  "refresh_without_source",
  "dead_control",
  "url_not_https",
  "unknown_icon",
  "layout_overflow",
  "layout_rule",
] as const;

export type ErrorCode = (typeof ERROR_CODES)[number];

export type CompileError = {
  path: string;
  code: ErrorCode;
  message: string;
  hint: string;
};

export type CompileWarning = {
  path: string;
  code: string;
  message: string;
};

export type CompileOptions = {
  mode: "build" | "edit";
  prompt: string;
  baseSpec?: Spec;
  capabilities?: Capabilities;
};

export type CompileResult =
  | {
      ok: true;
      spec: Spec;
      state: WidgetState;
      notice: string | null;
      designBrief: DesignBrief | null;
      warnings: CompileWarning[];
    }
  | {
      ok: false;
      errors: CompileError[];
    };
