#!/usr/bin/env python3
"""
Synthesizes a driving, upbeat, 'running with the beats' 120 BPM electronic
Apple-ad soundtrack (22.0s, 44 exact beats, 48kHz stereo) with frame-locked foley!
At 30fps: 1 beat = EXACTLY 15 frames (0.500s).
"""
import math
import os
import random
import struct
import wave

SR = 48000
DUR = 22.0
BPM = 120.0
BEAT = 60.0 / BPM  # 0.500s exact!
N = int(SR * DUR)

buf_l = [0.0] * N
buf_r = [0.0] * N


def add_stereo(t0: float, samples, gl=1.0, gr=1.0):
    i0 = int(t0 * SR)
    for k, s in enumerate(samples):
        i = i0 + k
        if 0 <= i < N:
            buf_l[i] += s * gl
            buf_r[i] += s * gr


def kick(t0: float, amp=0.42, punch=1.0):
    dur = 0.28
    n = int(dur * SR)
    ph = 0.0
    out = []
    for k in range(n):
        t = k / SR
        freq = 48.0 + 135.0 * math.exp(-t * 32.0 * punch)
        ph += math.tau * freq / SR
        env = min(1.0, t / 0.0025) * math.exp(-t * 11.5)
        click = (random.random() * 2.0 - 1.0) * math.exp(-t * 320.0) * 0.22
        out.append((math.sin(ph) + click) * env * amp)
    add_stereo(t0, out, 0.707, 0.707)


def clap(t0: float, amp=0.22):
    dur = 0.16
    n = int(dur * SR)
    hp_prev = 0.0
    x_prev = 0.0
    out_l, out_r = [], []
    for k in range(n):
        t = k / SR
        # Triple micro-burst for snappy modern handclap!
        burst = math.exp(-t * 28.0) + 0.55 * math.exp(-max(0.0, t - 0.011) * 42.0) * (t >= 0.011)
        x = random.random() * 2.0 - 1.0
        hp = 0.82 * (hp_prev + x - x_prev)
        hp_prev, x_prev = hp, x
        out_l.append(hp * burst * amp * 0.92)
        out_r.append(hp * burst * amp * 1.02)
    i0 = int(t0 * SR)
    for k in range(n):
        if 0 <= i0 + k < N:
            buf_l[i0 + k] += out_l[k]
            buf_r[i0 + k] += out_r[k]


def hat(t0: float, open_hat=False, amp=0.10, pan=0.5):
    dur = 0.15 if open_hat else 0.042
    n = int(dur * SR)
    gl = math.cos(pan * math.pi * 0.5)
    gr = math.sin(pan * math.pi * 0.5)
    decay = 24.0 if open_hat else 95.0
    hp_prev = 0.0
    x_prev = 0.0
    out = []
    for k in range(n):
        t = k / SR
        x = random.random() * 2.0 - 1.0
        hp = 0.88 * (hp_prev + x - x_prev)
        hp_prev, x_prev = hp, x
        out.append(hp * math.exp(-t * decay) * amp)
    add_stereo(t0, out, gl, gr)


def bass_note(t0: float, freq: float, dur=0.22, amp=0.24):
    n = int(dur * SR)
    lp = 0.0
    out = []
    for k in range(n):
        t = k / SR
        # Bright bouncy saw-like harmonic blend with snappy filter envelope!
        saw = (
            math.sin(math.tau * freq * t)
            + 0.45 * math.sin(math.tau * freq * 2 * t)
            + 0.25 * math.sin(math.tau * freq * 3 * t)
            + 0.12 * math.sin(math.tau * freq * 4 * t)
        )
        cutoff = 0.08 + 0.38 * math.exp(-t * 14.0)
        lp = lp + cutoff * (saw - lp)
        env = min(1.0, t / 0.004) * math.exp(-t * 7.2)
        out.append(lp * env * amp)
    add_stereo(t0, out, 0.707, 0.707)


