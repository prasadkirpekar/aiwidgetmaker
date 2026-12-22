#!/usr/bin/env python3
"""
Builds an editable 1080x1920 30fps AniCraft project (.anicraft) for the
24.5s AI Widget Maker Apple-keynote promo reel, using exact center-origin
coordinate compensation, then renders via anicraft-cli render-seq + ffmpeg.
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
FRAMES_DIR = f"{OUT}/frames"
ANICRAFT = "/Applications/AniCraft.app/Contents/MacOS/anicraft-cli"
PROJECT_INIT = f"{OUT}/promo_init.anicraft"
PROJECT_FINAL = f"{OUT}/ai_widget_maker_promo.anicraft"
SCRIPT_JSON = f"{OUT}/promo_script.json"
VIDEO_FINAL = f"{OUT}/ai_widget_maker_promo_9x16.mp4"

os.makedirs(OUT, exist_ok=True)

FPS = 30
TOTAL_FRAMES = 735  # 24.5s @ 30fps (0..734)
W, H = 1080, 1920
FONT = "Helvetica Neue"

_dim_cache = {}


def png_size(filename):
    if filename not in _dim_cache:
        with open(f"{ASSETS}/{filename}", "rb") as fh:
            fh.read(16)
            _dim_cache[filename] = struct.unpack(">II", fh.read(8))
    return _dim_cache[filename]


cmds = []


def add(cmd, params):
    cmds.append({"cmd": cmd, "params": params})


def set_keys(prop, points, easing="CubicOut"):
    if not points:
        return
    # Deduplicate same frame keeping last, ensure sorted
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
                mid = (f0 + f1) // 2
                add("motion.set_ease", {"easing": easing, "property": prop, "frame": int(mid)})


def alpha_window(fade_in_start, fade_in_end, fade_out_start, fade_out_end, peak=100.0, easing="CubicOut"):
    pts = []
    if fade_in_start > 0:
        pts.append((0, 0.0))
        if fade_in_start - 1 > 0:
            pts.append((fade_in_start - 1, 0.0))
    else:
        pts.append((0, peak if fade_in_end == 0 else 0.0))
    if fade_in_end > fade_in_start:
        pts.append((fade_in_end, peak))
    elif fade_in_start > 0:
        pts.append((fade_in_start, peak))
    if fade_out_start < TOTAL_FRAMES - 1:
        pts.append((fade_out_start, peak))
    if fade_out_end < TOTAL_FRAMES - 1:
        pts.append((fade_out_end, 0.0))
        pts.append((TOTAL_FRAMES - 1, 0.0))
    else:
        pts.append((TOTAL_FRAMES - 1, 0.0 if fade_out_end == TOTAL_FRAMES - 1 else peak))
    set_keys("alpha", pts, easing=easing)


def interp_series(pts, frame):
    """Linear lookup helper when cx/cy/sx/sy keyframes have slightly different frames."""
    if not pts:
        return None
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


def add_image_layer(name, filename, cx=540, cy=960, alpha_pts=None,
                    cx_pts=None, cy_pts=None, sx_pts=None, sy_pts=None,
                    rot_pts=None, scale_ease="CubicOut", pos_ease="CubicOut",
                    rot_ease="CubicOut", alpha_ease="CubicOut"):
    """
    AniCraft scales & rotates imported bitmaps around their registration point (top-left).
    To keep every image mathematically centered at (cx, cy) across every scale change,
    we compute exact top-left (x, y) compensation at the union of all position/scale frames.
    """
    iw, ih = png_size(filename)
    sx_s = sx_pts if sx_pts is not None else [(0, 100.0)]
    sy_s = sy_pts if sy_pts is not None else sx_s
    cx_s = cx_pts if cx_pts is not None else [(0, float(cx))]
    cy_s = cy_pts if cy_pts is not None else [(0, float(cy))]

    # Collect union of frames where center or scale changes
    union_frames = sorted(set(
        [0] +
        [int(f) for f, _ in sx_s] +
        [int(f) for f, _ in sy_s] +
        [int(f) for f, _ in cx_s] +
        [int(f) for f, _ in cy_s]
    ))
    tl_x_pts = []
    tl_y_pts = []
    for f in union_frames:
        cxi = interp_series(cx_s, f)
        cyi = interp_series(cy_s, f)
        sxi = interp_series(sx_s, f)
        syi = interp_series(sy_s, f)
        tl_x_pts.append((f, cxi - iw * (sxi / 100.0) / 2.0))
        tl_y_pts.append((f, cyi - ih * (syi / 100.0) / 2.0))

    # Import at frame-0 compensated top-left
    add("file.import", {"path": f"{ASSETS}/{filename}", "x": tl_x_pts[0][1], "y": tl_y_pts[0][1], "layer": "new"})
    add("layer.rename", {"name": name})
    add("timeline.insert_frame", {"frame": 0, "count": TOTAL_FRAMES - 1, "advance": False})
    add("timeline.create_motion_tween", {"frame": 0})

    if sx_pts is not None:
        set_keys("scale_x", sx_s, easing=scale_ease)
    if sy_pts is not None or sx_pts is not None:
        set_keys("scale_y", sy_s, easing=scale_ease)
    # Use identical easing as scale when compensating scale-only centering so center never drifts mid-curve!
    comp_ease_x = pos_ease if cx_pts is not None else scale_ease
    comp_ease_y = pos_ease if cy_pts is not None else scale_ease
    set_keys("x", tl_x_pts, easing=comp_ease_x)
    set_keys("y", tl_y_pts, easing=comp_ease_y)

    if rot_pts is not None:
        set_keys("rotation", rot_pts, easing=rot_ease)
    if alpha_pts is not None:
        if isinstance(alpha_pts, tuple) and len(alpha_pts) in (4, 5):
            alpha_window(*alpha_pts, easing=alpha_ease)
        else:
            set_keys("alpha", alpha_pts, easing=alpha_ease)


def add_text_layer(name, text, x=60, y=220, width=960, size=64, bold=True,
                   color="#ffffff", align="center", letter_spacing=0, line_spacing=6,
                   alpha_pts=None, x_pts=None, y_pts=None, sx_pts=None, sy_pts=None,
                   scale_ease="CubicOut", pos_ease="CubicOut", alpha_ease="CubicOut"):
    """For center-scaled text, compensate top-left using box center (x + width/2, y + est_h/2)."""
    add("layer.new", {"name": name})
    add("text.create", {
        "text": text,
        "type": "static",
        "x": x,
        "y": y,
        "width": width,
        "font": FONT,
        "size": size,
        "bold": bold,
        "color": color,
        "align": align,
        "letter_spacing": letter_spacing,
        "line_spacing": line_spacing,
    })
    add("timeline.insert_frame", {"frame": 0, "count": TOTAL_FRAMES - 1, "advance": False})
    add("timeline.create_motion_tween", {"frame": 0})
    if sx_pts is not None:
        sy_s = sy_pts if sy_pts is not None else sx_pts
        set_keys("scale_x", sx_pts, easing=scale_ease)
        set_keys("scale_y", sy_s, easing=scale_ease)
        # Compensate horizontal & vertical center of text block during scale pulse
        lines = text.count("\n") + 1
        est_h = lines * (size * 1.18 + line_spacing)
        bcx = x + width / 2.0
        bcy = y + est_h / 2.0
        comp_x = [(f, bcx - width * (s / 100.0) / 2.0) for f, s in sx_pts]
        comp_y = [(f, bcy - est_h * (s / 100.0) / 2.0) for f, s in sy_s]
        set_keys("x", comp_x, easing=scale_ease)
        set_keys("y", comp_y, easing=scale_ease)
    else:
        if x_pts is not None:
            set_keys("x", x_pts, easing=pos_ease)
        if y_pts is not None:
            set_keys("y", y_pts, easing=pos_ease)
    if alpha_pts is not None:
        if isinstance(alpha_pts, tuple) and len(alpha_pts) in (4, 5):
            alpha_window(*alpha_pts, easing=alpha_ease)
        else:
            set_keys("alpha", alpha_pts, easing=alpha_ease)


def add_typing_layer(name, text, x, y, width, size, color, f_start, f_end):
    add("layer.new", {"name": name})
    add("timeline.insert_frame", {"frame": 0, "count": TOTAL_FRAMES - 1, "advance": False})
    chars = list(text)
    span = f_end - f_start
    last_frame = -1
    for i in range(1, len(chars) + 1):
        f = f_start + int(round((i - 1) * span / max(1, len(chars))))
        if f <= last_frame:
            f = last_frame + 1
        last_frame = f
        cursor = "|" if (i % 4 != 0 or i == len(chars)) else ""
        snippet = "".join(chars[:i]) + cursor
        add("timeline.insert_blank_keyframe", {"frame": f, "advance": False})
        add("timeline.goto", {"frame": f})
        add("text.create", {
            "text": snippet,
            "type": "static",
            "x": x,
            "y": y,
            "width": width,
            "font": FONT,
            "size": size,
            "bold": False,
            "color": color,
            "align": "left",
            "line_spacing": 6,
        })
    clear_f = min(TOTAL_FRAMES - 1, f_end + 8)
    add("timeline.insert_blank_keyframe", {"frame": clear_f, "advance": False})
    add("timeline.goto", {"frame": 0})


def add_rect_pill_layer(name, x, y, w, h, radius, fill, stroke=None, stroke_width=0, alpha_pts=None):
    add("layer.new", {"name": name})
    params = {"x": x, "y": y, "w": w, "h": h, "radius": radius, "fill": fill, "stroke": stroke, "stroke_width": stroke_width, "object": True}
    add("draw.rect", params)
    add("timeline.insert_frame", {"frame": 0, "count": TOTAL_FRAMES - 1, "advance": False})
    add("timeline.create_motion_tween", {"frame": 0})
    if alpha_pts is not None:
        if isinstance(alpha_pts, tuple) and len(alpha_pts) in (4, 5):
            alpha_window(*alpha_pts)
        else:
            set_keys("alpha", alpha_pts)


# ============================================================
# 1. STAGE & BACKDROPS
# ============================================================
add("doc.set_stage", {"width": W, "height": H, "fps": FPS, "background": "#0b0e14"})
add_image_layer("BG_Obsidian", "bg_obsidian.png", cx=540, cy=960)

add_image_layer(
    "Glow_Cobalt", "glow_cobalt.png", cx=540, cy=980,
    alpha_pts=[
        (0, 36), (58, 36), (72, 62), (160, 48), (168, 92), (218, 68), (226, 85),
        (244, 0), (315, 0), (340, 42), (412, 0), (630, 0), (652, 74), (734, 62)
    ],
    sx_pts=[(0, 95), (168, 128), (225, 108), (652, 118), (734, 130)],
)
add_image_layer(
    "Glow_Emerald_ChatGPT", "glow_emerald.png", cx=540, cy=960,
    alpha_pts=[(0, 0), (242, 0), (247, 88), (261, 84), (265, 0), (734, 0)],
)
add_image_layer(
    "Glow_Terra_Claude", "glow_terra.png", cx=540, cy=960,
    alpha_pts=[(0, 0), (260, 0), (265, 88), (278, 84), (282, 0), (734, 0)],
)
add_image_layer(
    "Glow_Iris_Gemini", "glow_iris.png", cx=540, cy=960,
    alpha_pts=[(0, 0), (277, 0), (282, 90), (296, 84), (300, 0), (734, 0)],
)
add_image_layer(
    "Glow_Lime", "glow_lime.png", cx=540, cy=960,
    alpha_pts=[
        (0, 0), (156, 0), (164, 58), (185, 22), (218, 0),
        (295, 0), (300, 82), (314, 72), (320, 0),
        (586, 0), (591, 68), (618, 28), (632, 0),
        (638, 0), (658, 50), (734, 42)
    ],
    sx_pts=[(0, 90), (164, 120), (300, 115), (591, 100), (658, 125)],
)
add_image_layer(
    "BG_Porcelain", "bg_porcelain.png", cx=540, cy=960,
    alpha_pts=(414, 426, 495, 508, 100.0),
)


# ============================================================
# 2. ACT I (0.0 - 2.1s | f0..f64): THE EMPTY HOME SCREEN SLOT
# ============================================================
PHONE_CX, PHONE_CY = 540, 1130
# Exact pixel-aligned iOS 2x2 slot directly underneath Reminders + AI Widget Maker!
SLOT_CX, SLOT_CY = 685, 1034

add_image_layer(
    "Act1_HomeScreen", "screen_homescreen.png", cx=PHONE_CX, cy=PHONE_CY,
    alpha_pts=(0, 8, 52, 64, 100.0),
    sx_pts=[(0, 92), (24, 100), (50, 100), (64, 116)],
)
add_image_layer(
    "Act1_PhoneBezel", "iphone_frame.png", cx=PHONE_CX, cy=PHONE_CY,
    alpha_pts=(0, 8, 52, 64, 100.0),
    sx_pts=[(0, 92), (24, 100), (50, 100), (64, 116)],
)
add_image_layer(
    "Act1_SlotPulse", "slot_pulse.png", cx=SLOT_CX, cy=SLOT_CY,
    alpha_pts=[(0, 0), (10, 96), (26, 62), (38, 100), (52, 92), (62, 0), (734, 0)],
    sx_pts=[(0, 42), (16, 48.5), (28, 45), (40, 49), (52, 46.5), (62, 58)],
    scale_ease="QuadInOut",
)
add_text_layer(
    "Act1_Eyebrow", "YOUR HOME SCREEN", x=90, y=170, width=900, size=24, bold=True,
    color="#d9f99d", letter_spacing=4, alpha_pts=(4, 14, 50, 60, 100.0),
)
add_text_layer(
    "Act1_Headline", "Every app gives you\nthe same grid.", x=70, y=220, width=940, size=68, bold=True,
    color="#ffffff", line_spacing=8, alpha_pts=(6, 18, 50, 60, 100.0),
    y_pts=[(6, 250), (20, 220)],
)


# ============================================================
# 3. ACT I (2.0 - 7.5s | f58..f225): STUDIO -> TYPING -> BLOOM!
# ============================================================
add_image_layer(
    "Act1b_StudioScreen", "screen_studio.png", cx=540, cy=1140,
    alpha_pts=[(0, 0), (58, 0), (72, 100), (150, 100), (165, 0), (734, 0)],
    sx_pts=[(58, 86), (76, 98), (150, 98), (166, 86)],
)
add_image_layer(
    "Act1b_StudioBezel", "iphone_frame.png", cx=540, cy=1140,
    alpha_pts=[(0, 0), (58, 0), (72, 100), (150, 100), (165, 0), (734, 0)],
    sx_pts=[(58, 86), (76, 98), (150, 98), (166, 86)],
)
add_text_layer(
    "Act1b_Eyebrow", "WIDGET STUDIO", x=90, y=170, width=900, size=24, bold=True,
    color="#60a5fa", letter_spacing=4, alpha_pts=(62, 72, 150, 159, 100.0),
)
add_text_layer(
    "Act1b_Headline", "Describe it in\none sentence.", x=70, y=220, width=940, size=72, bold=True,
    color="#ffffff", line_spacing=8, alpha_pts=(64, 76, 150, 159, 100.0),
    y_pts=[(64, 250), (78, 220)],
)

# Floating crisp prompt composer card + live typing!
add_image_layer(
    "Act1b_Composer", "prompt_composer.png", cx=540, cy=1240,
    alpha_pts=(68, 78, 154, 162, 100.0),
    sx_pts=[(68, 84), (80, 104), (86, 100), (154, 100), (162, 88)],
)
add_typing_layer(
    "Act1b_TypingText",
    "Daily hydration ring with +1 and Undo",
    x=148, y=1219, width=650, size=34, color="#0f172a",
    f_start=76, f_end=149,
)
# Send button tap ripple at f153 (5.1s) -> centered on cobalt send circle!
add_image_layer(
    "Act1b_SendRipple", "tap_ring.png", cx=904, cy=1240,
    alpha_pts=[(0, 0), (152, 0), (154, 96), (164, 0), (734, 0)],
    sx_pts=[(152, 24), (164, 118)],
)

# THE BLOOM! Dead-center Hydration Ring pops straight out of the prompt!
add_image_layer(
    "Act1c_HeroWater", "water_S_5.png", cx=540, cy=990,
    alpha_pts=(158, 168, 214, 226, 100.0),
    sx_pts=[(158, 42), (171, 130), (178, 120), (212, 124), (226, 86)],
)
add_text_layer(
    "Act1c_Headline", "Built live. Instantly.", x=60, y=310, width=960, size=76, bold=True,
    color="#ffffff", alpha_pts=(162, 174, 214, 225, 100.0),
    y_pts=[(162, 344), (176, 310)],
)
add_text_layer(
    "Act1c_Sub", "Native iPhone widget  ·  Tap-interactive  ·  Ready right now", x=60, y=1480, width=960, size=28, bold=False,
    color="#cbd5e1", alpha_pts=(170, 182, 214, 224, 100.0),
)


# ============================================================
# 4. ACT II (7.5 - 10.5s | f225..f316): 5-BEAT AI PROVIDER PULSE
# ============================================================
add_text_layer(
    "Act2a_Eyebrow", "BUILD WITH ANY AI YOU LOVE", x=80, y=580, width=920, size=26, bold=True,
    color="#94a3b8", letter_spacing=5, alpha_pts=(224, 234, 306, 316, 100.0),
)

providers = [
    ("In-App AI", "#60a5fa", 228, 244, "Fastest · built right into Studio"),
    ("ChatGPT", "#34d399", 245, 262, "Plugin · paste a link into Studio"),
    ("Claude", "#f0a084", 263, 279, "Connector · opens straight in Studio"),
    ("Gemini", "#93a5ff", 280, 297, "Custom MCP · ready for power users"),
    ("Your Key", "#d9f99d", 298, 315, "OpenAI, Anthropic, or Gemini"),
]
for idx, (label, col, fs, fe, sub) in enumerate(providers):
    add_text_layer(
        f"Act2a_Prov_{idx}", label, x=50, y=790, width=980, size=144, bold=True,
        color=col, alpha_pts=[(0, 0), (fs - 1, 0), (fs + 2, 100), (fe - 2, 100), (fe + 2, 0), (734, 0)],
        sx_pts=[(fs - 1, 88), (fs + 4, 103), (fs + 9, 100)],
    )
    add_text_layer(
        f"Act2a_Sub_{idx}", sub, x=70, y=990, width=940, size=34, bold=False,
        color="#e2e8f0", alpha_pts=[(0, 0), (fs, 0), (fs + 3, 100), (fe - 2, 100), (fe + 2, 0), (734, 0)],
    )

dot_y = 1170
dot_start_x = 540 - 2 * 70
for idx, (_, col, fs, fe, _) in enumerate(providers):
    dx = dot_start_x + idx * 70 - 11
    add_rect_pill_layer(f"Act2a_DotBg_{idx}", dx, dot_y, 22, 22, 11, fill="#334155", alpha_pts=(224, 232, 308, 316, 100.0))
    add_rect_pill_layer(f"Act2a_DotLit_{idx}", dx - 2, dot_y - 2, 26, 26, 13, fill=col, alpha_pts=[(0, 0), (fs - 1, 0), (fs + 2, 100), (fe + 1, 100), (fe + 4, 0), (734, 0)])


# ============================================================
# 5. ACT II (10.5 - 13.9s | f315..f417): 142+ LIVE DESIGNS CASCADE
# ============================================================
add_text_layer(
    "Act2b_Eyebrow", "READY-TO-USE TEMPLATES", x=80, y=155, width=920, size=24, bold=True,
    color="#d9f99d", letter_spacing=4, alpha_pts=(317, 326, 405, 415, 100.0),
)
add_text_layer(
    "Act2b_Headline", "Or start from 142\nlive designs.", x=60, y=205, width=960, size=74, bold=True,
    color="#ffffff", line_spacing=6, alpha_pts=(318, 328, 405, 415, 100.0),
    y_pts=[(318, 238), (332, 205)],
)

# Clean, unobstructed 6-card gallery layout with gentle opposing vertical parallax!
bento_cards = [
    ("Bento_Stoic", "card_stoic.png", 540, 560, 72, -1.8, 318, 414, 140, -110),
    ("Bento_Weekend", "card_weekend.png", 310, 920, 72, -3.0, 322, 416, 230, -160),
    ("Bento_Pomodoro", "card_pomodoro.png", 770, 920, 72, 2.8, 325, 416, 260, -180),
    ("Bento_Coffee", "card_coffee.png", 540, 1275, 72, 1.5, 329, 417, 310, -210),
    ("Bento_Savings", "card_savings.png", 310, 1625, 70, 2.6, 334, 417, 330, -220),
    ("Bento_Focus", "card_focus.png", 770, 1625, 70, -2.4, 337, 417, 360, -240),
]
for name, fname, cx, cy, sc, rot, fs, fe, dy_in, dy_out in bento_cards:
    add_image_layer(
        name, fname, cx=cx, cy=cy,
        alpha_pts=(fs, fs + 12, fe - 14, fe, 100.0),
        cy_pts=[(fs, cy + dy_in), (fs + 38, cy), (fe - 18, cy + dy_out * 0.45), (fe, cy + dy_out)],
        sx_pts=[(fs, sc * 0.90), (fs + 26, sc), (fe, sc * 1.03)],
        rot_pts=[(fs, rot * 1.4), (fe, rot * 0.4)],
        pos_ease="CubicOut",
    )


# ============================================================
# 6. ACT II (13.9 - 17.9s | f417..f537): S -> M -> L & LIGHT -> DARK
# ============================================================
add_text_layer(
    "Act2c_Eyebrow", "EVERY SIZE & APPEARANCE", x=80, y=180, width=920, size=24, bold=True,
    color="#1d4ed8", letter_spacing=4, alpha_pts=(420, 430, 492, 502, 100.0),
)
add_text_layer("Act2c_Label_S", "Small", x=80, y=236, width=920, size=82, bold=True, color="#0f172a", alpha_pts=(422, 428, 447, 452, 100.0))
add_text_layer("Act2c_Label_M", "Medium", x=80, y=236, width=920, size=82, bold=True, color="#0f172a", alpha_pts=(450, 455, 474, 479, 100.0))
add_text_layer("Act2c_Label_L", "Large", x=80, y=236, width=920, size=82, bold=True, color="#0f172a", alpha_pts=(477, 482, 495, 502, 100.0))
add_text_layer(
    "Act2c_Label_Dark", "Light to Dark.\nAutomatically.", x=70, y=200, width=940, size=70, bold=True,
    color="#ffffff", line_spacing=8, alpha_pts=(496, 506, 528, 537, 100.0),
)

# Dead-center Hydration Ring morphing S -> M -> L -> Dark!
add_image_layer(
    "Act2c_Water_S", "water_S_5.png", cx=540, cy=990,
    alpha_pts=(420, 426, 448, 454, 100.0),
    sx_pts=[(420, 70), (430, 106), (436, 100), (448, 102), (454, 128)],
    sy_pts=[(420, 70), (430, 106), (436, 100), (448, 102), (454, 96)],
)
add_image_layer(
    "Act2c_Water_M", "water_M_5.png", cx=540, cy=990,
    alpha_pts=(449, 454, 475, 481, 100.0),
    sx_pts=[(449, 54), (459, 84), (465, 80), (475, 82), (481, 82)],
    sy_pts=[(449, 82), (459, 84), (465, 80), (475, 82), (481, 118)],
)
add_image_layer(
    "Act2c_Water_L", "water_L_5.png", cx=540, cy=990,
    alpha_pts=(476, 482, 496, 508, 100.0),
    sx_pts=[(476, 76), (486, 84), (492, 80), (508, 80)],
    sy_pts=[(476, 46), (486, 84), (492, 80), (508, 80)],
)
add_image_layer(
    "Act2c_Water_LDark", "water_L_dark.png", cx=540, cy=990,
    alpha_pts=(496, 508, 528, 538, 100.0),
    sx_pts=[(496, 80), (512, 82), (538, 70)],
    sy_pts=[(496, 80), (512, 82), (538, 70)],
)

seg_y = 1610
add_rect_pill_layer("Act2c_SegBG", 250, seg_y, 580, 74, 37, fill="#e2e8f0", alpha_pts=(422, 430, 493, 502, 100.0))
add_rect_pill_layer("Act2c_Seg_S", 258, seg_y + 8, 184, 58, 29, fill="#ffffff", alpha_pts=(422, 427, 448, 452, 100.0))
add_rect_pill_layer("Act2c_Seg_M", 448, seg_y + 8, 184, 58, 29, fill="#ffffff", alpha_pts=(450, 454, 475, 479, 100.0))
add_rect_pill_layer("Act2c_Seg_L", 638, seg_y + 8, 184, 58, 29, fill="#ffffff", alpha_pts=(477, 481, 494, 502, 100.0))
add_text_layer("Act2c_Txt_S", "Small", x=258, y=seg_y + 20, width=184, size=28, bold=True, color="#0f172a", alpha_pts=(422, 430, 493, 502, 100.0))
add_text_layer("Act2c_Txt_M", "Medium", x=448, y=seg_y + 20, width=184, size=28, bold=True, color="#0f172a", alpha_pts=(422, 430, 493, 502, 100.0))
add_text_layer("Act2c_Txt_L", "Large", x=638, y=seg_y + 20, width=184, size=28, bold=True, color="#0f172a", alpha_pts=(422, 430, 493, 502, 100.0))


# ============================================================
# 7. ACT III (17.9 - 21.2s | f537..f636): SNAP + LIVE +1 TAP!
# ============================================================
add_image_layer(
    "Act3_HomeScreen", "screen_homescreen.png", cx=PHONE_CX, cy=PHONE_CY,
    alpha_pts=(535, 548, 624, 636, 100.0),
    sx_pts=[(535, 92), (550, 100), (620, 100), (636, 110)],
)
add_image_layer(
    "Act3_PhoneBezel", "iphone_frame.png", cx=PHONE_CX, cy=PHONE_CY,
    alpha_pts=(535, 548, 624, 636, 100.0),
    sx_pts=[(535, 92), (550, 100), (620, 100), (636, 110)],
)
add_image_layer(
    "Act3_SlotWait", "slot_pulse.png", cx=SLOT_CX, cy=SLOT_CY,
    alpha_pts=[(0, 0), (538, 0), (544, 85), (553, 85), (556, 0), (734, 0)],
    sx_pts=[(538, 46), (554, 48.5)],
)

# Real Small Hydration 5/8 flies in and snaps EXACTLY beneath Reminders + AI Widget Maker!
add_image_layer(
    "Act3_Widget_5", "water_S_5_tight.png", cx=SLOT_CX, cy=SLOT_CY,
    alpha_pts=[(0, 0), (540, 0), (544, 100), (589, 100), (591, 0), (734, 0)],
    cx_pts=[(540, 540), (553, SLOT_CX), (558, SLOT_CX)],
    cy_pts=[(540, 820), (553, SLOT_CY + 5), (558, SLOT_CY)],
    sx_pts=[(540, 92), (553, 44.5), (558, 46.3), (588, 46.3)],
)
add_image_layer(
    "Act3_Widget_6", "water_S_6_tight.png", cx=SLOT_CX, cy=SLOT_CY,
    alpha_pts=[(0, 0), (588, 0), (590, 100), (624, 100), (636, 0), (734, 0)],
    sx_pts=[(588, 43.8), (594, 48.5), (600, 46.3), (622, 46.3), (636, 51)],
)
# Tap ripple centered directly over the +1 pill in top-right of the snapped 2x2 widget!
add_image_layer(
    "Act3_TapRipple", "tap_ring.png", cx=SLOT_CX + 73, cy=SLOT_CY - 74,
    alpha_pts=[(0, 0), (587, 0), (589, 98), (604, 0), (734, 0)],
    sx_pts=[(587, 22), (604, 118)],
)

add_text_layer(
    "Act3_Eyebrow", "ONE TAP. RIGHT ON YOUR HOME SCREEN.", x=60, y=170, width=960, size=23, bold=True,
    color="#d9f99d", letter_spacing=3.5, alpha_pts=(542, 552, 622, 632, 100.0),
)
add_text_layer("Act3_Headline_Snap", "Drop it in.", x=70, y=220, width=940, size=76, bold=True, color="#ffffff", alpha_pts=(544, 554, 584, 591, 100.0))
add_text_layer(
    "Act3_Headline_Tap", "5/8  →  6/8. Live.", x=70, y=220, width=940, size=76, bold=True,
    color="#d9f99d", alpha_pts=(589, 596, 622, 632, 100.0),
    y_pts=[(589, 245), (598, 220)],
)


# ============================================================
# 8. END CARD (21.1 - 24.5s | f633..f734): ICON + TAGLINE
# ============================================================
add_image_layer(
    "End_Icon", "icon_dark.png", cx=540, cy=770,
    alpha_pts=(634, 648, 728, 734, 100.0),
    sx_pts=[(634, 48), (654, 62), (664, 58), (734, 60)],
)
add_text_layer(
    "End_Title", "AI Widget Maker", x=60, y=990, width=960, size=82, bold=True,
    color="#ffffff", alpha_pts=(640, 654, 728, 734, 100.0),
    y_pts=[(640, 1022), (658, 990)],
)
add_text_layer(
    "End_Tagline", "Imagine and Generate.", x=60, y=1096, width=960, size=44, bold=True,
    color="#d9f99d", alpha_pts=(648, 662, 728, 734, 100.0),
    y_pts=[(648, 1124), (666, 1096)],
)
add_rect_pill_layer("End_Bar", 480, 1188, 120, 6, 3, fill="#3b82f6", alpha_pts=(654, 668, 728, 734, 100.0))
add_text_layer(
    "End_CTA", "Download on the App Store", x=60, y=1260, width=960, size=28, bold=False,
    color="#94a3b8", letter_spacing=1.5, alpha_pts=(658, 672, 728, 734, 100.0),
)

with open(SCRIPT_JSON, "w") as f:
    json.dump(cmds, f, indent=2)

print(f"Generated {len(cmds)} AniCraft commands -> {SCRIPT_JSON}")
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
print(f"Saved editable AniCraft project: {PROJECT_FINAL} ({os.path.getsize(PROJECT_FINAL)//1024}KB)")

if "--no-render" in sys.argv:
    sys.exit(0)

# Fast pure-AniCraft render-seq (~2.5 minutes vs pipe stall!)
if os.path.exists(FRAMES_DIR):
    shutil.rmtree(FRAMES_DIR)
os.makedirs(FRAMES_DIR, exist_ok=True)
res2 = subprocess.run([
    ANICRAFT, "render-seq",
    "--out-dir", FRAMES_DIR,
    "--from", "1",
    "--to", str(TOTAL_FRAMES),
    PROJECT_FINAL,
], capture_output=True, text=True)
if res2.returncode != 0:
    print("ANICRAFT RENDER-SEQ FAILED!")
    print("STDOUT:", res2.stdout[-2000:])
    print("STDERR:", res2.stderr[-2000:])
    sys.exit(1)
print(f"Rendered {TOTAL_FRAMES} PNG frames -> {FRAMES_DIR}")

# Mux PNG sequence + stereo soundtrack into high-compatibility H.264/AAC MP4
subprocess.run([
    "ffmpeg", "-y",
    "-framerate", str(FPS),
    "-i", f"{FRAMES_DIR}/frame_%05d.png",
    "-i", f"{ASSETS}/soundtrack.wav",
    "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-pix_fmt", "yuv420p",
    "-c:a", "aac", "-b:a", "192k", "-ar", "48000",
    "-shortest", "-movflags", "+faststart",
    VIDEO_FINAL,
], check=True)
print(f"Final promo MP4 ready: {VIDEO_FINAL} ({os.path.getsize(VIDEO_FINAL)//1024}KB)")
