#!/usr/bin/env python3
"""
Generates 140 curated, visually diverse WidgetSpec templates for Cloudflare D1 seeding.
Output: BackendProxy/scripts/templates_seed.json
Every template is later verified by the real Swift `WidgetSpecValidator` unit test.
"""
import json
import re
from pathlib import Path

# 12 MIT-inspired aesthetic skins exercising all 12 built-in iOS fonts,
# 5 border styles, 4 background patterns, and custom hex gradients.
SKINS = {
    "editorial":  {"theme": "cream",    "bg": "FBF7EE", "end": "F2EAD7", "ink": "292524", "font": "georgia",            "border": "inset", "pattern": "none",    "dir": "vertical",   "accent": "amber"},
    "neon":       {"theme": "obsidian", "bg": "09090B", "end": "18181B", "ink": "D9F99D", "font": "menlo",              "border": "glow",  "pattern": "grid",    "dir": "radial",     "accent": "lime"},
    "typewriter": {"theme": "cream",    "bg": "F5EFE6", "end": "E8DFD1", "ink": "1C1917", "font": "americanTypewriter", "border": "thin",  "pattern": "dots",    "dir": "vertical",   "accent": "coral"},
    "swiss":      {"theme": "adaptive", "bg": "FFFFFF", "end": None,     "ink": "0F172A", "font": "helveticaNeue",      "border": "thin",  "pattern": "none",    "dir": "vertical",   "accent": "red"},
    "catppuccin": {"theme": "obsidian", "bg": "1E1E2E", "end": "313244", "ink": "CDD6F4", "font": "rounded",            "border": "glow",  "pattern": "dots",    "dir": "diagonal",   "accent": "purple"},
    "nord":       {"theme": "slate",    "bg": "2E3440", "end": "3B4252", "ink": "ECEFF4", "font": "avenirNext",         "border": "thin",  "pattern": "none",    "dir": "diagonal",   "accent": "cyan"},
    "rosepine":   {"theme": "plum",     "bg": "191724", "end": "26233A", "ink": "E0DEF4", "font": "serif",              "border": "inset", "pattern": "none",    "dir": "vertical",   "accent": "pink"},
    "tokyo":      {"theme": "cobalt",   "bg": "1A1B26", "end": "24283B", "ink": "C0CAF5", "font": "monospaced",         "border": "glow",  "pattern": "grid",    "dir": "diagonal",   "accent": "blue"},
    "matcha":     {"theme": "emerald",  "bg": "064E3B", "end": "0F766E", "ink": "ECFDF5", "font": "optima",             "border": "inset", "pattern": "stripes", "dir": "diagonal",   "accent": "mint"},
    "sunset":     {"theme": "berry",    "bg": "9F1239", "end": "D97706", "ink": "FFFBEB", "font": "futura",             "border": "none",  "pattern": "none",    "dir": "diagonal",   "accent": "yellow"},
    "espresso":   {"theme": "obsidian", "bg": "1C1410", "end": "2F221B", "ink": "FDE68A", "font": "copperplate",        "border": "inset", "pattern": "stripes", "dir": "vertical",   "accent": "amber"},
    "brutalist":  {"theme": "lime",     "bg": "D9F99D", "end": None,     "ink": "09090B", "font": "system",             "border": "bold",  "pattern": "dots",    "dir": "vertical",   "accent": "ink"},
    "lavender":   {"theme": "plum",     "bg": "F3E8FF", "end": "E0E7FF", "ink": "312E81", "font": "rounded",            "border": "thin",  "pattern": "dots",    "dir": "diagonal",   "accent": "indigo"},
    "blush":      {"theme": "cream",    "bg": "FFF1F2", "end": "FFE4E6", "ink": "881337", "font": "avenirNext",         "border": "thin",  "pattern": "none",    "dir": "horizontal", "accent": "pink"},
    "ocean":      {"theme": "cobalt",   "bg": "0C4A6E", "end": "1D4ED8", "ink": "F0F9FF", "font": "futura",             "border": "none",  "pattern": "stripes", "dir": "diagonal",   "accent": "cyan"},
}

SKIN_ORDER = list(SKINS.keys())
SF_RE = re.compile(r"^[a-z0-9.]+$")


# Node helpers
def vstack(children, spacing=8, alignment="leading", surface=None):
    d = {"type": "vStack", "spacing": spacing, "alignment": alignment, "children": children}
    if surface: d["surfaceColor"] = surface
    return d

def hstack(children, spacing=8, surface=None):
    d = {"type": "hStack", "spacing": spacing, "children": children}
    if surface: d["surfaceColor"] = surface
    return d

def zstack(children, alignment="topTrailing", surface=None):
    d = {"type": "zStack", "alignment": alignment, "children": children}
    if surface: d["surfaceColor"] = surface
    return d

def spacer(): return {"type": "spacer"}
def divider(): return {"type": "divider"}

def icon(sym, size=13, color="accent", chip=True):
    assert SF_RE.match(sym), f"Bad SF symbol: {sym}"
    return {"type": "icon", "sfSymbol": sym, "size": size, "color": color, "chip": chip}

def text(content, style="body", max_lines=2, bind_key=None, color=None):
    d = {"type": "text", "content": content, "style": style, "maxLines": max_lines}
    if bind_key: d["bindKey"] = bind_key
    if color: d["color"] = color
    return d

def badge(label, color="accent", bind_key=None):
    d = {"type": "badge", "label": label, "color": color}
    if bind_key: d["bindKey"] = bind_key
    return d

def delta(key, suffix="%", pos="mint", neg="coral"):
    return {"type": "deltaBadge", "valueBindKey": key, "suffix": suffix, "positiveColor": pos, "negativeColor": neg}

def progress_bar(val, goal, label=None, color="accent"):
    d = {"type": "progressBar", "valueBindKey": val, "goalBindKey": goal, "color": color}
    if label: d["label"] = label
    return d

def progress_ring(val, goal, unit="", color="accent"):
    return {"type": "progressRing", "valueBindKey": val, "goalBindKey": goal, "unitLabel": unit, "color": color}

def dot_matrix(total, comp, tot_key, color="accent"):
    return {"type": "dotMatrix", "totalDots": total, "completedBindKey": comp, "totalBindKey": tot_key, "color": color}

def checklist(key="tasks", color="accent"):
    return {"type": "checklist", "itemsBindKey": key, "checkedColor": color}

def bullet_list(key="bullets", fallback=None):
    return {"type": "bulletList", "bindKey": key, "fallbackItems": fallback or []}

def bar_chart(vals, labels=None, max_bars=7, color="accent", hi=None):
    d = {"type": "barChart", "valuesBindKey": vals, "maxBars": max_bars, "color": color}
    if labels: d["labelsBindKey"] = labels
    if hi: d["highlightColor"] = hi
    return d

def sparkline(vals, color="accent", filled=True, height=34):
    return {"type": "sparkline", "valuesBindKey": vals, "color": color, "filled": filled, "height": height}

def heatmap(vals, cols=7, color="green", max_int=5):
    return {"type": "heatmap", "valuesBindKey": vals, "columns": cols, "color": color, "maxIntensity": max_int}

def gauge(val, mn=0, mx=100, label=None, unit=None, style="arc", color="accent"):
    d = {"type": "gauge", "valueBindKey": val, "minValue": mn, "maxValue": mx, "style": style, "color": color}
    if label: d["label"] = label
    if unit: d["unitLabel"] = unit
    return d

def stacked_bar(segments, height=8, show_legend=True):
    return {"type": "stackedBar", "segments": segments, "height": height, "showLegend": show_legend}

def activity_rings(rings, size=68):
    return {"type": "activityRings", "rings": rings, "size": size}

def week_strip(key="days", color="accent"):
    return {"type": "weekStrip", "highlightedDaysBindKey": key, "color": color}

def mini_calendar(key="days", color="accent"):
    return {"type": "miniCalendar", "highlightedDaysBindKey": key, "color": color}

def rel_date(key, style="relative", fallback="Soon", color="accent"):
    return {"type": "relativeDate", "timestampBindKey": key, "style": style, "fallbackText": fallback, "color": color}

