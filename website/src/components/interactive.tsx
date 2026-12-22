"use client";

import { useState } from "react";
import { SUPPORT_EMAIL, type Template } from "@/data/content";
import {
  CountdownWidget,
  GithubWidget,
  HealthWidget,
  McpWidget,
  MeetingWidget,
  PickleballWidget,
  RunWidget,
  WaterWidget,
} from "./widgets";

export function TemplateWidget({ kind, surface = "default" }: { kind: Template["kind"]; surface?: "default" | "dark" | "tinted" }) {
  switch (kind) {
    case "meeting":
      return <MeetingWidget surface={surface} />;
    case "countdown":
      return <CountdownWidget surface={surface} />;
    case "pickleball":
      return <PickleballWidget surface={surface} />;
    case "github":
      return <GithubWidget />;
    case "mcp":
      return <McpWidget />;
    case "health":
      return <HealthWidget />;
    case "run":
      return <RunWidget />;
    default:
      return <WaterWidget surface={surface} />;
  }
}

/* ---------------- Surface switcher (Light / Dark / Tinted) ---------------- */
type SurfaceMode = "default" | "dark" | "tinted";

export function SurfaceSwitcher() {
  const [mode, setMode] = useState<SurfaceMode>("default");
  const modes: { key: SurfaceMode; label: string }[] = [
    { key: "default", label: "Default" },
    { key: "dark", label: "Dark" },
    { key: "tinted", label: "Tinted" },
  ];
  return (
    <div>
      <div
        className="inline-flex rounded-full border border-border bg-surface-2 p-1"
        role="group"
        aria-label="Widget surface"
      >
        {modes.map((m) => (
          <button
            key={m.key}
            type="button"
            onClick={() => setMode(m.key)}
            aria-pressed={mode === m.key}
            className={`min-h-10 rounded-full px-4 text-sm font-semibold transition ${
              mode === m.key ? "bg-surface text-foreground shadow-sm" : "text-muted hover:text-foreground"
            }`}
          >
            {m.label}
          </button>
        ))}
      </div>
      <div className="wallpaper mt-5 grid gap-5 rounded-[28px] border border-border p-6 sm:grid-cols-3">
        <MeetingWidget surface={mode} />
        <CountdownWidget surface={mode} interactive={false} />
        <PickleballWidget surface={mode} interactive={false} />
      </div>
      <p className="mt-3 text-sm text-muted">
        {mode === "default" && "Full colour, exactly as designed — Cobalt, Berry, and Lime keep their identity."}
        {mode === "dark" && "Deep dark surfaces (#172554 / #4C0519 / #1A2E05) for Dark Home Screens."}
        {mode === "tinted" && "iOS Tinted mode swaps solid fills for a translucent accent wash — headlines stay accentable."}
      </p>
    </div>
  );
}

/* ---------------- Widget picker toggle mock ---------------- */
export function PickerToggle() {
  const [on, setOn] = useState(true);
  return (
    <div className="flex items-center justify-between gap-4 rounded-full border border-border bg-surface px-5 py-3 shadow-sm">
      <div>
        <p className="text-sm font-semibold">Show in Widget Picker</p>
        <p className="text-xs text-muted">
          {on ? "Visible when you add a widget on iOS" : "Hidden from the picker (still editable here)"}
        </p>
      </div>
      <button
        type="button"
        role="switch"
        aria-checked={on}
        aria-label="Show in Widget Picker"
        onClick={() => setOn((v) => !v)}
        className={`relative h-8 w-[52px] shrink-0 rounded-full transition ${on ? "bg-success" : "bg-surface-3"}`}
      >
        <span
          className={`absolute top-1 h-6 w-6 rounded-full bg-white shadow transition-all ${on ? "left-6" : "left-1"}`}
        />
      </button>
    </div>
  );
}

/* ---------------- Contact form (composes a mailto) ---------------- */
export function ContactForm() {
  const [topic, setTopic] = useState("Widget help");
  const topics = ["Widget help", "BYOK", "Privacy", "Other"];
  const [sent, setSent] = useState(false);

  function onSubmit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    const fd = new FormData(e.currentTarget);
    const subject = encodeURIComponent(`AI Widget Maker — ${topic}`);
    const body = encodeURIComponent(
      `Name: ${String(fd.get("name") ?? "")}\nTopic: ${topic}\nWidget: ${String(fd.get("widget") ?? "—")}\n\n${String(fd.get("message") ?? "")}`
    );
    window.location.href = `mailto:${SUPPORT_EMAIL}?subject=${subject}&body=${body}`;
    setSent(true);
  }

  const field =
    "min-h-[52px] w-full rounded-2xl border border-border bg-surface-2 px-4 py-3 text-[15px] outline-none transition focus:border-accent focus:bg-surface";

  return (
    <form onSubmit={onSubmit} className="rounded-[28px] border border-border bg-surface p-6 shadow-sm sm:p-8">
      <div className="grid gap-4 sm:grid-cols-2">
        <div>
          <label htmlFor="contact-name" className="mb-1.5 block text-sm font-semibold">
            Name
          </label>
          <input id="contact-name" name="name" required autoComplete="name" className={field} />
        </div>
        <div>
          <label htmlFor="contact-widget" className="mb-1.5 block text-sm font-semibold">
            Widget name <span className="font-normal text-muted">(optional)</span>
          </label>
          <input id="contact-widget" name="widget" className={field} placeholder="e.g. Water Tracker" />
        </div>
      </div>
      <fieldset className="mt-5">
        <legend className="mb-2 text-sm font-semibold">Topic</legend>
        <div className="flex flex-wrap gap-2">
          {topics.map((t) => (
            <button
              key={t}
              type="button"
              onClick={() => setTopic(t)}
              aria-pressed={topic === t}
              className={`min-h-10 rounded-full px-4 text-sm font-semibold transition ${
                topic === t ? "bg-ink text-white" : "border border-border bg-surface-2 text-muted hover:text-foreground"
              }`}
            >
              {t}
            </button>
          ))}
        </div>
      </fieldset>
      <div className="mt-5">
        <label htmlFor="contact-message" className="mb-1.5 block text-sm font-semibold">
          Message
        </label>
        <textarea
          id="contact-message"
          name="message"
          required
          rows={5}
          className={`${field} resize-y`}
          placeholder="Tell us what you were trying to do…"
        />
      </div>
      <button
        type="submit"
        className="mt-6 inline-flex min-h-[52px] items-center rounded-full bg-accent px-7 text-base font-semibold text-white shadow-md transition hover:bg-accent-hover"
      >
        Send message
      </button>
      {sent && (
        <p role="status" className="mt-3 text-sm font-medium text-success">
          ✓ Opening your mail app — we’ll reply by email.
        </p>
      )}
      <p className="mt-3 font-mono text-[11px] tracking-wide text-muted">
        OPENS YOUR MAIL APP · MESSAGES ARE NOT STORED ON THIS SITE
      </p>
    </form>
  );
}