def synth_stab(t0: float, freqs, dur=0.32, amp=0.11):
    for i, f in enumerate(freqs):
        pan = 0.28 + 0.44 * (i / max(1, len(freqs) - 1))
        gl = math.cos(pan * math.pi * 0.5)
        gr = math.sin(pan * math.pi * 0.5)
        n = int(dur * SR)
        out = []
        for k in range(n):
            t = k / SR
            env = min(1.0, t / 0.006) * math.exp(-t * 6.5)
            s = 0.72 * math.sin(math.tau * f * t) + 0.20 * math.sin(math.tau * f * 2 * t) * math.exp(-t * 9.0) + 0.08 * math.sin(math.tau * f * 3 * t) * math.exp(-t * 14.0)
            out.append(s * env * amp)
        add_stereo(t0, out, gl, gr)


def key_tick(t0: float, pitch=1.0, pan=0.5, amp=0.095):
    dur = 0.028
    n = int(dur * SR)
    gl = math.cos(pan * math.pi * 0.5)
    gr = math.sin(pan * math.pi * 0.5)
    f = 2200.0 * pitch
    out = []
    for k in range(n):
        t = k / SR
        env = math.exp(-t * 210.0)
        noise = (random.random() * 2.0 - 1.0) * math.exp(-t * 280.0) * 0.5
        out.append((math.sin(math.tau * f * t) * 0.5 + noise) * env * amp)
    add_stereo(t0, out, gl, gr)


def riser(t0: float, dur: float, amp=0.17):
    n = int(dur * SR)
    lp = 0.0
    ph = 0.0
    out_l, out_r = [], []
    for k in range(n):
        u = k / max(1, n - 1)
        env = (u ** 1.8) * (1.0 if u < 0.96 else max(0.0, (1.0 - u) / 0.04))
        freq = 220.0 * (2.0 ** (u * 2.0))  # 2-octave rising tension!
        ph += math.tau * freq / SR
        x = random.random() * 2.0 - 1.0
        lp = lp + (0.03 + 0.34 * u) * (x - lp)
        tone = math.sin(ph) * 0.38
        sig = (lp * 0.8 + tone) * env * amp
        out_l.append(sig * (0.8 + 0.2 * u))
        out_r.append(sig * (1.0 - 0.15 * u))
    i0 = int(t0 * SR)
    for k in range(n):
        if 0 <= i0 + k < N:
            buf_l[i0 + k] += out_l[k]
            buf_r[i0 + k] += out_r[k]


def whoosh(t0: float, dur=0.28, amp=0.15, upward=True):
    n = int(dur * SR)
    lp = 0.0
    out_l, out_r = [], []
    for k in range(n):
        u = k / max(1, n - 1)
        env = math.sin(math.pi * u) ** 1.4
        alpha = (0.02 + 0.28 * (u ** 1.5)) if upward else (0.30 - 0.26 * u)
        lp = lp + alpha * ((random.random() * 2.0 - 1.0) - lp)
        out_l.append(lp * env * amp * (0.8 + 0.2 * (1.0 - u)))
        out_r.append(lp * env * amp * (0.8 + 0.2 * u))
    i0 = int(t0 * SR)
    for k in range(n):
        if 0 <= i0 + k < N:
            buf_l[i0 + k] += out_l[k]
            buf_r[i0 + k] += out_r[k]


def chime(t0: float, freq: float, dur=0.45, amp=0.16, pan=0.5):
    n = int(dur * SR)
    gl = math.cos(pan * math.pi * 0.5)
    gr = math.sin(pan * math.pi * 0.5)
    out = []
    for k in range(n):
        t = k / SR
        env = min(1.0, t / 0.003) * math.exp(-t * 6.8)
        out.append((0.72 * math.sin(math.tau * freq * t) + 0.28 * math.sin(math.tau * freq * 2 * t) * math.exp(-t * 10)) * env * amp)
    add_stereo(t0, out, gl, gr)


random.seed(99)