def qr_code(content, bind_key=None, size=74, color=None):
    d = {"type": "qrCode", "content": content, "size": size}
    if bind_key: d["bindKey"] = bind_key
    if color: d["color"] = color
    return d

def btn(label, action, style="primary", color="accent"):
    return {"type": "actionButton", "label": label, "style": style, "color": color, "action": action}

def inc(key, step=1, mn=None, mx=None, wrap=False):
    d = {"type": "incrementCounter", "counterKey": key, "step": step, "wrapToZero": wrap}
    if mn is not None: d["minValue"] = mn
    if mx is not None: d["maxValue"] = mx
    return d

def undo(): return {"type": "undoCounter", "historyKey": "undoStack"}

def toggle_btn(label, key, on_l="ON", off_l="OFF", on_c="mint", off_c="muted", sym="checkmark.circle.fill"):
    return {"type": "toggleButton", "label": label, "stateKey": key, "onLabel": on_l, "offLabel": off_l, "onColor": on_c, "offColor": off_c, "icon": sym}

def stepper(key, step=1, mn=0, mx=100, unit=None, label=None, color="accent"):
    d = {"type": "stepper", "counterKey": key, "step": step, "minValue": mn, "maxValue": mx, "color": color}
    if unit: d["unitLabel"] = unit
    if label: d["label"] = label
    return d

def quick_add(key, amounts, unit=None, mx=None, color="accent"):
    d = {"type": "quickAddRow", "counterKey": key, "amounts": amounts, "color": color}
    if unit: d["unitLabel"] = unit
    if mx is not None: d["maxValue"] = mx
    return d

def state_picker(key, options, color="accent"):
    return {"type": "statePicker", "stateKey": key, "options": options, "color": color}

def score_grid(l_lbl, l_key, l_col, r_lbl, r_key, r_col):
    return {
        "type": "scoreGrid",
        "left":  {"label": l_lbl, "bindKey": l_key, "color": l_col, "action": inc(l_key, 1)},
        "right": {"label": r_lbl, "bindKey": r_key, "color": r_col, "action": inc(r_key, 1)},
    }


def make_tpl(tid, title, category, description, skin_name, family, sym, root, snapshot, acc_title=None, acc_sub=""):
    assert len(title) <= 32, f"Title too long ({len(title)}): {title}"
    assert SF_RE.match(sym), f"Bad icon symbol: {sym}"
    skin = SKINS[skin_name]
    acc_t = (acc_title or title)[:40]
    spec = {
        "schemaVersion": 1,
        "id": tid,
        "title": title,
        "kind": "custom",
        "surfaceTheme": skin["theme"],
        "accentColor": skin["accent"],
        "fontDesign": skin["font"],
        "customBgHex": skin["bg"],
        "customInkHex": skin["ink"],
        "gradientDirection": skin["dir"],
        "borderStyle": skin["border"],
        "backgroundPattern": skin["pattern"],
        "preferredFamily": family,
        "refreshPolicy": {"mode": "local", "cadence": "manualTap"},
        "dataSourceBindings": [{"sourceType": "local", "readOnly": True}],
        "allowedDomains": [],
        "accessorySummary": {"title": acc_t, "subtitle": acc_sub[:32], "sfSymbol": sym},
        "rootNode": root,
    }
    if skin["end"]:
        spec["customBgEndHex"] = skin["end"]
    return {
        "id": tid,
        "title": title,
        "category": category,
        "description": description,
        "spec": {
            "spec": spec,
            "initialSnapshot": snapshot,
            "showcaseFamily": family,
            "sourceLabel": "Local",
        },
    }


def header(sym, kicker, right=None, color="accent"):
    children = [icon(sym, 13, color, chip=True), text(kicker.upper(), "kicker", 1, color=color), spacer()]
    if right:
        if isinstance(right, list): children.extend(right)
        else: children.append(right)
    return hstack(children, spacing=6)


def small_quote(tid, title, desc, skin, sym, kicker, quote, author, cat="Aesthetic"):
    return make_tpl(tid, title, cat, desc, skin, "small", sym,
        vstack([
            hstack([icon(sym, 12, "accent", True), text(kicker.upper(), "kicker", 1, color="accent")]),
            spacer(),
            text(quote, "body", 4, bind_key="quote"),
            text(author, "caption", 1, bind_key="author", color="muted"),
        ], spacing=6),
        {"strings": {"quote": quote, "author": author}},
        acc_title=title)

def med_quote(tid, title, desc, skin, sym, kicker, quote, author, tag, cat="Aesthetic"):
    return make_tpl(tid, title, cat, desc, skin, "medium", sym,
        vstack([
            header(sym, kicker, badge(tag, "accent")),
            text(quote, "headline", 3, bind_key="quote"),
            text(author, "caption", 1, bind_key="author", color="muted"),
        ], spacing=8),
        {"strings": {"quote": quote, "author": author}},
        acc_title=title)

def small_progress(tid, title, desc, skin, sym, kicker, val, goal, unit, step=1, btn_lbl="+1", cat="Habits"):
    return make_tpl(tid, title, cat, desc, skin, "small", sym,
        vstack([
            header(sym, kicker, btn(btn_lbl, inc("count", step, 0, goal * 2), "primary", "accent")),
            spacer(),
            text("{count}", "metric", 1),
            progress_bar("count", "goal", f"Goal: {goal} {unit}".strip(), "accent"),
        ], spacing=6),
        {"numbers": {"count": val, "goal": goal}},
        acc_title=f"{{count}}/{{goal}} {unit}".strip())

def med_progress(tid, title, desc, skin, sym, kicker, headline, val, goal, unit, step=1, btn_lbl="+1", cat="Habits", with_undo=True):
    rights = ([btn("Undo", undo(), "undoPill", "muted")] if with_undo else []) + [btn(btn_lbl, inc("count", step, 0, goal * 2), "primary", "accent")]
    return make_tpl(tid, title, cat, desc, skin, "medium", sym,
        vstack([
            header(sym, kicker, rights),
            text(headline, "headline", 1),
            progress_bar("count", "goal", f"Target: {goal} {unit}".strip(), "accent"),
        ], spacing=10),
        {"numbers": {"count": val, "goal": goal}},
        acc_title=f"{{count}}/{{goal}} {unit}".strip())

def small_ring(tid, title, desc, skin, sym, kicker, val, goal, unit, step=1, btn_lbl="+1", cat="Habits"):
    return make_tpl(tid, title, cat, desc, skin, "small", sym,
        vstack([
            header(sym, kicker, btn(btn_lbl, inc("count", step, 0, goal * 2), "primary", "accent")),
            spacer(),
            hstack([spacer(), progress_ring("count", "goal", unit, "accent"), spacer()]),
            spacer(),
        ], spacing=4),
        {"numbers": {"count": val, "goal": goal}},
        acc_title=f"{{count}}/{{goal}} {unit}".strip())

def med_checklist(tid, title, desc, skin, sym, kicker, items, cat="Habits", badge_text=None):
    right = badge(badge_text, "accent") if badge_text else badge("{tasksRemainingLabel}", "accent", bind_key="tasksRemainingLabel")
    return make_tpl(tid, title, cat, desc, skin, "medium", sym,
        vstack([
            header(sym, kicker, right),
            checklist("tasks", "accent"),
        ], spacing=8),
        {"checklists": {"tasks": [{"label": lbl, "done": done} for lbl, done in items]}},
        acc_title=title)

def large_checklist(tid, title, desc, skin, sym, kicker, subline, items, cat="Productivity"):
    return make_tpl(tid, title, cat, desc, skin, "large", sym,
        vstack([
            header(sym, kicker, badge("{tasksRemainingLabel}", "accent", bind_key="tasksRemainingLabel")),
            text(subline, "body", 1, color="muted"),
            checklist("tasks", "accent"),
            progress_bar("completedCount", "totalCount", "Completed", "accent"),
        ], spacing=9),
        {"checklists": {"tasks": [{"label": lbl, "done": done} for lbl, done in items]}},
        acc_title=title)

