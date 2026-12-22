#!/usr/bin/env python3
"""
Builds the v2 'Running with the Beats' (120 BPM, 22.0s, 660 frames @ 30fps)
AI Widget Maker promo reel in AniCraft with:
- Real in-app typing directly INSIDE the zoomed Widget Studio bottom dock
- Authentic 3-step StudioGeneratingBubble AI thinking UI with green checkmarks
- High-energy camera zooms onto real UI areas across every 15-frame beat!
"""
import json
import os
import shutil
import struct
import subprocess
import sys

ROOT = "/Users/prasad/Documents/Projects/AIWidgetMaker/promo"
ASSETS = f"{ROOT}/assets"
OUT = f"{ROOT}/out"
FRAMES_DIR = f"{OUT}/frames_v2"
ANICRAFT = "/Applications/AniCraft.app/Contents/MacOS/anicraft-cli"
PROJECT_INIT = f"{OUT}/promo_v2_init.anicraft"
PROJECT_FINAL = f"{OUT}/ai_widget_maker_promo_v2.anicraft"
SCRIPT_JSON = f"{OUT}/promo_v2_script.json"
VIDEO_FINAL = f"{OUT}/ai_widget_maker_promo_9x16_v2.mp4"

os.makedirs(OUT, exist_ok=True)

FPS = 30
TOTAL_FRAMES = 660  # 22.0s = 44 exact beats at 120 BPM (1 beat = 15 frames!)
W, H = 1080, 1920
FONT = "Helvetica Neue"

# Hi-DPI screen & bezel sizes (matched to build_v2_assets.swift!)
SW, SH = 900.0, 1957.0
SRC_SCALE = SW / 1206.0  # 0.74626865

_dim = {}


def png_size(fn):
    if fn not in _dim:
        with open(f"{ASSETS}/{fn}", "rb") as fh:
            fh.read(16)
            _dim[fn] = struct.unpack(">II", fh.read(8))
    return _dim[fn]


cmds = []


def add(cmd, params):
    cmds.append({"cmd": cmd, "params": params})