# === 1. DRIVING 120 BPM GROOVE (44 beats = 22.0s) ===
# Bassline progression (F minor/major hybrid upbeat Apple tech groove):
# F2=87.31, G2=98.00, Bb1=58.27, C2=65.41, D2=73.42, F1=43.65, A1=55.00
bar_roots = [
    87.31,  # Bar 1 (0..2s)   - Hook punch!
    87.31,  # Bar 2 (2..4s)   - Studio typing groove
    73.42,  # Bar 3 (4..6s)   - Typing -> Send -> Think start
    58.27,  # Bar 4 (6..8s)   - Thinking tension rising!
    65.41,  # Bar 5 (8..10s)  - 8.5s DROP! Live Hydration Ring!
    87.31,  # Bar 6 (10..12s) - AI 5-beat blitz (10.5..13.0)
    73.42,  # Bar 7 (12..14s) - 142 Templates race!
    58.27,  # Bar 8 (14..16s) - Template zooms -> S/M/L
    65.41,  # Bar 9 (16..18s) - M -> L -> Dark flip!
    87.31,  # Bar 10 (18..20s)- Home Screen snap + +1 payoff!
    87.31,  # Bar 11 (20..22s)- End card resolve boom!
]

for beat_i in range(44):
    t = beat_i * BEAT
    bar = beat_i // 4
    in_bar = beat_i % 4
    root = bar_roots[bar]

    # Brief tension break on beat 16 (t=8.0s, right before the 8.5s DROP!)
    is_pre_drop = (beat_i == 16)
    is_end_tail = (beat_i >= 41)

    if not is_pre_drop and not is_end_tail:
        kick(t, amp=0.45 if beat_i >= 17 or beat_i < 4 else 0.36)
    if in_bar in (1, 3) and not is_pre_drop and not is_end_tail and beat_i >= 2:
        clap(t, amp=0.22 if beat_i >= 17 else 0.16)

    # Running 16th-note shakers / hats (pure forward momentum!)
    if not is_end_tail and not is_pre_drop:
        hat(t + 0.125, open_hat=False, amp=0.055, pan=0.38)
        hat(t + 0.250, open_hat=True, amp=0.095 if beat_i >= 17 else 0.068, pan=0.62)
        hat(t + 0.375, open_hat=False, amp=0.065, pan=0.34)

    # Running octave bassline on 8th notes!
    if not is_pre_drop and not is_end_tail and beat_i >= 1:
        bass_note(t, root * 0.5, dur=0.19, amp=0.22 if beat_i >= 17 else 0.17)
        bass_note(t + 0.25, root, dur=0.18, amp=0.20 if beat_i >= 17 else 0.15)

# Big upbeat synth chord stabs on key moments!
synth_stab(0.0, [349.23, 440.00, 523.25, 659.25], dur=0.45, amp=0.11)
synth_stab(1.5, [392.00, 523.25, 659.25], dur=0.28, amp=0.10)  # whip into Studio!

# === 2. SYNCED KINETIC UI FOLEY ===
whoosh(0.95, dur=0.30, amp=0.15, upward=True)  # whip to Studio
whoosh(1.92, dur=0.26, amp=0.16, upward=True)  # zoom into dock!

# Fast crisp typing ticks INSIDE the real dock (2.50s .. 4.95s = f75..f148!)
prompt = "Daily hydration ring with +1 and Undo"
for i, ch in enumerate(prompt):
    if ch == " ":
        continue
    t = 2.50 + (i / len(prompt)) * 2.40
    key_tick(t, pitch=0.92 + random.random() * 0.24, pan=0.30 + (i / len(prompt)) * 0.40, amp=0.105)

# Send button tap pop at EXACT 5.0s (f150, beat 11!)
chime(5.00, 659.25, dur=0.20, amp=0.18, pan=0.68)
whoosh(5.12, dur=0.28, amp=0.15, upward=True)

# AI Thinking 3-step checklist! (beats 12, 14, 16 = 5.5s, 6.5s, 7.5s!)
chime(5.50, 523.25, dur=0.32, amp=0.14, pan=0.45)  # step 0 start
chime(6.50, 659.25, dur=0.35, amp=0.17, pan=0.50)  # ✓ Understanding -> Designing
chime(7.50, 783.99, dur=0.35, amp=0.18, pan=0.55)  # ✓ Designing -> Finishing
# Rising tension sweep straight into 8.5s DROP!
riser(5.60, dur=2.85, amp=0.22)