def small_countdown(tid, title, desc, skin, sym, kicker, headline, iso_ts, days_left, total_days, cat="Countdowns"):
    return make_tpl(tid, title, cat, desc, skin, "small", sym,
        vstack([
            hstack([icon(sym, 12, "accent", True), text(kicker.upper(), "kicker", 1, color="accent")]),
            spacer(),
            text(headline, "headline", 1),
            rel_date("target", "relative", f"in {days_left}d", "accent"),
            dot_matrix(min(10, max(5, total_days)), "done", "total", "accent"),
        ], spacing=5),
        {"timestamps": {"target": iso_ts}, "numbers": {"done": max(1, min(total_days - 1, total_days - days_left)), "total": total_days}},
        acc_title=title)

def med_countdown(tid, title, desc, skin, sym, kicker, headline, subline, iso_ts, days_done, total_days, badge_txt, cat="Countdowns"):
    return make_tpl(tid, title, cat, desc, skin, "medium", sym,
        vstack([
            header(sym, kicker, badge(badge_txt, "accent")),
            text(headline, "headline", 1),
            rel_date("target", "relative", subline, "accent"),
            progress_bar("done", "total", subline, "accent"),
        ], spacing=8),
        {"timestamps": {"target": iso_ts}, "numbers": {"done": days_done, "total": total_days}},
        acc_title=title)

def med_spark(tid, title, desc, skin, sym, kicker, metric, pct, values, cat="Finance"):
    return make_tpl(tid, title, cat, desc, skin, "medium", sym,
        vstack([
            header(sym, kicker, delta("changePct", "%", "mint", "coral")),
            text(metric, "headline", 1, bind_key="metricLabel"),
            sparkline("series", "accent", True, 38),
        ], spacing=8),
        {"strings": {"metricLabel": metric}, "numbers": {"changePct": pct}, "numberArrays": {"series": values}},
        acc_title=f"{metric}")

def small_spark(tid, title, desc, skin, sym, kicker, metric, pct, values, cat="Finance"):
    return make_tpl(tid, title, cat, desc, skin, "small", sym,
        vstack([
            header(sym, kicker, delta("changePct", "%", "mint", "coral")),
            text(metric, "headline", 1, bind_key="metricLabel"),
            spacer(),
            sparkline("series", "accent", True, 34),
        ], spacing=5),
        {"strings": {"metricLabel": metric}, "numbers": {"changePct": pct}, "numberArrays": {"series": values}},
        acc_title=metric)

def med_barchart(tid, title, desc, skin, sym, kicker, headline, values, labels, step=1, btn_lbl="+1", cat="Productivity"):
    return make_tpl(tid, title, cat, desc, skin, "medium", sym,
        vstack([
            header(sym, kicker, btn(btn_lbl, inc("today", step, 0, 500), "primary", "accent")),
            text(headline, "body", 1, color="muted"),
            bar_chart("series", "labels", len(values), "accent", "mint"),
        ], spacing=8),
        {"numbers": {"today": values[-1]}, "numberArrays": {"series": values}, "stringArrays": {"labels": labels}},
        acc_title=title)

def med_score(tid, title, desc, skin, sym, kicker, l_lbl, l_val, l_col, r_lbl, r_val, r_col, cat="Fun & Social"):
    return make_tpl(tid, title, cat, desc, skin, "medium", sym,
        vstack([
            header(sym, kicker, btn("Undo", undo(), "undoPill", "muted")),
            score_grid(l_lbl, "leftScore", l_col, r_lbl, "rightScore", r_col),
        ], spacing=8),
        {"numbers": {"leftScore": l_val, "rightScore": r_val}},
        acc_title=f"{l_lbl} {{leftScore}} : {r_lbl} {{rightScore}}")

def med_heatmap(tid, title, desc, skin, sym, kicker, days28, today, max_i=5, unit="pt", cat="Habits"):
    return make_tpl(tid, title, cat, desc, skin, "medium", sym,
        vstack([
            header(sym, kicker, stepper("today", 1, 0, max_i, unit, None, "accent")),
            heatmap("days28", 7, "accent", max_i),
        ], spacing=8),
        {"numbers": {"today": today}, "numberArrays": {"days28": days28}},
        acc_title=title)

def med_stacked(tid, title, desc, skin, sym, kicker, headline, segs, snap_nums, quick_key=None, quick_amts=None, unit=None, cat="Finance"):
    children = [
        header(sym, kicker, delta("trendPct", "%", "mint", "coral") if "trendPct" in snap_nums else None),
        text(headline, "headline", 1),
        stacked_bar(segs, 10, True),
    ]
    if quick_key and quick_amts:
        children.append(quick_add(quick_key, quick_amts, unit, None, "accent"))
    return make_tpl(tid, title, cat, desc, skin, "medium", sym,
        vstack(children, spacing=8),
        {"numbers": snap_nums},
        acc_title=title)

def large_calendar(tid, title, desc, skin, sym, kicker, badge_txt, milestones, segs, nums, cat="Productivity"):
    return make_tpl(tid, title, cat, desc, skin, "large", sym,
        vstack([
            header(sym, kicker, badge(badge_txt, "accent")),
            mini_calendar("milestones", "accent"),
            stacked_bar(segs, 8, True),
        ], spacing=8),
        {"numbers": nums, "numberArrays": {"milestones": milestones}},
        acc_title=title)

def med_toggle_week(tid, title, desc, skin, sym, kicker, toggle_lbl, state_key, days, cat="Habits"):
    return make_tpl(tid, title, cat, desc, skin, "medium", sym,
        vstack([
            header(sym, kicker, toggle_btn(toggle_lbl, state_key, "DONE", "TODO", "mint", "muted", sym)),
            week_strip("days", "accent"),
        ], spacing=10),
        {"strings": {state_key: "ON"}, "numberArrays": {"days": days}},
        acc_title=title)

def med_picker_stepper(tid, title, desc, skin, sym, kicker, options, state_key, val_key, val, unit, cat="Fun & Social"):
    return make_tpl(tid, title, cat, desc, skin, "medium", sym,
        vstack([
            header(sym, kicker, stepper(val_key, 1, 0, 100, unit, None, "accent")),
            state_picker(state_key, options, "accent"),
        ], spacing=10),
        {"strings": {state_key: options[0]}, "numbers": {val_key: val}},
        acc_title=title)

def med_qr(tid, title, desc, skin, sym, kicker, heading, sub, payload, tag, cat="Fun & Social"):
    return make_tpl(tid, title, cat, desc, skin, "medium", sym,
        hstack([
            qr_code(payload, "qrPayload", 78),
            vstack([
                hstack([icon(sym, 12, "accent", True), text(kicker.upper(), "kicker", 1, color="accent")]),
                text(heading, "headline", 1, bind_key="heading"),
                text(sub, "body", 1, color="muted"),
                badge(tag, "accent"),
            ], spacing=5),
        ], spacing=12),
        {"strings": {"heading": heading, "qrPayload": payload}},
        acc_title=title)


