"use client";

/**
 * Live widget cards — the centrepiece visuals of the v2 Mosaic site.
 * Colours are the app's locked brand surfaces (solid fills only):
 * Cobalt #1D4ED8, Berry #9F1239, Lime #D9F99D, Adaptive surface/blue.
 * Interactive widgets (Water +1, Countdown tasks, Pickleball score)
 * mirror the recorded numbers from the iOS app fixtures.
 */
import { useState } from "react";
import Link from "next/link";

type Surface = "default" | "dark" | "tinted";

const cardBase =
  "rounded-[22px] p-4 shadow-[0_16px_40px_rgba(15,23,42,0.18)]";

function Kicker({ children, className = "" }: { children: React.ReactNode; className?: string }) {
  return <span className={`text-xs font-semibold ${className}`}>{children}</span>;
}

/* ---------------- Cobalt — Meeting Prep ---------------- */
export function MeetingWidget({
  surface = "default",
  className = "",
}: {
  surface?: Surface;
  className?: string;
  interactive?: boolean;
}) {
  const dark = surface === "dark";
  const tinted = surface === "tinted";
  return (
    <div
      className={`${cardBase} ${tinted ? "text-foreground" : "text-white"} ${className}`}
      style={{
        background: tinted ? "rgba(37,99,235,0.16)" : dark ? "#172554" : "#1D4ED8",
        color: tinted ? undefined : "#FFFFFF",
        border: tinted
          ? "1px solid rgba(37,99,235,0.28)"
          : dark
            ? "1px solid rgba(147,197,253,0.25)"
            : undefined,
      }}
    >
      <div className="flex items-center justify-between gap-2">
        <Kicker className="opacity-85">In 24m</Kicker>
        <Link
          href="/gallery/next-meeting/"
          aria-label="Open the Next Calendar Meeting template"
          className={`inline-flex min-h-8 items-center rounded-full px-3 text-xs font-bold hover:opacity-90 ${
            tinted ? "bg-accent text-white" : "bg-white"
          }`}
          style={tinted ? undefined : { color: "#1D4ED8" }}
        >
          Join
        </Link>
      </div>
      <div className="mt-1 text-xl font-bold tracking-tight">Budget review</div>
      <ul className="mt-2 space-y-1 text-[13px] opacity-90">
        <li>• Bring Q1 numbers</li>
        <li>• Decide team offsite</li>
        <li>• Cedar + video</li>
      </ul>
      <div className={`mt-3 border-t pt-2 text-[11px] opacity-80 ${tinted ? "border-foreground/15" : "border-white/20"}`}>
        Apple Calendar · updates on schedule
      </div>
    </div>
  );
}

/* ---------------- Berry — Launch Countdown ---------------- */
const LAUNCH_TASKS = ["QA", "Pricing page", "Press kit"] as const;

export function CountdownWidget({
  surface = "default",
  className = "",
  interactive = true,
}: {
  surface?: Surface;
  className?: string;
  interactive?: boolean;
}) {
  const [done, setDone] = useState<boolean[]>([true, false, false]);
  const dark = surface === "dark";
  const tinted = surface === "tinted";
  const left = done.filter((d) => !d).length;
  const filled = Math.round(((done.filter(Boolean).length) / done.length) * 10);
  return (
    <div
      className={`${cardBase} ${tinted ? "text-foreground" : "text-white"} ${className}`}
      style={{
        background: tinted ? "rgba(37,99,235,0.16)" : dark ? "#4C0519" : "#9F1239",
        color: tinted ? undefined : "#FFFFFF",
        border: tinted
          ? "1px solid rgba(37,99,235,0.28)"
          : dark
            ? "1px solid rgba(253,164,175,0.25)"
            : undefined,
      }}
    >
      <div className="flex items-center justify-between text-xs">
        <Kicker className="opacity-85">Thu, Jan 14</Kicker>
        <span className={`font-semibold ${tinted ? "text-accent-text" : "text-amber-300"}`}>
          {left} {left === 1 ? "task" : "tasks"} left
        </span>
      </div>
      <div className="mt-1 text-xl font-bold tracking-tight">Launch in 31 days</div>
      <div className="mt-3 grid grid-cols-10 gap-1" aria-hidden="true">
        {Array.from({ length: 10 }).map((_, i) => (
          <span
            key={i}
            className="h-1.5 rounded-full"
            style={{
              background: tinted
                ? i < filled
                  ? "var(--accent)"
                  : "rgba(15,23,42,0.18)"
                : i < filled
                  ? "#FFFFFF"
                  : "rgba(255,255,255,0.28)",
            }}
          />
        ))}
      </div>
      <div className="mt-3 flex flex-wrap gap-1.5">
        {LAUNCH_TASKS.map((label, idx) => (
          <button
            key={label}
            type="button"
            disabled={!interactive}
            onClick={() =>
              setDone((prev) => prev.map((v, i) => (i === idx ? !v : v)))
            }
            aria-pressed={done[idx]}
            aria-label={`${done[idx] ? "Mark incomplete" : "Mark complete"}: ${label}`}
            className="min-h-8 rounded-full px-2.5 text-xs font-medium transition hover:opacity-85 disabled:cursor-default"
            style={{
              background: tinted
                ? done[idx]
                  ? "rgba(37,99,235,0.22)"
                  : "rgba(15,23,42,0.08)"
                : done[idx]
                  ? "rgba(255,255,255,0.28)"
                  : "rgba(255,255,255,0.16)",
              textDecoration: done[idx] ? "line-through" : "none",
            }}
          >
            {done[idx] ? "✓ " : "○ "}
            {label}
          </button>
        ))}
      </div>
    </div>
  );
}

