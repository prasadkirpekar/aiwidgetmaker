/**
 * Strict validator for safe SVG path `d` strings supported identically by
 * SwiftUI `Path` (SharedKit) and Web `<svg><path d="..."/>`.
 *
 * Allowed commands: M/m, L/l, H/h, V/v, C/c, S/s, Q/q, T/t, Z/z.
 * Arcs (A/a) are intentionally excluded for crisp cross-renderer parity.
 */
const CMD_ARITY: Record<string, number> = {
  M: 2,
  m: 2,
  L: 2,
  l: 2,
  H: 1,
  h: 1,
  V: 1,
  v: 1,
  C: 6,
  c: 6,
  S: 4,
  s: 4,
  Q: 4,
  q: 4,
  T: 2,
  t: 2,
  Z: 0,
  z: 0,
};

const TOKEN_RE = /([MmLlHhVvCcSsQqTtZz])|([+-]?(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?)/g;

export function validateSvgPath(d: string): { ok: true } | { ok: false; message: string } {
  const trimmed = d.trim();
  if (!trimmed) return { ok: false, message: "SVG path 'd' cannot be empty." };
  if (trimmed.length > 1500) {
    return { ok: false, message: "SVG path 'd' exceeds 1500 characters." };
  }

  // Reject any unexpected characters (such as A/a arcs or arbitrary text/scripts).
  if (/[^MmLlHhVvCcSsQqTtZz0-9.,+\-\sEe]/.test(trimmed)) {
    return {
      ok: false,
      message: "SVG path 'd' contains unsupported characters or commands (allowed: M, L, H, V, C, S, Q, T, Z).",
    };
  }

  let currentCmd: string | null = null;
  let argCount = 0;
  let totalCommands = 0;
  let idx = 0;
  let match: RegExpExecArray | null;
  TOKEN_RE.lastIndex = 0;

  while ((match = TOKEN_RE.exec(trimmed)) !== null) {
    // Check gap between matches only contains whitespace or commas.
    const gap = trimmed.slice(idx, match.index);
    if (/[^\s,]/.test(gap)) {
      return { ok: false, message: `Invalid syntax '${gap.trim()}' inside SVG path 'd'.` };
    }
    idx = match.index + match[0].length;

    const cmd = match[1];
    const numStr = match[2];

    if (cmd) {
      if (currentCmd !== null) {
        const arity = CMD_ARITY[currentCmd];
        if (arity > 0 && (argCount === 0 || argCount % arity !== 0)) {
          return {
            ok: false,
            message: `SVG path command '${currentCmd}' requires multiples of ${arity} number(s), got ${argCount}.`,
          };
        }
      }
      if (totalCommands === 0 && cmd !== "M" && cmd !== "m") {
        return { ok: false, message: "SVG path 'd' must start with a moveto command ('M' or 'm')." };
      }
      currentCmd = cmd;
      argCount = 0;
      totalCommands++;
    } else if (numStr) {
      if (currentCmd === null) {
        return { ok: false, message: "SVG path 'd' must start with a command before numbers." };
      }
      if (currentCmd === "Z" || currentCmd === "z") {
        return { ok: false, message: "SVG path command 'Z' takes no numeric arguments." };
      }
      const n = Number(numStr);
      if (!Number.isFinite(n)) {
        return { ok: false, message: `Non-finite number '${numStr}' in SVG path 'd'.` };
      }
      argCount++;
    }
  }

  const trailing = trimmed.slice(idx);
  if (/[^\s,]/.test(trailing)) {
    return { ok: false, message: `Invalid trailing syntax '${trailing.trim()}' in SVG path 'd'.` };
  }

  if (currentCmd === null) {
    return { ok: false, message: "SVG path 'd' has no valid drawing commands." };
  }
  const finalArity = CMD_ARITY[currentCmd];
  if (finalArity > 0 && (argCount === 0 || argCount % finalArity !== 0)) {
    return {
      ok: false,
      message: `SVG path command '${currentCmd}' requires multiples of ${finalArity} number(s), got ${argCount}.`,
    };
  }

  return { ok: true };
}
