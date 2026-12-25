import type { Expr, ExprOp, Spec, StateType, WidgetNode } from "../schema";
import type { CompileError } from "./types";

const MAX_EXPR_DEPTH = 6;

const ARITY_TABLE: Record<ExprOp, [number, number]> = {
  add: [1, 6],
  sub: [2, 2],
  mul: [1, 6],
  div: [2, 2],
  min: [1, 6],
  max: [1, 6],
  abs: [1, 1],
  round: [1, 2],
  concat: [1, 6],
  plural: [3, 4],
  coalesce: [1, 6],
  if: [3, 3],
  length: [1, 1],
  countDone: [1, 1],
  eq: [2, 2],
  gte: [2, 2],
  lte: [2, 2],
  and: [2, 6],
  or: [2, 6],
  not: [1, 1],
  exists: [1, 1],
  daysUntil: [1, 1],
};

function collectRefs(expr: Expr, out: Set<string>): void {
  if (!expr || typeof expr !== "object") return;
  if ("ref" in expr) {
    out.add(expr.ref);
    return;
  }
  for (const a of expr.args) collectRefs(a, out);
}

type InferredType = StateType | "any";

function compatible(actual: InferredType, expected: StateType[]): boolean {
  if (actual === "any") return true;
  return expected.includes(actual);
}