/* ---------------- Lime — Pickleball Scoreboard ---------------- */
export function PickleballWidget({
  surface = "default",
  className = "",
  interactive = true,
}: {
  surface?: Surface;
  className?: string;
  interactive?: boolean;
}) {
  const [score, setScore] = useState({ wins: 4, losses: 2 });
  const [last, setLast] = useState<"win" | "loss" | null>(null);
  const dark = surface === "dark";
  const pct = Math.round((score.wins / Math.max(1, score.wins + score.losses)) * 100);
  const undo = () => {
    if (last === "win") setScore((s) => ({ ...s, wins: Math.max(0, s.wins - 1) }));
    if (last === "loss") setScore((s) => ({ ...s, losses: Math.max(0, s.losses - 1) }));
    setLast(null);
  };
  return (
    <div
      className={`@container ${cardBase} ${className}`}
      style={{
        background: surface === "tinted" ? "rgba(37,99,235,0.16)" : dark ? "#1A2E05" : "#D9F99D",
        color: surface === "tinted" ? undefined : dark ? "#D9F99D" : "#1A2E05",
        border: dark ? "1px solid rgba(217,249,157,0.3)" : "1px solid rgba(26,46,5,0.14)",
      }}
    >
      <div className="flex items-center justify-between">
        <Kicker>Pickleball · {pct}% won</Kicker>
        <button
          type="button"
          disabled={!interactive || last === null}
          onClick={undo}
          aria-label="Undo last point"
          className="min-h-8 rounded-full px-2.5 text-xs font-bold transition enabled:hover:opacity-80 disabled:cursor-not-allowed disabled:opacity-40"
          style={{ background: dark ? "rgba(217,249,157,0.18)" : "rgba(26,46,5,0.12)" }}
        >
          Undo
        </button>
      </div>
      <div className="mt-3 grid grid-cols-2 gap-2.5">
        <button
          type="button"
          disabled={!interactive}
          onClick={() => {
            setScore((s) => ({ ...s, wins: s.wins + 1 }));
            setLast("win");
          }}
          aria-label={`Record a win. Wins: ${score.wins}`}
          className="rounded-2xl px-3 py-2.5 text-center transition enabled:hover:opacity-85 enabled:active:scale-[0.97] disabled:cursor-default"
          style={{
            background: dark ? "rgba(217,249,157,0.14)" : "rgba(26,46,5,0.08)",
            border: dark ? "1px solid rgba(217,249,157,0.22)" : "1px solid rgba(26,46,5,0.14)",
          }}
        >
          <span className="block text-3xl font-extrabold tabular-nums">{score.wins}</span>
          <span className="mt-0.5 block whitespace-nowrap text-[11px] font-semibold opacity-80">Wins · tap +1</span>
        </button>
        <button
          type="button"
          disabled={!interactive}
          onClick={() => {
            setScore((s) => ({ ...s, losses: s.losses + 1 }));
            setLast("loss");
          }}
          aria-label={`Record a loss. Losses: ${score.losses}`}
          className="rounded-2xl px-3 py-2.5 text-center transition enabled:hover:opacity-85 enabled:active:scale-[0.97] disabled:cursor-default"
          style={{
            background: dark ? "rgba(217,249,157,0.14)" : "rgba(26,46,5,0.08)",
            border: dark ? "1px solid rgba(217,249,157,0.22)" : "1px solid rgba(26,46,5,0.14)",
          }}
        >
          <span className="block text-3xl font-extrabold tabular-nums">{score.losses}</span>
          <span className="mt-0.5 block whitespace-nowrap text-[11px] font-semibold opacity-80">Losses · tap +1</span>
        </button>
      </div>
    </div>
  );
}