# Build 140 distinct templates across 6 categories
cat_aesthetic = [
    med_quote("aes-stoic-morning", "Stoic Morning", "Daily Marcus Aurelius reminder on warm editorial paper.", "editorial", "quote.bubble.fill", "Daily Stoic", "You have power over your mind — not outside events.", "Marcus Aurelius", "Wisdom"),
    small_quote("aes-calm-breath", "Calm Breath", "Minimal grounding prompt to pause and exhale.", "lavender", "wind", "Pause", "Breathe in calm, breathe out rush.", "Daily Note"),
    small_quote("aes-one-thing", "One Thing", "Brutalist reminder to protect your top priority.", "brutalist", "star.fill", "Focus", "Do one meaningful thing well today.", "Reminder"),
    med_quote("aes-build-quiet", "Build Quietly", "Retro typewriter mantra for makers and writers.", "typewriter", "pencil.and.outline", "Maker Note", "Small daily pages turn into finished books.", "Studio Log", "Craft"),
    small_quote("aes-nord-zen", "Nordic Calm", "Clean frosted affirmation with subtle Nordic slate.", "nord", "snowflake", "Mindset", "Progress beats perfection every time.", "Note"),
    med_quote("aes-neon-ship", "Ship It Daily", "High-contrast terminal motto for late-night builders.", "neon", "terminal.fill", "Builder", "Make it exist first. Make it polished second.", "Ship Log", "Code"),
    small_quote("aes-rose-kind", "Be Kind", "Soft Rosé Pine reminder for gentle pacing.", "rosepine", "heart.fill", "Kindness", "Rest is part of the creative work.", "Mantra"),
    med_quote("aes-espresso-art", "Warm Editorial", "Copperplate literary quote on dark espresso canvas.", "espresso", "books.vertical.fill", "Reading", "Attention is the rarest form of generosity.", "Simone Weil", "Essay"),
    small_progress("aes-year-pct", "Year Progress", "Track how many days of the year have passed.", "swiss", "calendar", "Year 2026", 354, 365, "days", 1, "+1d", "Aesthetic"),
    small_progress("aes-month-bar", "Month Progress", "Minimalist December progress bar in Tokyo Night.", "tokyo", "clock.fill", "December", 20, 31, "days", 1, "+1d", "Aesthetic"),
    med_progress("aes-week-rhythm", "Week Progress", "Visual weekday meter to keep weekly pacing calm.", "matcha", "leaf.fill", "This Week", "Day {count} of {goal} this week", 5, 7, "days", 1, "+1d", "Aesthetic", False),
    small_quote("aes-word-day", "Word of the Day", "Curated aesthetic vocabulary card.", "blush", "text.book.closed.fill", "Word", "Apricity — the warmth of winter sun.", "Noun"),
    med_quote("aes-tokyo-focus", "Late Focus", "Tokyo Night quote card for deep evening work.", "tokyo", "moon.stars.fill", "Night Mode", "Protect the quiet hours before the world wakes.", "Journal", "Focus"),
    small_quote("aes-swiss-date", "Swiss Minimal", "Ultra-clean studio mantra with crisp hairline border.", "swiss", "square.fill", "Simple", "Less noise. More signal.", "Design"),
    med_quote("aes-matcha-slow", "Slow Morning", "Optima serif card for calm morning rituals.", "matcha", "cup.and.saucer.fill", "Ritual", "Start the day with light before screens.", "Morning", "Calm"),
    small_quote("aes-sunset-joy", "Golden Hour", "Vibrant sunset card celebrating small daily wins.", "sunset", "sun.max.fill", "Gratitude", "Notice three good things before sunset.", "Daily"),
    med_quote("aes-catppuccin-note", "Sticky Note", "Editable personal affirmation on Catppuccin Mocha.", "catppuccin", "note.text", "Pinned Note", "Call Mom, walk outside, finish slide deck.", "Today", "Note"),
    small_quote("aes-ocean-drift", "Ocean Drift", "Deep blue horizon quote for creative clarity.", "ocean", "water.waves", "Clarity", "Move at the pace of deep water.", "Note"),
    med_quote("aes-blush-aff", "Daily Affirmation", "Soft blush affirmation card with rounded typography.", "blush", "sparkles", "Affirm", "I am allowed to learn slowly and grow steadily.", "Self", "Calm"),
    small_quote("aes-typewriter-hi", "Mini Manifesto", "Compact typewriter reminder for your Home Screen.", "typewriter", "doc.text.fill", "Memo", "Write it down. Let it go. Keep moving.", "Memo"),
    med_stacked("aes-life-balance", "Day Balance Bar", "Split your day visually across Sleep, Work, and Joy.", "nord", "circle.grid.2x2.fill", "Day Split", "24-hour rhythm", [
        {"label": "Sleep", "valueBindKey": "sleep", "color": "indigo"},
        {"label": "Focus", "valueBindKey": "focus", "color": "cyan"},
        {"label": "Play", "valueBindKey": "play", "color": "mint"},
    ], {"sleep": 8, "focus": 8, "play": 8}, cat="Aesthetic"),
    med_toggle_week("aes-daily-sun", "Sunlit Days", "Highlight each day you stepped into morning sunlight.", "sunset", "sun.max.fill", "Morning Light", "Today", "sunOn", [1,2,3,4,5], cat="Aesthetic"),
    small_quote("aes-editorial-win", "Small Wins", "Celebrate tiny progress every afternoon.", "editorial", "checkmark.seal.fill", "Win", "Every small rep counts.", "Note"),
    med_quote("aes-brutalist-go", "No Excuses", "Bold acid-lime card to break procrastination.", "brutalist", "bolt.fill", "Action", "Start with five messy minutes right now.", "Push", "Focus"),
]

