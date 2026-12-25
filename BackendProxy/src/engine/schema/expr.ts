import { z } from "zod";
import { KeySchema } from "./tokens";

export const EXPR_OPS = [
  "add",
  "sub",
  "mul",
  "div",
  "min",
  "max",
  "abs",
  "round",
  "concat",
  "plural",
  "coalesce",
  "if",
  "length",
  "countDone",
  "eq",
  "gte",
  "lte",
  "and",
  "or",
  "not",
  "exists",
  "daysUntil",
] as const;

export const ExprOpSchema = z
  .enum(EXPR_OPS)
  .describe("Expression operator for derived values and when conditions.");

export type ExprOp = (typeof EXPR_OPS)[number];

export type Expr =
  | number
  | string
  | boolean
  | null
  | { ref: string }
  | { op: ExprOp; args: Expr[] };

export const RefOperandSchema = z
  .object({
    ref: KeySchema.describe("State or derived key to read."),
  })
  .describe("Reference to a state or derived key.");

export const ExprSchema: z.ZodType<Expr> = z.lazy(() =>
  z.union([
    z.number().describe("Numeric literal."),
    z.string().describe("String literal."),
    z.boolean().describe("Boolean literal."),
    z.null().describe("Null literal."),
    RefOperandSchema,
    z
      .object({
        op: ExprOpSchema,
        args: z
          .array(ExprSchema)
          .max(6)
          .describe("Operator arguments (nested expressions written directly, no $expr wrapper). Exact arity enforced by compiler."),
      })
      .describe("Operator expression node."),
  ])
);

export const DerivedDeclSchema = z
  .object({
    key: KeySchema.describe("Unique derived key name (must not collide with state keys)."),
    expr: ExprSchema.describe("Expression computing this derived value."),
  })
  .describe("Derived reactive value declaration.");

export type DerivedDecl = z.infer<typeof DerivedDeclSchema>;