# === 8.50s (f255) THE DROP: Real Completed Studio + Live Hydration Ring! ===
kick(8.50, amp=0.56, punch=1.2)
synth_stab(8.50, [261.63, 349.23, 440.00, 523.25, 659.25, 783.99], dur=0.85, amp=0.125)
chime(9.50, 880.00, dur=0.42, amp=0.15, pan=0.52)

# === 10.5..13.0s (beats 22..26): 5 AI ENGINES (1 BEAT EACH!) ===
ai_notes = [523.25, 587.33, 659.25, 783.99, 880.00]
for idx, f in enumerate(ai_notes):
    t = 10.50 + idx * 0.50
    synth_stab(t, [f * 0.5, f, f * 1.5 if idx == 4 else f * 1.25], dur=0.26, amp=0.115)
    chime(t, f, dur=0.28, amp=0.14, pan=0.30 + idx * 0.10)

# === 13.0..15.5s: 142 Templates Running Pan + 3 Beat Zooms ===
whoosh(12.92, dur=0.28, amp=0.16, upward=True)
for t, f in [(14.0, 523.25), (14.5, 659.25), (15.0, 783.99)]:
    whoosh(t - 0.10, dur=0.18, amp=0.11, upward=True)
    chime(t, f, dur=0.22, amp=0.13, pan=0.4 + (t - 14.0) * 0.2)

# === 15.5..18.0s: S -> M -> L -> DARK Flip ===
chime(15.50, 440.00, dur=0.24, amp=0.14, pan=0.38)
chime(16.00, 523.25, dur=0.24, amp=0.15, pan=0.50)
chime(16.50, 659.25, dur=0.28, amp=0.16, pan=0.62)
whoosh(16.92, dur=0.26, amp=0.16, upward=False)
synth_stab(17.00, [293.66, 440.00, 587.33, 659.25], dur=0.55, amp=0.12)

# === 18.0..20.0s: Home Screen Snap + Live +1 Drop! ===
whoosh(17.92, dur=0.24, amp=0.15, upward=False)
kick(18.50, amp=0.52, punch=1.2)
chime(18.50, 349.23, dur=0.22, amp=0.16, pan=0.50)  # magnetic snap!
# 19.00s (f570): +1 TAP -> 5/8 -> 6/8!
key_tick(19.00, pitch=1.45, pan=0.62, amp=0.14)
chime(19.00, 783.99, dur=0.45, amp=0.18, pan=0.58)
chime(19.12, 1046.50, dur=0.65, amp=0.16, pan=0.50)

# === 20.00s (f600): End Card Hit + Clean Fade ===
kick(20.00, amp=0.58, punch=1.1)
synth_stab(20.00, [174.61, 261.63, 349.23, 440.00, 523.25, 659.25], dur=1.9, amp=0.115)
chime(20.06, 1046.50, dur=1.7, amp=0.09, pan=0.5)

fade_n = int(0.85 * SR)
peak = 0.0
for i in range(N):
    if i > N - fade_n:
        f = max(0.0, (N - i) / fade_n) ** 1.8
        buf_l[i] *= f
        buf_r[i] *= f
    buf_l[i] = math.tanh(buf_l[i] * 2.2) * 0.92
    buf_r[i] = math.tanh(buf_r[i] * 2.2) * 0.92
    peak = max(peak, abs(buf_l[i]), abs(buf_r[i]))

out_path = "/Users/prasad/Documents/Projects/AIWidgetMaker/promo/assets/beat_soundtrack.wav"
with wave.open(out_path, "wb") as wf:
    wf.setnchannels(2)
    wf.setsampwidth(2)
    wf.setframerate(SR)
    data = bytearray()
    for i in range(N):
        data.extend(struct.pack("<hh", max(-32767, min(32767, int(buf_l[i] * 32767))), max(-32767, min(32767, int(buf_r[i] * 32767)))))
    wf.writeframes(data)

print(f"Wrote {out_path} ({DUR}s @ {BPM} BPM, peak={peak:.3f}, size={os.path.getsize(out_path)//1024}KB)")