cat_habits = [
    small_ring("hab-water-ring", "Hydration Ring", "One-tap daily 8-cup water tracker.", "ocean", "drop.fill", "Water", 5, 8, "cups", 1, "+1", "Habits"),
    med_progress("hab-reading-pages", "Reading Goal", "Log +10 pages per session toward your daily target.", "editorial", "book.fill", "Reading", "{count} of {goal} pages", 40, 100, "pages", 10, "+10p", "Habits"),
    small_progress("hab-pushups", "100 Push-Ups", "Knock out sets of 20 push-ups throughout the day.", "brutalist", "figure.strengthtraining.traditional", "Strength", 60, 100, "reps", 20, "+20", "Habits"),
    med_heatmap("hab-28day-grid", "28-Day Habit Grid", "Color-coded habit intensity mosaic with daily stepper.", "neon", "square.grid.3x3.fill", "Streak Grid", [2,4,5,3,5,4,5, 3,5,4,5,5,2,4, 5,4,3,5,5,4,5, 4,5,5,3,4,5,4], 4, 5, "pt", "Habits"),
    small_ring("hab-meditate", "Meditation Mins", "Calm daily mindfulness ring in soft lavender.", "lavender", "brain.head.profile", "Mindful", 10, 20, "min", 5, "+5m", "Habits"),
    med_checklist("hab-skincare-am", "AM Skincare", "Check off cleanser, serum, moisturizer, and SPF.", "blush", "sparkles", "AM Skin", [("Cleanser", True), ("Vitamin C", True), ("Moisturizer", False), ("SPF 50", False)], "Habits"),
    med_checklist("hab-skincare-pm", "PM Skincare", "Evening wind-down skincare steps.", "rosepine", "moon.fill", "PM Skin", [("Double cleanse", True), ("Retinol", False), ("Eye cream", False), ("Night balm", False)], "Habits"),
    small_progress("hab-caffeine", "Caffeine Guard", "Stay under your daily coffee cup ceiling.", "espresso", "cup.and.saucer.fill", "Caffeine", 2, 4, "cups", 1, "+1", "Habits"),
    med_checklist("hab-vitamins", "Daily Vitamins", "Quick tap checklist for supplements and meds.", "matcha", "pills.fill", "Vitamins", [("Vitamin D", True), ("Omega-3", True), ("Magnesium", False), ("Electrolytes", False)], "Habits"),
    small_progress("hab-steps-k", "Step Goal (K)", "Log daily walks in 1K step increments.", "matcha", "figure.walk", "Steps", 6, 10, "K", 1, "+1K", "Habits"),
    med_progress("hab-clean-streak", "Zero-Sugar Streak", "Build an unbroken streak one day at a time.", "nord", "flame.fill", "Clean Streak", "{count} days sugar-free", 14, 30, "days", 1, "+1d", "Habits"),
    small_progress("hab-stretch", "Stretch Breaks", "Log short posture and eye-rest breaks.", "swiss", "figure.cooldown", "Stretch", 3, 6, "breaks", 1, "+1", "Habits"),
    med_toggle_week("hab-journal", "Daily Journal", "Mark off daily morning or evening journaling.", "typewriter", "book.closed.fill", "Journal", "Wrote", "wrote", [1,2,3,5,6], "Habits"),
    small_ring("hab-sleep-hrs", "Sleep Tracker", "Track nightly hours toward an 8-hour goal.", "catppuccin", "bed.double.fill", "Sleep", 7, 8, "hrs", 1, "+1h", "Habits"),
    med_barchart("hab-weekly-run", "Weekly Run Miles", "Track miles logged every day this week.", "sunset", "figure.run", "Running", "24.5 miles this week", [3, 0, 5, 2, 6, 4, 4.5], ["M","T","W","T","F","S","S"], 1, "+1mi", "Habits"),
    small_progress("hab-language", "Language Streak", "Keep your daily 15-minute study streak alive.", "tokyo", "globe", "Spanish", 15, 20, "min", 5, "+5m", "Habits"),
    med_stacked("hab-hydration-bar", "Smart Hydration", "Log exact bottle sizes above a visual gauge.", "ocean", "drop.fill", "Hydration", "1,250 of 2,500 ml", [
        {"label": "Morning", "valueBindKey": "am", "color": "cyan"},
        {"label": "Afternoon", "valueBindKey": "pm", "color": "blue"},
        {"label": "Left", "valueBindKey": "left", "color": "muted"},
    ], {"am": 750, "pm": 500, "left": 1250, "ml": 1250}, "ml", [150, 250, 500], "ml", "Habits"),
    small_progress("hab-floss", "Floss Streak", "Tiny nightly habit tracker that compounds.", "swiss", "face.smiling.fill", "Night", 12, 30, "days", 1, "+1d", "Habits"),
    med_toggle_week("hab-cold-plunge", "Cold Plunge", "Log each invigorating cold shower or plunge.", "nord", "snowflake", "Cold Reset", "Done", "cold", [1,3,4,6], "Habits"),
    med_progress("hab-fruit-veg", "5-a-Day Veggies", "Tap each serving of fruits and greens.", "matcha", "carrot.fill", "Nutrition", "{count} of {goal} servings", 3, 5, "srv", 1, "+1", "Habits"),
    make_tpl("hab-activity-rings", "Triple Activity", "Habits", "Move, Steps, and Mindfulness rings at a glance.", "catppuccin", "medium", "figure.run",
        hstack([
            activity_rings([
                {"label": "Move", "valueBindKey": "move", "goalBindKey": "moveGoal", "color": "coral"},
                {"label": "Steps", "valueBindKey": "steps", "goalBindKey": "stepGoal", "color": "mint"},
                {"label": "Mind", "valueBindKey": "mind", "goalBindKey": "mindGoal", "color": "cyan"},
            ], 72),
            vstack([
                hstack([text("ACTIVITY", "kicker", 1, color="coral"), spacer(), delta("trendPct", "%", "mint", "coral")]),
                text("{move}/{moveGoal} kcal", "headline", 1),
                text("{steps} steps · {mind}m mind", "body", 1, color="muted"),
            ], spacing=4),
        ], spacing=12),
        {"numbers": {"move": 460, "moveGoal": 600, "steps": 6850, "stepGoal": 8000, "mind": 15, "mindGoal": 20, "trendPct": 12}}),
    make_tpl("hab-body-battery", "Body Battery", "Habits", "Check your energy gauge and log your current zone.", "ocean", "medium", "bolt.heart.fill",
        vstack([
            header("bolt.heart.fill", "Energy Gauge", badge("78% Ready", "mint")),
            gauge("energy", 0, 100, "Battery", "%", "linear", "mint"),
            state_picker("mood", ["Low", "Steady", "Peak"], "mint"),
        ], spacing=8),
        {"numbers": {"energy": 78}, "strings": {"mood": "Steady"}}),
    med_checklist("hab-morning-ritual", "Morning Routine", "Consistent 4-step launch sequence every morning.", "editorial", "sunrise.fill", "Morning", [("Drink water", True), ("Make bed", True), ("10m walk", False), ("Plan top 3", False)], "Habits"),
    large_calendar("hab-workout-cal", "Workout Calendar", "Monthly training log highlighting active days.", "espresso", "calendar", "Training Log", "14 Days", [2,4,6,9,11,13,16,18,20,23,25,27], [
        {"label": "Strength", "valueBindKey": "str", "color": "amber"},
        {"label": "Cardio", "valueBindKey": "cardio", "color": "coral"},
        {"label": "Mobility", "valueBindKey": "mob", "color": "mint"},
    ], {"str": 8, "cardio": 4, "mob": 2}, "Habits"),
    make_tpl("hab-fasting-timer", "Fasting Timer", "Habits", "Live ticking countdown until your eating window opens.", "rosepine", "small", "moon.stars.fill",
        vstack([
            header("moon.stars.fill", "Fasting", btn("+1h", inc("hours", 1, 0, 16, True), "primary", "accent")),
            spacer(),
            rel_date("endsAt", "timer", "04:12:00", "accent"),
            dot_matrix(8, "hours", "goal", "accent"),
        ], spacing=6),
        {"timestamps": {"endsAt": "2027-06-15T18:00:00Z"}, "numbers": {"hours": 12, "goal": 16}},
        acc_title="{hours}/{goal}h fast"),
]