/* ---------------- Adaptive — Water Tracker ---------------- */
export function WaterWidget({
  surface = "default",
  className = "",
  interactive = true,
}: {
  surface?: Surface;
  className?: string;
  interactive?: boolean;
}) {
  const [cups, setCups] = useState(6);
  const goal = 8;
  const dark = surface === "dark";
  const r = 26;
  const c = 2 * Math.PI * r;
  const tinted = surface === "tinted";
  return (
    <div
      className={`@container ${cardBase} ${className}`}
      style={{
        background: tinted
          ? "rgba(37,99,235,0.16)"
          : dark
            ? "#1C1F26"
            : "var(--surface)",
        color: tinted ? undefined : dark ? "#F8FAFC" : "var(--text)",
        border: dark ? "1px solid rgba(255,255,255,0.1)" : "1px solid var(--border)",
      }}
    >
      <div className="flex items-center justify-between">
        <Kicker className={dark ? "text-blue-400" : "text-blue-600"}>Water Tracker</Kicker>
        <span
          className="rounded-full px-2 py-0.5 text-[11px] font-semibold"
          style={{
            background: dark ? "rgba(34,197,94,0.16)" : "rgba(22,163,74,0.12)",
            color: dark ? "#4ADE80" : "#047857",
          }}
        >
          Local · Free
        </span>
      </div>
      <div className="mt-3 flex flex-wrap items-center gap-3 @[320px]:flex-nowrap">
        <div className="flex min-w-0 flex-1 items-center gap-2.5">
          <div className="relative h-14 w-14 shrink-0" aria-hidden="true">
            <svg viewBox="0 0 68 68" className="h-full w-full -rotate-90">
              <circle cx="34" cy="34" r={r} fill="none" strokeWidth="7" className="stroke-surface-2" />
              <circle
                cx="34"
                cy="34"
                r={r}
                fill="none"
                stroke="#2563EB"
                strokeWidth="7"
                strokeLinecap="round"
                strokeDasharray={c}
                strokeDashoffset={c - (Math.min(cups, goal) / goal) * c}
                className="transition-all duration-300"
              />
            </svg>
            <span className="absolute inset-0 flex items-center justify-center text-xs font-bold tabular-nums">
              {cups}/{goal}
            </span>
          </div>
          <div className="min-w-0 flex-1">
            <div className="text-base font-bold leading-tight tracking-tight">
              {cups} of {goal} cups
            </div>
            <div className="mt-0.5 text-xs" style={{ color: dark ? "#94A3B8" : undefined }}>
              {goal - cups === 0
                ? "Goal reached ✓"
                : `${goal - cups} ${goal - cups === 1 ? "cup" : "cups"} to goal`}
            </div>
          </div>
        </div>
        <div className="flex shrink-0 items-center gap-1.5">
          <button
            type="button"
            disabled={!interactive}
            onClick={() => setCups((v) => Math.min(goal, v + 1))}
            aria-label="Add one cup"
            className="flex h-9 w-9 items-center justify-center rounded-full bg-accent text-xs font-bold text-white transition hover:bg-accent-hover disabled:cursor-default"
          >
            +1
          </button>
          <button
            type="button"
            disabled={!interactive}
            onClick={() => setCups((v) => Math.max(0, v - 1))}
            aria-label="Remove one cup"
            className="min-h-8 rounded-full bg-surface-2 px-2 text-[11px] font-medium text-foreground transition hover:opacity-80 disabled:cursor-default"
          >
            Undo
          </button>
        </div>
      </div>
    </div>
  );
}

/* ---------------- Adaptive data widgets ---------------- */
function AdaptiveShell({
  children,
  className = "",
}: {
  children: React.ReactNode;
  className?: string;
}) {
  return (
    <div
      className={`${cardBase} bg-surface text-foreground border border-border ${className}`}
    >
      {children}
    </div>
  );
}