export function checkExpressions(spec: Spec): {
  errors: CompileError[];
  derivedTypes: Map<string, StateType | "unknown">;
} {
  const errors: CompileError[] = [];
  const stateTypes = new Map<string, StateType>();
  for (const d of spec.state) stateTypes.set(d.key, d.type);

  const derivedDecls = spec.derived ?? [];
  const derivedByKey = new Map(derivedDecls.map((d, idx) => [d.key, { expr: d.expr, idx }]));
  const derivedTypes = new Map<string, StateType | "unknown">();

  // 1. Cycle detection over derived dependency graph
  const color = new Map<string, 0 | 1 | 2>(); // 0=unvisited, 1=visiting, 2=done
  const cycReported = new Set<string>();
  const order: string[] = [];

  function dfs(key: string, stack: string[]): void {
    const c = color.get(key) ?? 0;
    if (c === 2) return;
    if (c === 1) {
      if (!cycReported.has(key)) {
        cycReported.add(key);
        const info = derivedByKey.get(key)!;
        errors.push({
          path: `derived[${info.idx}].expr`,
          code: "expr_cycle",
          message: `Cycle detected in derived expressions: ${[...stack.slice(stack.indexOf(key)), key].join(" -> ")}.`,
          hint: "Break the circular reference between derived keys.",
        });
      }
      return;
    }
    color.set(key, 1);
    const info = derivedByKey.get(key)!;
    const refs = new Set<string>();
    collectRefs(info.expr, refs);
    for (const r of refs) {
      if (derivedByKey.has(r)) dfs(r, [...stack, key]);
    }
    color.set(key, 2);
    order.push(key);
  }

  for (const d of derivedDecls) {
    if ((color.get(d.key) ?? 0) === 0) dfs(d.key, []);
  }

  // 2. Arity, depth, and type inference helper
  function infer(expr: Expr, path: string, depth: number): InferredType {
    if (depth > MAX_EXPR_DEPTH) {
      errors.push({
        path,
        code: "expr_depth",
        message: `Expression depth exceeds maximum of ${MAX_EXPR_DEPTH}.`,
        hint: "Flatten nested expressions or split into an extra derived key.",
      });
      return "any";
    }
    if (expr === null) return "any";
    if (typeof expr === "number") return "number";
    if (typeof expr === "string") return "text";
    if (typeof expr === "boolean") return "flag";
    if ("ref" in expr) {
      if (stateTypes.has(expr.ref)) return stateTypes.get(expr.ref)!;
      const dt = derivedTypes.get(expr.ref);
      return dt && dt !== "unknown" ? dt : "any";
    }

    const { op, args } = expr;
    const [minA, maxA] = ARITY_TABLE[op];
    if (args.length < minA || args.length > maxA) {
      errors.push({
        path,
        code: "expr_arity",
        message: `Operator '${op}' expects ${minA === maxA ? minA : `${minA}..${maxA}`} argument(s), got ${args.length}.`,
        hint: op === "if"
          ? "if requires exactly 3 args: [booleanCondition, thenValue, elseValue]."
          : `Pass ${minA === maxA ? minA : `${minA}..${maxA}`} arguments to '${op}'.`,
      });
      return "any";
    }

    const argTypes = args.map((a, i) => infer(a, `${path}.args[${i}]`, depth + 1));

    switch (op) {
      case "add":
      case "sub":
      case "mul":
      case "div":
      case "min":
      case "max":
      case "abs":
      case "round":
        for (let i = 0; i < argTypes.length; i++) {
          if (!compatible(argTypes[i], ["number"])) {
            errors.push({
              path: `${path}.args[${i}]`,
              code: "expr_type",
              message: `Operator '${op}' expects number operands, got '${argTypes[i]}'.`,
              hint: "Use numeric literals or number state/derived keys.",
            });
          }
        }
        if (op === "div" && typeof args[1] === "number" && args[1] === 0) {
          errors.push({
            path: `${path}.args[1]`,
            code: "expr_type",
            message: "Literal division by zero in 'div' expression.",
            hint: "Use a non-zero divisor or guard dynamic divisors.",
          });
        }
        return "number";

      case "concat":
        return "text";

      case "plural": {
        if (!compatible(argTypes[0], ["number"])) {
          errors.push({
            path: `${path}.args[0]`,
            code: "expr_type",
            message: `Operator 'plural' expects a number as args[0], got '${argTypes[0]}'.`,
            hint: "Pass a numeric count as args[0], e.g. [count, 'day', 'days'].",
          });
        }
        return "text";
      }

      case "coalesce": {
        const nonAny = argTypes.filter((t) => t !== "any");
        return nonAny.length > 0 && nonAny.every((t) => t === nonAny[0])
          ? nonAny[0]
          : "any";
      }

      case "if": {
        if (!compatible(argTypes[0], ["flag"])) {
          errors.push({
            path: `${path}.args[0]`,
            code: "expr_type",
            message: `Operator 'if' condition must be boolean (flag), got '${argTypes[0]}'.`,
            hint: "Wrap numeric/string checks in gte, lte, eq, or exists.",
          });
        }
        if (argTypes[1] !== "any" && argTypes[2] !== "any" && argTypes[1] === argTypes[2]) {
          return argTypes[1];
        }
        return "any";
      }

      case "length":
        if (!compatible(argTypes[0], ["list", "series", "checklist", "text"])) {
          errors.push({
            path: `${path}.args[0]`,
            code: "expr_type",
            message: `Operator 'length' expects list, series, checklist, or text, got '${argTypes[0]}'.`,
            hint: "Pass a collection or text key to length.",
          });
        }
        return "number";

      case "countDone":
        if (!compatible(argTypes[0], ["checklist"])) {
          errors.push({
            path: `${path}.args[0]`,
            code: "expr_type",
            message: `Operator 'countDone' requires a checklist key, got '${argTypes[0]}'.`,
            hint: "Target a state declaration with type: 'checklist'.",
          });
        }
        return "number";

      case "eq":
        return "flag";

      case "gte":
      case "lte":
        for (let i = 0; i < 2; i++) {
          if (!compatible(argTypes[i], ["number"])) {
            errors.push({
              path: `${path}.args[${i}]`,
              code: "expr_type",
              message: `Operator '${op}' expects number operands, got '${argTypes[i]}'.`,
              hint: "Compare numeric values or numeric refs.",
            });
          }
        }
        return "flag";

      case "and":
      case "or":
      case "not":
        for (let i = 0; i < argTypes.length; i++) {
          if (!compatible(argTypes[i], ["flag"])) {
            errors.push({
              path: `${path}.args[${i}]`,
              code: "expr_type",
              message: `Operator '${op}' expects boolean operands, got '${argTypes[i]}'.`,
              hint: "Use flag refs or comparison ops (eq/gte/lte/exists).",
            });
          }
        }
        return "flag";

      case "exists":
        return "flag";

      case "daysUntil":
        if (!compatible(argTypes[0], ["date", "text"])) {
          errors.push({
            path: `${path}.args[0]`,
            code: "expr_type",
            message: `Operator 'daysUntil' expects a date key or ISO string, got '${argTypes[0]}'.`,
            hint: "Pass a date state key or ISO-8601 date string.",
          });
        }
        return "number";
    }
  }

  for (const key of order) {
    const info = derivedByKey.get(key)!;
    const t = infer(info.expr, `derived[${info.idx}].expr`, 1);
    derivedTypes.set(key, t === "any" ? "unknown" : t);
  }

  // Also check `when.condition` expressions inside layout slots
  function walkNodes(node: WidgetNode, path: string): void {
    if (node.type === "when") {
      const condType = infer(node.condition as Expr, `${path}.condition`, 1);
      if (!compatible(condType, ["flag"])) {
        errors.push({
          path: `${path}.condition`,
          code: "expr_type",
          message: `when.condition must evaluate to boolean, got '${condType}'.`,
          hint: "Use a flag ref or comparison op (eq/gte/lte/exists).",
        });
      }
      walkNodes(node.show as WidgetNode, `${path}.show`);
      if (node.otherwise) walkNodes(node.otherwise as WidgetNode, `${path}.otherwise`);
      return;
    }
    if (Array.isArray(node.children)) {
      const kids = node.children as WidgetNode[];
      for (let i = 0; i < kids.length; i++) walkNodes(kids[i], `${path}.children[${i}]`);
    }
  }

  for (const [slotName, node] of Object.entries(spec.layout.slots)) {
    if (node) walkNodes(node, `layout.slots.${slotName}`);
  }

  return { errors, derivedTypes };
}