cat_productivity = [
    small_progress("pro-pomodoro", "Pomodoro Blocks", "Count completed 25-minute deep focus sprints.", "neon", "timer", "Pomodoro", 4, 8, "blocks", 1, "+1", "Productivity"),
    med_checklist("pro-top-three", "Top 3 Priorities", "Pin only the three outcomes that matter today.", "swiss", "checklist", "Top 3", [("Ship v1.1 gallery", True), ("Fix onboarding copy", False), ("Reply to beta users", False)], "Productivity"),
    large_calendar("pro-sprint-cal", "Sprint Calendar", "Month grid showing release milestones and status.", "catppuccin", "calendar", "Sprint", "Release", [3,7,10,14,18,21,24,28], [
        {"label": "Done", "valueBindKey": "done", "color": "green"},
        {"label": "Active", "valueBindKey": "active", "color": "blue"},
        {"label": "Blocked", "valueBindKey": "blocked", "color": "coral"},
    ], {"done": 14, "active": 5, "blocked": 2}, "Productivity"),
    med_ring := small_ring("pro-deep-work", "Deep Work Shield", "Protect 4 uninterrupted focus hours daily.", "tokyo", "shield.lefthalf.filled", "Deep Work", 2.5, 4, "hrs", 0.5, "+0.5", "Productivity"),
    med_barchart("pro-focus-week", "Weekly Focus Hrs", "Track deep-work hours logged each weekday.", "nord", "chart.bar.fill", "Focus Chart", "26.5 focused hours this week", [4, 5, 3, 6, 4.5, 2, 2], ["M","T","W","T","F","S","S"], 0.5, "+0.5h", "Productivity"),
    small_spark("pro-mrr-spark", "MRR Sparkline", "Live-style KPI trend curve with delta pill.", "neon", "chart.line.uptrend.xyaxis", "MRR", "$42.8K", 8.4, [31,34,33,36,38,40,42.8], "Productivity"),
    med_progress("pro-writing-words", "Word Count Goal", "Log drafting sessions toward 1,500 daily words.", "typewriter", "doc.text.fill", "Drafting", "{count} of {goal} words", 850, 1500, "words", 250, "+250", "Productivity"),
    large_checklist("pro-weekly-review", "Weekly Review", "End-of-week GTD reset checklist with progress bar.", "editorial", "tray.full.fill", "Weekly Reset", "Clear loops before Friday ends", [("Zero email inbox", True), ("Review calendar", True), ("Clean Desktop", False), ("Archive notes", False), ("Pick next top 3", False), ("Sync finances", False)], "Productivity"),
    small_progress("pro-inbox-zero", "Inbox Processed", "Tap off batches of 10 emails toward zero.", "swiss", "envelope.fill", "Inbox", 20, 50, "msgs", 10, "+10", "Productivity"),
    med_checklist("pro-launch-qa", "Launch Checklist", "Final App Store submission QA tracker.", "sunset", "paperplane.fill", "Launch QA", [("Screenshots ready", True), ("Privacy links live", True), ("IAP reviewed", False), ("TestFlight smoke", False)], "Productivity"),
    small_progress("pro-pr-queue", "Code Reviews", "Track pull requests reviewed today.", "tokyo", "chevron.left.forwardslash.chevron.right", "Reviews", 3, 6, "PRs", 1, "+1", "Productivity"),
    med_spark("pro-active-users", "Daily Active Users", "Product adoption curve with weekly lift badge.", "ocean", "person.2.fill", "DAU", "12,480 active", 14.2, [9200,9800,10400,10100,11200,11900,12480], "Productivity"),
    med_progress("pro-exam-study", "Exam Study Hrs", "Build steady study hours ahead of finals.", "lavender", "graduationcap.fill", "Study Plan", "{count} of {goal} hours", 18, 40, "hrs", 1, "+1h", "Habits" if False else "Productivity"),
    small_progress("pro-bug-bash", "Bugs Squashed", "Count fixed issues during sprint cleanup.", "brutalist", "ant.fill", "Bug Bash", 7, 15, "bugs", 1, "+1", "Productivity"),
    med_checklist("pro-standup-prep", "Standup Notes", "Quick bullets ready for your morning standup.", "nord", "person.wave.2.fill", "Standup", [("Shipped API auth", True), ("Reviewing UI PR", False), ("No blockers", True)], "Productivity"),
    med_stacked("pro-time-split", "Workday Allocation", "Visualize Maker, Meetings, and Admin time.", "catppuccin", "clock.arrow.circlepath", "Time Split", "8-hour workday balance", [
        {"label": "Maker", "valueBindKey": "maker", "color": "purple"},
        {"label": "Meetings", "valueBindKey": "meet", "color": "amber"},
        {"label": "Admin", "valueBindKey": "admin", "color": "cyan"},
    ], {"maker": 5, "meet": 2, "admin": 1}, cat="Productivity"),
    small_ring("pro-client-hrs", "Billable Hours", "Track weekly client hours against target.", "espresso", "briefcase.fill", "Billable", 22, 32, "hrs", 1, "+1h", "Productivity"),
    med_toggle_week("pro-zero-distract", "Phone-Free AM", "Check off days starting without social feeds.", "matcha", "iphone.slash", "Deep Start", "Clean", "cleanAm", [1,2,4,5], "Productivity"),
    med_progress("pro-flashcards", "Flashcard Deck", "Review spaced-repetition cards in chunks of 20.", "blush", "rectangle.stack.fill", "Cards", "{count} of {goal} cards", 60, 120, "cards", 20, "+20", "Productivity"),
    small_progress("pro-calls-made", "Outreach Calls", "Simple counter for daily founder outreach.", "sunset", "phone.fill", "Outreach", 5, 10, "calls", 1, "+1", "Productivity"),
    med_checklist("pro-ship-notes", "Release Notes", "Keep changelog items tidy before publishing.", "typewriter", "list.bullet.rectangle.fill", "Changelog", [("Faster AI prompts", True), ("Bento gallery", True), ("140 templates", False)], "Productivity"),
    med_heatmap("pro-commit-grid", "Commit Heatmap", "28-day coding consistency grid with daily stepper.", "tokyo", "square.grid.4x3.fill", "Commits", [3,5,2,4,5,1,0, 4,5,5,3,4,2,1, 5,5,4,5,3,1,2, 4,5,5,4,5,3,4], 4, 5, "PR", "Productivity"),
    small_spark("pro-latency-p95", "API Latency", "Track P95 response speed in milliseconds.", "nord", "speedometer", "Latency", "48 ms", -12.0, [68,64,61,58,55,51,48], "Productivity"),
    large_calendar("pro-content-cal", "Content Calendar", "Plan publishing days and track drafts.", "rosepine", "calendar.badge.clock", "Editorial", "8 Posts", [2,6,10,14,17,21,24,29], [
        {"label": "Published", "valueBindKey": "pub", "color": "mint"},
        {"label": "Draft", "valueBindKey": "draft", "color": "amber"},
        {"label": "Idea", "valueBindKey": "idea", "color": "purple"},
    ], {"pub": 4, "draft": 2, "idea": 2}, "Productivity"),
]

cat_countdowns = [
    small_countdown("cnt-friday", "Weekend Hype", "Count down days until Friday freedom.", "sunset", "party.popper.fill", "Weekend", "Friday", "2027-01-01T17:00:00Z", 3, 5),
    med_countdown("cnt-summer-trip", "Summer Escape", "Countdown bar toward your summer vacation.", "ocean", "airplane", "Vacation", "Amalfi Coast Trip", "Flight departs soon", "2027-07-10T08:00:00Z", 12, 30, "July 10"),
    small_countdown("cnt-birthday", "Birthday", "Minimal countdown card for your big day.", "blush", "birthday.cake.fill", "Birthday", "Turn 30", "2027-08-22T00:00:00Z", 6, 10),
    med_countdown("cnt-wedding", "Wedding Day", "Editorial serif countdown to saying I do.", "editorial", "heart.fill", "Wedding", "The Big Day", "Save the date", "2027-10-16T15:00:00Z", 45, 90, "Oct 16"),
    small_countdown("cnt-exam", "Exam Day", "Focused study countdown with dot progress.", "swiss", "doc.plaintext.fill", "Finals", "Board Exam", "2027-05-14T09:00:00Z", 5, 10),
    med_countdown("cnt-payday", "Payday Timer", "Clean biweekly countdown to payday.", "matcha", "banknote.fill", "Payday", "Next Payday", "Biweekly cycle", "2027-01-15T09:00:00Z", 9, 14, "Jan 15"),
    small_countdown("cnt-concert", "Concert Night", "Vibrant hype countdown to live music.", "neon", "music.note", "Live Show", "Arena Tour", "2027-04-03T19:30:00Z", 4, 8),
    med_countdown("cnt-new-year", "New Year 2027", "Midnight countdown to a fresh calendar year.", "catppuccin", "sparkles", "New Year", "Hello 2027", "Fresh goals ahead", "2027-01-01T00:00:00Z", 354, 365, "Jan 1"),
    med_checklist("cnt-packing", "Trip Packing", "Check off essentials before heading to the airport.", "nord", "suitcase.fill", "Packing", [("Passport & ID", True), ("Chargers", True), ("Jacket", False), ("Toiletries", False)], "Countdowns"),
    small_countdown("cnt-marathon", "Race Day", "Countdown dots toward marathon morning.", "brutalist", "figure.run", "Race", "City Marathon", "2027-09-26T07:00:00Z", 7, 10),
    med_countdown("cnt-launch", "Product Launch", "Track remaining runway before v2.0 ships.", "tokyo", "paperplane.fill", "Launch", "Version 2.0", "Final sprint underway", "2027-02-20T16:00:00Z", 22, 30, "Feb 20"),
    small_countdown("cnt-grad", "Graduation", "Cap and gown countdown card.", "espresso", "graduationcap.fill", "Grad", "Graduation", "2027-06-05T10:00:00Z", 6, 10),
    med_countdown("cnt-anniv", "Anniversary", "Celebrate another year together with a soft gradient.", "rosepine", "sparkles", "Us", "5th Anniversary", "Dinner booked", "2027-11-04T19:00:00Z", 18, 30, "Nov 4"),
    small_countdown("cnt-moving", "Moving Day", "Countdown to keys for the new apartment.", "typewriter", "house.fill", "Move", "New Home", "2027-03-01T09:00:00Z", 5, 10),
    med_countdown("cnt-sabbatical", "Sabbatical Break", "Count down months to your recharge trip.", "matcha", "leaf.fill", "Break", "Sabbatical Month", "Offline mode pending", "2027-08-01T08:00:00Z", 60, 100, "Aug 1"),
    small_countdown("cnt-festival", "Summer Fest", "Festival weekend hype in bold colors.", "sunset", "sun.max.fill", "Fest", "Music Fest", "2027-06-18T14:00:00Z", 4, 8),
    med_countdown("cnt-holiday", "Winter Break", "Warm cream countdown to cozy holiday time off.", "editorial", "snowflake", "Holiday", "Winter Break", "Two weeks off", "2027-12-20T17:00:00Z", 14, 30, "Dec 20"),
    small_countdown("cnt-flight", "Flight Boarding", "Compact boarding-day reminder card.", "ocean", "airplane.departure", "Flight", "Tokyo Flight", "2027-05-02T11:30:00Z", 3, 7),
    large_calendar("cnt-trip-cal", "Countdown Month", "Month calendar highlighting key milestone dates.", "lavender", "calendar", "Milestones", "Key Dates", [4,8,12,18,22,26], [
        {"label": "Passed", "valueBindKey": "p", "color": "mint"},
        {"label": "Booked", "valueBindKey": "b", "color": "indigo"},
        {"label": "Pending", "valueBindKey": "w", "color": "amber"},
    ], {"p": 2, "b": 3, "w": 1}, "Countdowns"),
    med_countdown("cnt-due-date", "Baby Due Date", "Soft pastel countdown for growing families.", "blush", "figure.and.child.holdinghands", "Family", "Welcome Baby", "Nursery almost ready", "2027-09-12T08:00:00Z", 24, 40, "Sep 12"),
    small_countdown("cnt-weekend-bbq", "Backyard BBQ", "Countdown to friends, food, and sunshine.", "brutalist", "flame.fill", "BBQ", "Sunday BBQ", "2027-05-23T15:00:00Z", 3, 6),
    med_countdown("cnt-demo-day", "Demo Day Pitch", "Stay sharp ahead of investor presentation day.", "neon", "mic.fill", "Pitch", "YC Demo Day", "Deck polish phase", "2027-03-30T10:00:00Z", 19, 30, "Mar 30"),
]