export function GithubWidget({ className = "" }: { className?: string }) {
  return (
    <AdaptiveShell className={className}>
      <div className="flex items-center justify-between">
        <Kicker className="text-accent-text">GitHub PRs &amp; CI</Kicker>
        <span className="rounded-full bg-success-soft px-2 py-0.5 text-[11px] font-semibold text-success">
          3 open
        </span>
      </div>
      <ul className="mt-3 space-y-2 text-[13px]">
        {[
          ["feat: widget picker filter", "Checks passing"],
          ["fix: hydration wrap at goal", "Checks passing"],
          ["chore: timeline guardrails", "1 pending"],
        ].map(([t, s]) => (
          <li key={t} className="flex items-center justify-between gap-2">
            <span className="truncate font-medium">{t}</span>
            <span className={s === "Checks passing" ? "shrink-0 text-success" : "shrink-0 text-muted"}>
              {s === "Checks passing" ? "✓ " : "… "}
              {s}
            </span>
          </li>
        ))}
      </ul>
      <p className="mt-3 text-[11px] text-muted">PAT in Keychain · rate-limit keeps last snapshot</p>
    </AdaptiveShell>
  );
}

export function McpWidget({ className = "" }: { className?: string }) {
  return (
    <AdaptiveShell className={className}>
      <div className="flex items-center justify-between">
        <Kicker className="text-accent-text">Remote MCP Ops</Kicker>
        <span className="rounded-full bg-success-soft px-2 py-0.5 font-mono text-[11px] font-semibold text-success">
          READ-ONLY
        </span>
      </div>
      <div className="mt-3 flex flex-wrap gap-1.5">
        {["get_repo_prs", "list_issues", "get_deploy_status"].map((t) => (
          <span
            key={t}
            className="rounded-lg bg-surface-2 px-2 py-1 font-mono text-[11px] font-semibold"
          >
            {t}()
          </span>
        ))}
      </div>
      <p className="mt-3 text-[11px] text-muted">
        POST /mcp · 8s timeout · write tools blocked when read-only
      </p>
    </AdaptiveShell>
  );
}

export function HealthWidget({ className = "" }: { className?: string }) {
  return (
    <AdaptiveShell className={className}>
      <div className="flex items-center justify-between">
        <Kicker className="text-accent-text">Health · Today</Kicker>
        <span className="rounded-full bg-accent-soft px-2 py-0.5 text-[11px] font-semibold text-accent-text">
          When unlocked
        </span>
      </div>
      <div className="mt-2 text-2xl font-extrabold tabular-nums tracking-tight">
        7,842 <span className="text-sm font-semibold text-muted">steps</span>
      </div>
      <div className="mt-3 h-2 overflow-hidden rounded-full bg-surface-2" aria-hidden="true">
        <div className="h-full w-[78%] rounded-full bg-accent transition-all duration-300" />
      </div>
      <p className="mt-2 text-[11px] text-muted">2,158 to goal · locked shows last snapshot</p>
    </AdaptiveShell>
  );
}

export function RunWidget({ className = "" }: { className?: string }) {
  return (
    <AdaptiveShell className={className}>
      <div className="flex items-center justify-between">
        <Kicker className="text-accent-text">Run Window</Kicker>
        <span className="rounded-full bg-success-soft px-2 py-0.5 text-[11px] font-semibold text-success">
          Open-Meteo
        </span>
      </div>
      <div className="mt-2 text-xl font-bold tracking-tight">Best at 7:30 AM</div>
      <p className="mt-1 text-[13px] text-muted">
        14° · light wind · dry until 9 — rounded ~1 km from you.
      </p>
      <p className="mt-3 text-[11px] text-muted">No API key · honest hourly cadence</p>
    </AdaptiveShell>
  );
}

/* Lock Screen accessories row */
export function LockAccessories({ className = "" }: { className?: string }) {
  return (
    <div className={`grid grid-cols-3 gap-2.5 ${className}`}>
      <div className="flex flex-col items-center gap-1.5 rounded-2xl bg-black/25 px-2 py-3 text-center text-white backdrop-blur">
        <span className="flex h-11 w-11 items-center justify-center rounded-full bg-[#1D4ED8] text-sm font-extrabold">
          24m
        </span>
        <span className="text-[11px] font-medium text-white/85">Next meeting</span>
      </div>
      <div className="flex flex-col items-center justify-center gap-1 rounded-2xl bg-black/25 px-2 py-3 text-center text-white backdrop-blur">
        <span className="text-sm font-extrabold tabular-nums">6/8 cups</span>
        <span className="text-[11px] font-medium text-white/85">Hydration</span>
      </div>
      <div className="flex flex-col items-center justify-center gap-1 rounded-2xl bg-black/25 px-2 py-3 text-center text-white backdrop-blur">
        <span className="text-sm font-extrabold">31 days</span>
        <span className="text-[11px] font-medium text-white/85">To launch</span>
      </div>
    </div>
  );
}