def set_keys(prop, points, easing="CubicOut"):
    if not points:
        return
    dedup = {}
    for f, v in points:
        dedup[max(0, min(TOTAL_FRAMES - 1, int(f)))] = float(v)
    pts = sorted(dedup.items())
    if pts[0][0] > 0:
        pts.insert(0, (0, pts[0][1]))
    for f, v in pts:
        add("motion.set_key", {"property": prop, "frame": int(f), "value": float(v)})
    if easing and easing != "Linear":
        for i in range(len(pts) - 1):
            f0, v0 = pts[i]
            f1, v1 = pts[i + 1]
            if f1 - f0 >= 2 and abs(v1 - v0) > 1e-4:
                add("motion.set_ease", {"easing": easing, "property": prop, "frame": int((f0 + f1) // 2)})


def alpha_window(fi0, fi1, fo0, fo1, peak=100.0, easing="CubicOut"):
    pts = []
    if fi0 > 0:
        pts.append((0, 0.0))
        if fi0 - 1 > 0:
            pts.append((fi0 - 1, 0.0))
    else:
        pts.append((0, peak if fi1 == 0 else 0.0))
    if fi1 > fi0:
        pts.append((fi1, peak))
    elif fi0 > 0:
        pts.append((fi0, peak))
    if fo0 < TOTAL_FRAMES - 1:
        pts.append((fo0, peak))
    if fo1 < TOTAL_FRAMES - 1:
        pts.append((fo1, 0.0))
        pts.append((TOTAL_FRAMES - 1, 0.0))
    else:
        pts.append((TOTAL_FRAMES - 1, 0.0 if fo1 == TOTAL_FRAMES - 1 else peak))
    set_keys("alpha", pts, easing=easing)


def interp(pts, frame):
    s = sorted(pts)
    if frame <= s[0][0]:
        return s[0][1]
    if frame >= s[-1][0]:
        return s[-1][1]
    for i in range(len(s) - 1):
        f0, v0 = s[i]
        f1, v1 = s[i + 1]
        if f0 <= frame <= f1:
            t = (frame - f0) / max(1, f1 - f0)
            return v0 + (v1 - v0) * t
    return s[-1][1]


def add_img(name, filename, cx=540, cy=960, alpha_pts=None,
            cx_pts=None, cy_pts=None, sx_pts=None, sy_pts=None,
            rot_pts=None, scale_ease="CubicOut", pos_ease="CubicOut", alpha_ease="CubicOut"):
    iw, ih = png_size(filename)
    sx_s = sx_pts if sx_pts is not None else [(0, 100.0)]
    sy_s = sy_pts if sy_pts is not None else sx_s
    cx_s = cx_pts if cx_pts is not None else [(0, float(cx))]
    cy_s = cy_pts if cy_pts is not None else [(0, float(cy))]
    frames = sorted(set([0] + [int(f) for f, _ in sx_s + sy_s + cx_s + cy_s]))
    tlx = [(f, interp(cx_s, f) - iw * (interp(sx_s, f) / 100.0) / 2.0) for f in frames]
    tly = [(f, interp(cy_s, f) - ih * (interp(sy_s, f) / 100.0) / 2.0) for f in frames]

    add("file.import", {"path": f"{ASSETS}/{filename}", "x": tlx[0][1], "y": tly[0][1], "layer": "new"})
    add("layer.rename", {"name": name})
    add("timeline.insert_frame", {"frame": 0, "count": TOTAL_FRAMES - 1, "advance": False})
    add("timeline.create_motion_tween", {"frame": 0})
    if sx_pts is not None:
        set_keys("scale_x", sx_s, easing=scale_ease)
    if sy_pts is not None or sx_pts is not None:
        set_keys("scale_y", sy_s, easing=scale_ease)
    set_keys("x", tlx, easing=pos_ease if cx_pts is not None else scale_ease)
    set_keys("y", tly, easing=pos_ease if cy_pts is not None else scale_ease)
    if rot_pts is not None:
        set_keys("rotation", rot_pts, easing="CubicOut")
    if alpha_pts is not None:
        if isinstance(alpha_pts, tuple) and len(alpha_pts) in (4, 5):
            alpha_window(*alpha_pts, easing=alpha_ease)
        else:
            set_keys("alpha", alpha_pts, easing=alpha_ease)


def add_phone_cam(name, screen_file, cam_keys, alpha_pts, bezel=True, ease="CubicOut"):
    """
    cam_keys: list of (frame, norm_x, norm_y, scale_pct, stage_tx, stage_ty)
    Places the point (norm_x, norm_y) of the 900x1957 phone screen at (stage_tx, stage_ty)!
    """
    cx_pts, cy_pts, sx_pts = [], [], []
    for f, nx, ny, sc, tx, ty in cam_keys:
        s = sc / 100.0
        # Phone screen center relative to focus point (nx, ny)
        pcx = tx + (0.5 - nx) * SW * s
        pcy = ty + (0.5 - ny) * SH * s
        cx_pts.append((f, pcx))
        cy_pts.append((f, pcy))
        sx_pts.append((f, sc))
    add_img(f"{name}_Screen", screen_file, cx_pts=cx_pts, cy_pts=cy_pts, sx_pts=sx_pts,
            alpha_pts=alpha_pts, scale_ease=ease, pos_ease=ease)
    if bezel:
        add_img(f"{name}_Bezel", "v2_iphone_frame.png", cx_pts=cx_pts, cy_pts=cy_pts, sx_pts=sx_pts,
                alpha_pts=alpha_pts, scale_ease=ease, pos_ease=ease)


def add_text(name, text, x=50, y=180, width=980, size=72, bold=True, color="#ffffff",
             align="center", letter_spacing=0, line_spacing=4, alpha_pts=None,
             x_pts=None, y_pts=None, sx_pts=None, ease="CubicOut"):
    add("layer.new", {"name": name})
    add("text.create", {
        "text": text, "type": "static", "x": x, "y": y, "width": width,
        "font": FONT, "size": size, "bold": bold, "color": color,
        "align": align, "letter_spacing": letter_spacing, "line_spacing": line_spacing,
    })
    add("timeline.insert_frame", {"frame": 0, "count": TOTAL_FRAMES - 1, "advance": False})
    add("timeline.create_motion_tween", {"frame": 0})
    if sx_pts is not None:
        set_keys("scale_x", sx_pts, easing=ease)
        set_keys("scale_y", sx_pts, easing=ease)
        lines = text.count("\n") + 1
        est_h = lines * (size * 1.18 + line_spacing)
        bcx, bcy = x + width / 2.0, y + est_h / 2.0
        set_keys("x", [(f, bcx - width * (s / 100.0) / 2.0) for f, s in sx_pts], easing=ease)
        set_keys("y", [(f, bcy - est_h * (s / 100.0) / 2.0) for f, s in sx_pts], easing=ease)
    else:
        if x_pts is not None:
            set_keys("x", x_pts, easing=ease)
        if y_pts is not None:
            set_keys("y", y_pts, easing=ease)
    if alpha_pts is not None:
        if isinstance(alpha_pts, tuple) and len(alpha_pts) in (4, 5):
            alpha_window(*alpha_pts, easing=ease)
        else:
            set_keys("alpha", alpha_pts, easing=ease)


def add_typing_inside_dock(name, text, x, y, width, size, color, f_start, f_end, clear_f):
    add("layer.new", {"name": name})
    add("timeline.insert_frame", {"frame": 0, "count": TOTAL_FRAMES - 1, "advance": False})
    chars = list(text)
    span = f_end - f_start
    last_f = -1
    for i in range(1, len(chars) + 1):
        f = f_start + int(round((i - 1) * span / max(1, len(chars))))
        if f <= last_f:
            f = last_f + 1
        last_f = f
        cursor = "|" if (i % 3 != 0 or i == len(chars)) else ""
        add("timeline.insert_blank_keyframe", {"frame": f, "advance": False})
        add("timeline.goto", {"frame": f})
        add("text.create", {
            "text": "".join(chars[:i]) + cursor, "type": "static",
            "x": x, "y": y, "width": width, "font": FONT, "size": size,
            "bold": False, "color": color, "align": "left", "line_spacing": 5,
        })
    add("timeline.insert_blank_keyframe", {"frame": clear_f, "advance": False})
    add("timeline.goto", {"frame": 0})


def add_pill(name, x, y, w, h, radius, fill, alpha_pts=None):
    add("layer.new", {"name": name})
    add("draw.rect", {"x": x, "y": y, "w": w, "h": h, "radius": radius, "fill": fill, "stroke": None, "stroke_width": 0, "object": True})
    add("timeline.insert_frame", {"frame": 0, "count": TOTAL_FRAMES - 1, "advance": False})
    add("timeline.create_motion_tween", {"frame": 0})
    if alpha_pts is not None:
        if isinstance(alpha_pts, tuple) and len(alpha_pts) in (4, 5):
            alpha_window(*alpha_pts)
        else:
            set_keys("alpha", alpha_pts)


# ============================================================
# 1. STAGE & BEAT-PULSING AMBIENT BACKDROPS
# ============================================================
add("doc.set_stage", {"width": W, "height": H, "fps": FPS, "background": "#0b0e14"})
add_img("BG_Obsidian", "bg_obsidian.png", cx=540, cy=960)

# Subtle beat-reactive cobalt aura!
add_img("Glow_Cobalt", "glow_cobalt.png", cx=540, cy=980,
        alpha_pts=[
            (0, 48), (15, 28), (30, 52), (55, 65), (145, 45), (152, 85), (170, 52),
            (250, 38), (255, 100), (285, 68), (314, 92), (329, 0),
            (390, 0), (400, 45), (464, 0), (540, 0), (555, 76), (570, 96), (599, 55),
            (602, 88), (660, 62)
        ],
        sx_pts=[(0, 98), (255, 138), (314, 115), (570, 128), (602, 122), (660, 134)],
        )
add_img("Glow_Emerald", "glow_emerald.png", cx=540, cy=960, alpha_pts=[(0, 0), (328, 0), (331, 95), (343, 82), (345, 0), (659, 0)])
add_img("Glow_Terra", "glow_terra.png", cx=540, cy=960, alpha_pts=[(0, 0), (343, 0), (346, 95), (358, 82), (360, 0), (659, 0)])
add_img("Glow_Iris", "glow_iris.png", cx=540, cy=960, alpha_pts=[(0, 0), (358, 0), (361, 95), (373, 82), (375, 0), (659, 0)])
add_img("Glow_Lime", "glow_lime.png", cx=540, cy=960,
        alpha_pts=[(0, 0), (252, 0), (256, 72), (272, 22), (373, 0), (376, 95), (389, 78), (392, 0), (568, 0), (572, 88), (592, 24), (600, 64), (659, 44)])

# Porcelain bright flip for S -> M -> L (f465..f510)
add_img("BG_Porcelain", "bg_porcelain.png", cx=540, cy=960, alpha_pts=(464, 468, 507, 512, 100.0))


# ============================================================
# 2. BAR 1 (f0..f60 | 0.0-2.0s): HOOK ZOOM INTO EMPTY GRID SLOT!
# ============================================================
# Slot center on 1206x2622 Home Screen: row 3 right (Reminders+AI Widget Maker): x=855, y=1080 -> (0.709, 0.412)
HS_SLOT_NX, HS_SLOT_NY = 0.714, 0.404
HS_ZOOM_KEYS = [
    (0, 0.50, 0.42, 78, 540, 1040),
    (22, HS_SLOT_NX, HS_SLOT_NY, 118, 540, 990),
    (36, HS_SLOT_NX, HS_SLOT_NY, 126, 540, 990),
    (59, 0.50, 0.44, 82, 540, 1080),
]
add_phone_cam("Bar1_Home", "v2_screen_homescreen.png", HS_ZOOM_KEYS, alpha_pts=(0, 3, 52, 60, 100.0))

# Pulsing slot tracks exact zoomed screen coords!
slot_cx_pts, slot_cy_pts, slot_sx_pts = [], [], []
for f, nx, ny, sc, tx, ty in HS_ZOOM_KEYS:
    s = sc / 100.0
    slot_cx_pts.append((f, tx + (HS_SLOT_NX - nx) * SW * s))
    slot_cy_pts.append((f, ty + (HS_SLOT_NY - ny) * SH * s))
    slot_sx_pts.append((f, 68.5 * s))  # 520px slot scaled to exact 2x2 iOS slot!

add_img("Bar1_SlotPulse", "slot_pulse.png",
        cx_pts=slot_cx_pts, cy_pts=slot_cy_pts, sx_pts=slot_sx_pts,
        alpha_pts=[(0, 0), (6, 95), (20, 62), (32, 100), (48, 86), (56, 0), (659, 0)])

add_pill("Bar1_HdrBg", 0, 0, 1080, 340, 0, fill="#0b0e14", alpha_pts=(0, 3, 52, 59, 100.0))
add_text("Bar1_Txt1", "SAME GRID.", x=60, y=190, width=960, size=92, bold=True, color="#ffffff",
         alpha_pts=(0, 4, 20, 24, 100.0), sx_pts=[(0, 114), (8, 100)])
add_text("Bar1_Txt2", "NO THANKS.", x=60, y=190, width=960, size=92, bold=True, color="#d9f99d",
         alpha_pts=(22, 26, 49, 56, 100.0), sx_pts=[(22, 118), (30, 100)])


# ============================================================
# 3. BAR 2-3 (f56..f162 | 1.87-5.4s): REAL TYPING *INSIDE* STUDIO DOCK!
# ============================================================
# First beat (f56..f72): whip in on fanned Studio hero cards, then ZOOM 108% straight onto bottom dock!
DOCK_NX, DOCK_NY = 0.50, 2150.0 / 2622.0  # 0.820
DOCK_SC = 108.0
DOCK_TY = 1010.0
S_DOCK = SRC_SCALE * (DOCK_SC / 100.0)  # 0.80597

STUDIO_TYPING_CAM = [
    (54, 0.50, 0.30, 80, 540, 1040),       # hero fanned cards hit!
    (70, DOCK_NX, DOCK_NY, DOCK_SC, 540, DOCK_TY),  # slammed into real dock!
    (154, DOCK_NX, DOCK_NY, DOCK_SC, 540, DOCK_TY), # locked crisp while typing!
    (164, 0.50, 0.36, 102, 540, 960),      # whip up into AI thinking bubble!
]

# Empty dock shown for f54..f74; Active focused dock (blue focus ring + cobalt Send arrow!) for f74..f164!
add_phone_cam("Bar2_StudioEmpty", "v2_screen_studio_empty.png", STUDIO_TYPING_CAM, alpha_pts=(54, 60, 73, 75, 100.0))
add_phone_cam("Bar2_StudioActive", "v2_screen_studio_active.png", STUDIO_TYPING_CAM, alpha_pts=(73, 75, 155, 162, 100.0))

# REAL text typing directly INSIDE the zoomed native TextField (exact pixel math from dock center 603, 2150)!
# TextField top-left inside 1206x2622 = (104, 2028) -> dx=-499, dy=-122
TF_X = int(round(540 - 499 * S_DOCK))      # 138
TF_Y = int(round(DOCK_TY - 122 * S_DOCK))  # 912
TF_W = int(round(960 * S_DOCK))            # 774
TF_SIZE = int(round(47 * S_DOCK))          # 38
add_typing_inside_dock(
    "Bar2_TypedInApp",
    "Daily hydration ring with +1 and Undo",
    x=TF_X, y=TF_Y, width=TF_W, size=TF_SIZE, color="#0f172a",
    f_start=75, f_end=147, clear_f=156,
)

# Tap ripple dead-on the REAL cobalt Send ↑ circle inside the zoomed dock!
SEND_CX = 540 + (1050 - 603) * S_DOCK  # 900
SEND_CY = DOCK_TY + (2232 - 2150) * S_DOCK  # 1076
add_img("Bar2_SendRipple", "tap_ring.png", cx=SEND_CX, cy=SEND_CY,
        alpha_pts=[(0, 0), (149, 0), (151, 98), (160, 0), (659, 0)],
        sx_pts=[(149, 28), (160, 128)])

# Crisp floating header bar above the zoomed dock!
add_pill("Bar2_HdrBg", 0, 0, 1080, 420, 0, fill="#0b0e14", alpha_pts=(64, 72, 152, 160, 100.0))
add_text("Bar2_Eyebrow", "WIDGET STUDIO · TYPE IT", x=60, y=155, width=960, size=24, bold=True, color="#60a5fa",
         letter_spacing=4, alpha_pts=(68, 76, 150, 158, 100.0))
add_text("Bar2_Headline", "One sentence.", x=60, y=210, width=960, size=86, bold=True, color="#ffffff",
         alpha_pts=(68, 76, 150, 158, 100.0), sx_pts=[(68, 112), (78, 100)])


# ============================================================
# 4. BAR 4-5 (f156..f258 | 5.2-8.6s): REAL AI THINKING UI!
# ============================================================
# Zoom tightly straight onto the real user prompt bubble + StudioGeneratingBubble card (y=360..1310 -> 0.318)!
THINK_CAM = [
    (155, 0.50, 0.58, 92, 540, 1080),
    (168, 0.50, 0.33, 108, 540, 1030),
    (225, 0.50, 0.33, 112, 540, 1030),
    (246, 0.50, 0.33, 118, 540, 1030),
    (256, 0.50, 0.33, 128, 540, 1030),  # peak tension zoom right before DROP!
]
add_phone_cam("Bar4_Think0", "v2_studio_think_0.png", THINK_CAM, alpha_pts=(156, 162, 194, 196, 100.0))
add_phone_cam("Bar4_Think1", "v2_studio_think_1.png", THINK_CAM, alpha_pts=(194, 196, 224, 226, 100.0))
add_phone_cam("Bar4_Think2", "v2_studio_think_2.png", THINK_CAM, alpha_pts=(224, 226, 245, 247, 100.0))
add_phone_cam("Bar4_ThinkDone", "v2_studio_think_done.png", THINK_CAM, alpha_pts=(245, 247, 255, 259, 100.0))

add_pill("Bar4_HdrBg", 0, 0, 1080, 410, 0, fill="#0b0e14", alpha_pts=(160, 168, 250, 257, 100.0))
add_text("Bar4_Eyebrow", "AI THINKING LIVE", x=60, y=155, width=960, size=24, bold=True, color="#d9f99d",
         letter_spacing=4, alpha_pts=(164, 172, 248, 256, 100.0))
add_text("Bar4_H0", "Understanding…", x=60, y=210, width=960, size=76, bold=True, color="#ffffff",
         alpha_pts=(164, 169, 193, 196, 100.0), sx_pts=[(164, 110), (173, 100)])
add_text("Bar4_H1", "Designing…", x=60, y=210, width=960, size=76, bold=True, color="#60a5fa",
         alpha_pts=(194, 198, 223, 226, 100.0), sx_pts=[(194, 110), (203, 100)])
add_text("Bar4_H2", "Ready.", x=60, y=210, width=960, size=82, bold=True, color="#4ade80",
         alpha_pts=(224, 229, 250, 257, 100.0), sx_pts=[(224, 118), (235, 100)])


# ============================================================
# 5. BAR 5 DROP (f255..f315 | 8.5-10.5s): REAL COMPLETED STUDIO -> LIVE WIDGET ZOOM!
# ============================================================
RES_CAM = [
    (254, 0.50, 0.44, 86, 540, 1040),   # explosive DROP showing full built Studio!
    (268, 0.50, 0.44, 76, 540, 1050),
    (284, 0.50, 0.255, 128, 540, 990),  # PUNCH straight into live pinned WATER 5/8 widget!
    (315, 0.50, 0.255, 134, 540, 990),
]
add_phone_cam("Bar5_Result", "v2_studio_result.png", RES_CAM, alpha_pts=(254, 257, 309, 316, 100.0))
add_pill("Bar5_HdrBg", 0, 0, 1080, 390, 0, fill="#0b0e14", alpha_pts=(255, 260, 309, 316, 100.0))
add_text("Bar5_H1", "BUILT LIVE.", x=60, y=195, width=960, size=90, bold=True, color="#ffffff",
         alpha_pts=(255, 258, 282, 285, 100.0), sx_pts=[(255, 122), (264, 100)])
add_text("Bar5_H2", "IN SECONDS.", x=60, y=195, width=960, size=90, bold=True, color="#d9f99d",
         alpha_pts=(283, 287, 309, 316, 100.0), sx_pts=[(283, 120), (292, 100)])


# ============================================================
# 6. BAR 6 (f315..f390 | 10.5-13.0s): 5 AI ENGINES (1 BEAT = 15 FRAMES EACH!)
# ============================================================
add_text("Bar6_Eyebrow", "BUILD WITH", x=80, y=640, width=920, size=26, bold=True, color="#94a3b8",
         letter_spacing=6, alpha_pts=(314, 318, 386, 391, 100.0))

providers = [
    ("In-App AI", "#60a5fa", 315, "Built right into Studio"),
    ("ChatGPT", "#34d399", 330, "Plugin · paste link"),
    ("Claude", "#f0a084", 345, "Connector · direct import"),
    ("Gemini", "#93a5ff", 360, "Custom MCP"),
    ("Your Key", "#d9f99d", 375, "OpenAI · Anthropic · Gemini"),
]
for idx, (label, col, fs, sub) in enumerate(providers):
    fe = fs + 15
    add_text(f"Bar6_P_{idx}", label, x=40, y=795, width=1000, size=146, bold=True, color=col,
             alpha_pts=[(0, 0), (fs - 1, 0), (fs + 1, 100), (fe - 2, 100), (fe, 0), (659, 0)],
             sx_pts=[(fs, 122), (fs + 6, 100)], ease="CubicOut")
    add_text(f"Bar6_S_{idx}", sub, x=60, y=995, width=960, size=34, bold=False, color="#e2e8f0",
             alpha_pts=[(0, 0), (fs, 0), (fs + 2, 100), (fe - 2, 100), (fe, 0), (659, 0)])

for idx, (_, col, fs, _) in enumerate(providers):
    dx = 540 - 2 * 70 + idx * 70 - 11
    add_pill(f"Bar6_Dot_{idx}", dx, 1140, 22, 22, 11, fill="#334155", alpha_pts=(315, 318, 386, 390, 100.0))
    add_pill(f"Bar6_DotOn_{idx}", dx - 2, 1138, 26, 26, 13, fill=col,
             alpha_pts=[(0, 0), (fs - 1, 0), (fs + 1, 100), (fs + 14, 100), (fs + 15, 0), (659, 0)])


# ============================================================
# 7. BAR 7-8 (f390..f465 | 13.0-15.5s): RUNNING ZOOM ACROSS 142 TEMPLATES!
# ============================================================
add_phone_cam("Bar7_TplTop", "v2_screen_templates.png", [
    (389, 0.50, 0.24, 104, 540, 990),
    (420, 0.50, 0.72, 108, 540, 990),  # fast vertical glide past Stoic -> Water -> Pomodoro -> Home Cooked!
], alpha_pts=(389, 392, 418, 422, 100.0), ease="Linear")

# 3 rapid 15-frame beat-zooms across real scrolled Bento cards!
add_phone_cam("Bar7_TplMid", "v2_screen_templates_mid.png", [
    (419, 0.28, 0.32, 138, 540, 1010),  # WEEKEND sunset!
    (434, 0.28, 0.32, 146, 540, 1010),
    (436, 0.50, 0.51, 108, 540, 1010),  # COFFEE TAB espresso!
    (449, 0.50, 0.51, 114, 540, 1010),
    (451, 0.28, 0.71, 138, 540, 1010),  # SAVINGS 650 amber!
    (465, 0.28, 0.71, 146, 540, 1010),
], alpha_pts=(419, 422, 462, 466, 100.0), ease="CubicOut")

add_pill("Bar7_HdrBg", 0, 0, 1080, 380, 0, fill="#0b0e14", alpha_pts=(390, 394, 462, 466, 100.0))
add_text("Bar7_Eyebrow", "142 READY-TO-USE TEMPLATES", x=60, y=155, width=960, size=24, bold=True, color="#d9f99d",
         letter_spacing=4, alpha_pts=(390, 394, 462, 466, 100.0))
add_text("Bar7_H1", "Swipe. Pick. Done.", x=60, y=210, width=960, size=76, bold=True, color="#ffffff",
         alpha_pts=(390, 394, 419, 422, 100.0))
add_text("Bar7_H2", "Countdowns.", x=60, y=210, width=960, size=82, bold=True, color="#fb923c",
         alpha_pts=(420, 422, 434, 436, 100.0), sx_pts=[(420, 114), (426, 100)])
add_text("Bar7_H3", "Scoreboards.", x=60, y=210, width=960, size=82, bold=True, color="#facc15",
         alpha_pts=(435, 437, 449, 451, 100.0), sx_pts=[(435, 114), (441, 100)])
add_text("Bar7_H4", "Savings Goals.", x=60, y=210, width=960, size=82, bold=True, color="#f59e0b",
         alpha_pts=(450, 452, 463, 466, 100.0), sx_pts=[(450, 114), (456, 100)])


# ============================================================
# 8. BAR 8-9 (f465..f540 | 15.5-18.0s): BEAT MORPH S -> M -> L -> DARK!
# ============================================================
add_text("Bar8_S_Lbl", "SMALL.", x=60, y=220, width=960, size=90, bold=True, color="#0f172a", alpha_pts=(465, 467, 478, 480, 100.0))
add_text("Bar8_M_Lbl", "MEDIUM.", x=60, y=220, width=960, size=90, bold=True, color="#0f172a", alpha_pts=(480, 482, 493, 495, 100.0))
add_text("Bar8_L_Lbl", "LARGE.", x=60, y=220, width=960, size=90, bold=True, color="#0f172a", alpha_pts=(495, 497, 508, 510, 100.0))
add_text("Bar8_D_Lbl", "LIGHT → DARK.", x=60, y=220, width=960, size=86, bold=True, color="#ffffff", alpha_pts=(510, 513, 536, 540, 100.0))

add_img("Bar8_WS", "water_S_5.png", cx=540, cy=1010, alpha_pts=(465, 467, 479, 481, 100.0), sx_pts=[(465, 72), (470, 110), (474, 102)])
add_img("Bar8_WM", "water_M_5.png", cx=540, cy=1010, alpha_pts=(480, 482, 494, 496, 100.0), sx_pts=[(480, 58), (485, 86), (489, 82)])
add_img("Bar8_WL", "water_L_5.png", cx=540, cy=1010, alpha_pts=(495, 497, 508, 512, 100.0), sx_pts=[(495, 68), (500, 86), (504, 82)])
add_img("Bar8_WD", "water_L_dark.png", cx=540, cy=1010, alpha_pts=(509, 513, 536, 541, 100.0), sx_pts=[(509, 82), (517, 88), (540, 74)])

seg_y = 1610
add_pill("Bar8_SegBG", 250, seg_y, 580, 74, 37, fill="#e2e8f0", alpha_pts=(465, 468, 507, 511, 100.0))
add_pill("Bar8_SegS", 258, seg_y + 8, 184, 58, 29, fill="#ffffff", alpha_pts=(465, 467, 479, 480, 100.0))
add_pill("Bar8_SegM", 448, seg_y + 8, 184, 58, 29, fill="#ffffff", alpha_pts=(480, 482, 494, 495, 100.0))
add_pill("Bar8_SegL", 638, seg_y + 8, 184, 58, 29, fill="#ffffff", alpha_pts=(495, 497, 508, 510, 100.0))
add_text("Bar8_TS", "Small", x=258, y=seg_y + 20, width=184, size=28, bold=True, color="#0f172a", alpha_pts=(465, 468, 507, 511, 100.0))
add_text("Bar8_TM", "Medium", x=448, y=seg_y + 20, width=184, size=28, bold=True, color="#0f172a", alpha_pts=(465, 468, 507, 511, 100.0))
add_text("Bar8_TL", "Large", x=638, y=seg_y + 20, width=184, size=28, bold=True, color="#0f172a", alpha_pts=(465, 468, 507, 511, 100.0))


# ============================================================
# 9. BAR 10 (f540..f600 | 18.0-20.0s): HOME SCREEN SNAP + +1 ZOOM DROP!
# ============================================================
HS_PAYOFF_CAM = [
    (540, HS_SLOT_NX, HS_SLOT_NY, 92, 540, 1010),
    (555, HS_SLOT_NX, HS_SLOT_NY, 118, 540, 1000),  # SNAP on Beat 38!
    (568, HS_SLOT_NX, HS_SLOT_NY, 118, 540, 1000),
    (574, 0.78, 0.375, 146, 540, 990),              # Punch zoom tight into +1 button!
    (600, 0.78, 0.375, 152, 540, 990),
]
add_phone_cam("Bar10_Home", "v2_screen_homescreen.png", HS_PAYOFF_CAM, alpha_pts=(539, 543, 596, 601, 100.0))

# Tight widget coordinates tracking the exact camera zoom!
w5_cx, w5_cy, w5_sc = [], [], []
w6_cx, w6_cy, w6_sc = [], [], []
for f, nx, ny, sc, tx, ty in HS_PAYOFF_CAM:
    s = sc / 100.0
    wx = tx + (HS_SLOT_NX - nx) * SW * s
    wy = ty + (HS_SLOT_NY - ny) * SH * s
    wsc = 67.2 * s  # tight 510px -> exact 2x2 iOS slot!
    w5_cx.append((f, wx))
    w5_cy.append((f, wy - (160 if f == 540 else 0)))
    w5_sc.append((f, 112 if f == 540 else wsc))
    w6_cx.append((f, wx))
    w6_cy.append((f, wy))
    w6_sc.append((f, wsc * (1.06 if f == 574 else 1.0)))

add_img("Bar10_W5", "water_S_5_tight.png", cx_pts=w5_cx, cy_pts=w5_cy, sx_pts=w5_sc,
        alpha_pts=[(0, 0), (541, 0), (545, 100), (569, 100), (571, 0), (659, 0)])
add_img("Bar10_W6", "water_S_6_tight.png", cx_pts=w6_cx, cy_pts=w6_cy, sx_pts=w6_sc,
        alpha_pts=[(0, 0), (569, 0), (571, 100), (596, 100), (601, 0), (659, 0)])

# Tap ripple dead-on +1 top-right corner of the zoomed widget!
add_img("Bar10_TapRipple", "tap_ring.png",
        cx=540 + (0.785 - 0.78) * SW * 1.46 + 38,
        cy=990 + (0.370 - 0.375) * SH * 1.46 + 10,
        alpha_pts=[(0, 0), (568, 0), (571, 98), (584, 0), (659, 0)],
        sx_pts=[(568, 30), (584, 150)])

add_pill("Bar10_HdrBg", 0, 0, 1080, 360, 0, fill="#0b0e14", alpha_pts=(541, 546, 595, 600, 100.0))
add_text("Bar10_H1", "DROP IT IN.", x=60, y=195, width=960, size=86, bold=True, color="#ffffff",
         alpha_pts=(544, 548, 568, 570, 100.0))
add_text("Bar10_H2", "5/8 → 6/8. LIVE.", x=60, y=195, width=960, size=82, bold=True, color="#d9f99d",
         alpha_pts=(570, 573, 596, 601, 100.0), sx_pts=[(570, 118), (578, 100)])


# ============================================================
# 10. BAR 11 (f600..f660 | 20.0-22.0s): PUNCHY END CARD!
# ============================================================
add_img("End_Icon", "icon_dark.png", cx=540, cy=770,
        alpha_pts=(599, 605, 654, 659, 100.0),
        sx_pts=[(599, 44), (609, 64), (616, 58), (659, 60)])
add_text("End_Title", "AI Widget Maker", x=60, y=990, width=960, size=82, bold=True, color="#ffffff",
         alpha_pts=(602, 609, 654, 659, 100.0), sx_pts=[(602, 112), (611, 100)])
add_text("End_Tagline", "Imagine and Generate.", x=60, y=1096, width=960, size=44, bold=True, color="#d9f99d",
         alpha_pts=(607, 615, 654, 659, 100.0))
add_pill("End_Bar", 480, 1188, 120, 6, 3, fill="#3b82f6", alpha_pts=(611, 618, 654, 659, 100.0))
add_text("End_CTA", "Download on the App Store", x=60, y=1260, width=960, size=28, bold=False, color="#94a3b8",
         letter_spacing=1.5, alpha_pts=(614, 622, 654, 659, 100.0))

with open(SCRIPT_JSON, "w") as f:
    json.dump(cmds, f, indent=2)
print(f"Generated {len(cmds)} AniCraft v2 commands -> {SCRIPT_JSON}")

for old_f in (PROJECT_INIT, PROJECT_FINAL):
    if os.path.exists(old_f):
        os.remove(old_f)

subprocess.run([ANICRAFT, "new", "--out", PROJECT_INIT, "--width", str(W), "--height", str(H), "--fps", str(FPS)], check=True)
res = subprocess.run([ANICRAFT, "run", PROJECT_INIT, SCRIPT_JSON, "--save", PROJECT_FINAL], capture_output=True, text=True)
if res.returncode != 0:
    print("ANICRAFT RUN FAILED!")
    print("STDOUT:", res.stdout[-2000:])
    print("STDERR:", res.stderr[-2000:])
    sys.exit(1)
print(f"Saved editable AniCraft v2 project: {PROJECT_FINAL} ({os.path.getsize(PROJECT_FINAL)//1024}KB)")

if "--no-render" in sys.argv:
    sys.exit(0)

if os.path.exists(FRAMES_DIR):
    shutil.rmtree(FRAMES_DIR)
os.makedirs(FRAMES_DIR, exist_ok=True)
res2 = subprocess.run([
    ANICRAFT, "render-seq", "--out-dir", FRAMES_DIR, "--from", "1", "--to", str(TOTAL_FRAMES), PROJECT_FINAL
], capture_output=True, text=True)
if res2.returncode != 0:
    print("RENDER-SEQ FAILED:", res2.stderr[-2000:])
    sys.exit(1)

subprocess.run([
    "ffmpeg", "-y",
    "-framerate", str(FPS),
    "-i", f"{FRAMES_DIR}/frame_%05d.png",
    "-i", f"{ASSETS}/beat_soundtrack.wav",
    "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-pix_fmt", "yuv420p",
    "-c:a", "aac", "-b:a", "192k", "-ar", "48000",
    "-shortest", "-movflags", "+faststart",
    VIDEO_FINAL,
], check=True)
print(f"Final v2 MP4 ready: {VIDEO_FINAL} ({os.path.getsize(VIDEO_FINAL)//1024}KB)")