cat_finance = [
    med_progress("fin-skip-delivery", "Skipped Delivery Jar", "Tap +$18 each time you cook instead of ordering in.", "matcha", "bag.fill", "Home Cooked", "${count} of ${goal} saved", 144, 300, "saved", 18, "+$18", "Finance"),
    small_progress("fin-savings-jar", "Savings Jar", "Quick-tap $50 deposits toward your next goal.", "editorial", "banknote.fill", "Savings", 650, 1000, "USD", 50, "+$50", "Finance"),
    med_stacked("fin-budget-split", "Monthly Budget", "Track Housing, Food, and Fun spending visually.", "nord", "chart.pie.fill", "Budget", "$3,240 of $4,500 spent", [
        {"label": "Fixed", "valueBindKey": "fixed", "color": "blue"},
        {"label": "Food", "valueBindKey": "food", "color": "amber"},
        {"label": "Fun", "valueBindKey": "fun", "color": "mint"},
    ], {"fixed": 2100, "food": 680, "fun": 460, "spent": 3240, "trendPct": -4.2}, "spent", [10, 25, 50], "$", "Finance"),
    small_progress("fin-no-spend", "No-Spend Streak", "Celebrate every zero-impulse-buy day.", "brutalist", "hand.raised.fill", "No Spend", 9, 30, "days", 1, "+1d", "Finance"),
    med_spark("fin-net-worth", "Net Worth Trend", "Clean portfolio trajectory with growth badge.", "catppuccin", "chart.line.uptrend.xyaxis", "Net Worth", "$68,400", 5.8, [61000,62500,63200,64900,65800,67100,68400], "Finance"),
    small_progress("fin-coffee-cap", "Coffee Budget", "Track weekly cafe spend before going over.", "espresso", "cup.and.saucer.fill", "Cafe", 15, 30, "USD", 5, "+$5", "Finance"),
    med_progress("fin-emergency", "Emergency Fund", "Build a 6-month safety cushion steadily.", "ocean", "shield.fill", "Safety Net", "${count} of ${goal}", 9000, 15000, "", 500, "+$500", "Finance"),
    small_spark("fin-side-mrr", "Side Hustle", "Compact indie revenue sparkline card.", "neon", "dollarsign.circle.fill", "Side Biz", "$1,840", 12.6, [1100,1250,1380,1490,1620,1710,1840], "Finance"),
    med_progress("fin-debt-paydown", "Debt Paydown", "Chip away at remaining balance with quick taps.", "swiss", "arrow.down.right.circle.fill", "Debt Free", "${count} paid of ${goal}", 4200, 10000, "", 200, "+$200", "Finance"),
    med_checklist("fin-sub-audit", "Sub Audit List", "Review recurring bills before monthly renewals.", "typewriter", "scissors", "Audit", [("Streaming A", True), ("Old gym plan", False), ("Cloud tier", True), ("News bundle", False)], "Finance"),
    small_progress("fin-invest-wk", "Invest Streak", "Log weekly automated index contributions.", "matcha", "chart.bar.xaxis", "Invest", 16, 52, "wks", 1, "+1w", "Finance"),
    med_progress("fin-grocery", "Grocery Budget", "Weekly grocery spend with fast +$20 logging.", "editorial", "cart.fill", "Groceries", "${count} of ${goal} spent", 95, 160, "", 20, "+$20", "Finance"),
    small_progress("fin-travel-fund", "Travel Fund", "Stash cash for your next flight and hotel.", "sunset", "airplane", "Travel", 1400, 2500, "USD", 100, "+$100", "Finance"),
    med_barchart("fin-weekly-save", "Weekly Savings", "Compare weekly deposits across the last 7 weeks.", "tokyo", "chart.bar.fill", "Deposits", "$1,120 saved in 7 weeks", [120, 180, 140, 200, 160, 150, 170], ["W1","W2","W3","W4","W5","W6","W7"], 25, "+$25", "Finance"),
    small_progress("fin-cashback", "Cashback Jar", "Tally reward dollars earned this quarter.", "lavender", "giftcard.fill", "Rewards", 64, 150, "USD", 10, "+$10", "Finance"),
    med_checklist("fin-invoice-chk", "Client Invoices", "Keep freelance billing on schedule each month.", "nord", "doc.richtext.fill", "Invoices", [("Acme Corp · $2.4k", True), ("Lumen Co · $1.8k", False), ("Peak Lab · $950", False)], "Finance"),
    med_progress("fin-house-fund", "House Fund", "Long-term down-payment progress bar.", "espresso", "house.fill", "Home Goal", "${count} of ${goal}", 32000, 60000, "", 1000, "+$1k", "Finance"),
    small_progress("fin-car-fund", "Car Maintenance", "Save a little each month for tires & service.", "nord", "car.fill", "Car Fund", 420, 1200, "USD", 60, "+$60", "Finance"),
    med_toggle_week("fin-cook-week", "Cooked at Home", "Mark every dinner cooked in your own kitchen.", "blush", "fork.knife", "Home Meals", "Cooked", "cooked", [1,2,3,4,6], "Finance"),
    small_progress("fin-gift-fund", "Gift Budget", "Spread holiday & birthday gifts smoothly.", "rosepine", "gift.fill", "Gifts", 250, 600, "USD", 25, "+$25", "Finance"),
    med_stacked("fin-asset-mix", "Asset Mix", "Quick visual split across Cash, Stocks, and Bonds.", "swiss", "square.stack.3d.up.fill", "Portfolio", "Allocation snapshot", [
        {"label": "Stocks", "valueBindKey": "eq", "color": "blue"},
        {"label": "Bonds", "valueBindKey": "bd", "color": "mint"},
        {"label": "Cash", "valueBindKey": "ca", "color": "amber"},
    ], {"eq": 65, "bd": 20, "ca": 15}, cat="Finance"),
    small_spark("fin-etf-watch", "Index Watch", "Clean S&P trend card in monochrome style.", "editorial", "chart.xyaxis.line", "Index", "5,890", 1.4, [5740,5780,5810,5795,5840,5865,5890], "Finance"),
]

cat_fun = [
    med_score("fun-coffee-tab", "Who Owes Coffee?", "Friendly running tab on who bought the last round.", "espresso", "cup.and.saucer.fill", "Coffee Tab", "Me", 4, "amber", "Sam", 3, "mint"),
    med_score("fun-pickleball", "Pickleball Score", "One-tap Wins & Losses scoreboard with Undo.", "brutalist", "figure.pickleball", "Pickleball", "Wins", 6, "ink", "Losses", 2, "coral"),
    med_checklist("fun-pet-fed", "Did I Feed Mochi?", "Tap meals as you go so nobody double-feeds the pet.", "editorial", "pawprint.fill", "Mochi's Meals", [("Breakfast", True), ("Dinner", False), ("Treats", False)], "Fun & Social"),
    med_qr("fun-guest-wifi", "Guest Wi-Fi QR", "Instant scannable card for guests to join Wi-Fi.", "neon", "wifi", "Guest Wi-Fi", "HomeGuest", "Scan to connect", "WIFI:T:WPA;S:HomeGuest;P:coffee123;;", "2.4 & 5 GHz"),
    med_score("fun-game-night", "Game Night Score", "Clean two-player scorekeeper for board games.", "catppuccin", "gamecontroller.fill", "Game Night", "Player 1", 7, "purple", "Player 2", 5, "cyan"),
    med_picker_stepper("fun-dinner-pick", "Dinner Roulette", "Cycle dinner vibes and track takeout nights.", "sunset", "fork.knife", "Tonight's Dinner", ["Tacos", "Ramen", "Pizza", "Pasta"], "dinner", "nights", 2, "x", "Fun & Social"),
    med_picker_stepper("fun-vibe-switch", "Vibe Status", "Flip your live mood or desk status in one tap.", "rosepine", "sparkles", "Live Vibe", ["Focus", "Chill", "Social", "Away"], "vibe", "hrs", 3, "h", "Fun & Social"),
    med_checklist("fun-plant-club", "Plant Watering", "Never overwater your houseplants again.", "matcha", "leaf.fill", "Plants", [("Monstera", True), ("Fiddle leaf", False), ("Pothos", True), ("Snake plant", False)], "Fun & Social"),
    small_progress("fun-movies-yr", "Movies Watched", "Count films watched toward your yearly list.", "tokyo", "film.fill", "Cinema", 28, 52, "films", 1, "+1", "Fun & Social"),
    small_progress("fun-gym-sets", "Gym Set Counter", "Tap each completed set right between rests.", "neon", "dumbbell.fill", "Sets", 3, 5, "sets", 1, "+1", "Fun & Social"),
    med_checklist("fun-book-club", "Book Club List", "Track the club's quarterly reading picks.", "editorial", "books.vertical.fill", "Book Club", [("Ch 1–4 Notes", True), ("Ch 5–8 Notes", False), ("Host Snacks", False)], "Fun & Social"),
    small_progress("fun-vinyl-spins", "Vinyl Spins", "Log favorite records spun this week.", "espresso", "opticaldisc.fill", "Vinyl", 6, 10, "LPs", 1, "+1", "Fun & Social"),
    med_score("fun-ping-pong", "Ping-Pong Match", "Fast desk-break scoreboard with one-tap Undo.", "ocean", "sportscourt.fill", "Ping-Pong", "Alex", 11, "cyan", "Jordan", 9, "yellow"),
    med_toggle_week("fun-dog-walk", "Dog Walk Log", "Mark off daily walkies so the whole home knows.", "nord", "pawprint.fill", "Walkies", "Walked", "walked", [1,2,3,4,5,6], "Fun & Social"),
    small_progress("fun-cat-treats", "Cat Treat Cap", "Stop sneaky second snacks with a daily cap.", "blush", "heart.fill", "Treats", 2, 4, "treats", 1, "+1", "Fun & Social"),
    med_checklist("fun-potluck", "Potluck Checklist", "Coordinate dishes and drinks with friends.", "sunset", "takeoutbag.and.cup.and.straw.fill", "Potluck", [("Chips & guac", True), ("Sparkling water", True), ("Brownies", False), ("Ice bag", False)], "Fun & Social"),
    med_qr("fun-social-qr", "Share Profile QR", "Instant QR card to share your site at events.", "swiss", "qrcode", "Connect", "aiwidgetmaker.app", "Scan to visit", "https://aiwidgetmaker.app", "Portfolio"),
    med_score("fun-trivia", "Trivia Night", "Keep live team points during pub trivia.", "lavender", "questionmark.circle.fill", "Trivia", "Team A", 14, "indigo", "Team B", 12, "pink"),
    small_progress("fun-golf-par", "Golf Holes", "Track holes played on a quick round.", "matcha", "flag.fill", "Golf", 9, 18, "holes", 1, "+1", "Fun & Social"),
    med_barchart("fun-run-club", "Run Club Miles", "Group mileage tracked across the last 7 runs.", "brutalist", "figure.run", "Run Club", "31 miles together", [4, 5, 3, 6, 4, 5, 4], ["R1","R2","R3","R4","R5","R6","R7"], 1, "+1mi", "Fun & Social"),
    small_progress("fun-countries", "Countries Visited", "Scratch-off style travel counter.", "ocean", "globe.americas.fill", "Travel", 14, 30, "places", 1, "+1", "Fun & Social"),
    med_checklist("fun-recipe-prep", "Pizza Night Prep", "Check off homemade dough and toppings.", "typewriter", "flame.fill", "Pizza Night", [("Dough rested", True), ("Sauce ready", True), ("Fresh basil", False), ("Preheat oven", False)], "Fun & Social"),
    small_progress("fun-coffee-beans", "Pour-Over Log", "Count bags tried from local roasters.", "espresso", "cup.and.saucer.fill", "Roasters", 8, 12, "bags", 1, "+1", "Fun & Social"),
    large_calendar("fun-game-cal", "Game Night Month", "Plan upcoming hangouts and board game nights.", "catppuccin", "calendar", "Hangouts", "5 Nights", [5,12,19,22,26], [
        {"label": "Board", "valueBindKey": "bd", "color": "purple"},
        {"label": "Trivia", "valueBindKey": "tr", "color": "cyan"},
        {"label": "Dinner", "valueBindKey": "dn", "color": "pink"},
    ], {"bd": 2, "tr": 1, "dn": 2}, "Fun & Social"),
    make_tpl("fun-commute-spot", "Saved Commute Pin", "Fun & Social", "Cached Apple Maps snapshot of your office, cafe, or parked car with floating ETA badge.", "nord", "medium", "mappin.and.ellipse",
        vstack([
            hstack([icon("mappin.and.ellipse", 13, "accent", True), text("SAVED SPOT", "kicker", 1, color="accent"), spacer()]),
            zstack([
                {"type": "mapSnapshot", "latitude": 37.7897, "longitude": -122.4014, "label": "Downtown Desk", "height": 86, "cornerRadius": 12},
                badge("14 min", "accent", bind_key="eta"),
            ], alignment="topTrailing"),
        ], spacing=6),
        {"strings": {"eta": "14 min"}},
        acc_title="Downtown Desk · {eta}"),
]

# Interleave categories evenly so the top of "All" feels richly varied and balanced.
buckets = [cat_aesthetic, cat_habits, cat_productivity, cat_countdowns, cat_finance, cat_fun]
ordered = []
max_len = max(len(b) for b in buckets)
for i in range(max_len):
    for b in buckets:
        if i < len(b):
            ordered.append(b[i])

# Assign sortOrder 1..N
for idx, t in enumerate(ordered, 1):
    t["sortOrder"] = idx

# Sanity checks
ids = [t["id"] for t in ordered]
assert len(ids) == len(set(ids)), "Duplicate template IDs!"
fams = {}
cats = {}
for t in ordered:
    f = t["spec"]["showcaseFamily"]
    fams[f] = fams.get(f, 0) + 1
    c = t["category"]
    cats[c] = cats.get(c, 0) + 1

out_path = Path("/Users/prasad/Documents/Projects/AIWidgetMaker/BackendProxy/scripts/templates_seed.json")
out_path.parent.mkdir(parents=True, exist_ok=True)
out_path.write_text(json.dumps({"templates": ordered}, separators=(",", ":")))

print(f"Generated {len(ordered)} templates -> {out_path} ({out_path.stat().st_size:,} bytes)")
print("By category:", cats)
print("By family:", fams)
