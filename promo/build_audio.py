#!/usr/bin/env python3
"""Synthesizes a 24.5s 48kHz stereo Apple-keynote ambient score + synced UI foley."""
import math
import os
import random
import struct
import wave

SR = 48000
DUR = 24.5
N = int(SR * DUR)

buf_l = [0.0] * N
buf_r = [0.0] * N


def add_stereo(t_start: float, samples, gain_l=1.0, gain_r=1.0):
    i0 = int(t_start * SR)
    for k, s in enumerate(samples):
        i = i0 + k
        if 0 <= i < N:
            buf_l[i] += s * gain_l
            buf_r[i] += s * gain_r


def synth_pad_chord(t0: float, dur: float, freqs, amp=0.06, attack=0.6, release=1.1):
    n = int(dur * SR)
    for fi, f in enumerate(freqs):
        pan = 0.35 + 0.3 * (fi / max(1, len(freqs) - 1))
        gl = math.cos(pan * math.pi * 0.5)
        gr = math.sin(pan * math.pi * 0.5)
        det = 0.0022 * ((fi % 2) * 2 - 1)
        ph1 = random.random() * math.tau
        ph2 = random.random() * math.tau
        w1 = math.tau * f / SR
        w2 = math.tau * (f * (1.0 + det)) / SR
        samples = []
        for k in range(n):
            t = k / SR
            env = 1.0
            if t < attack:
                env = 0.5 - 0.5 * math.cos(math.pi * t / attack)
            elif t > dur - release:
                env = max(0.0, 0.5 + 0.5 * math.cos(math.pi * (t - (dur - release)) / release))
            # Soft Rhodes-like harmonic spectrum
            s = (
                0.70 * math.sin(ph1 + k * w1)
                + 0.22 * math.sin(ph2 + k * w2)
                + 0.08 * math.sin(2.0 * (ph1 + k * w1))
            )
            samples.append(s * env * amp)
        add_stereo(t0, samples, gl, gr)


def synth_pluck(t0: float, freq: float, dur=0.75, amp=0.14, pan=0.5):
    n = int(dur * SR)
    gl = math.cos(pan * math.pi * 0.5)
    gr = math.sin(pan * math.pi * 0.5)
    samples = []
    for k in range(n):
        t = k / SR
        env = min(1.0, t / 0.004) * math.exp(-t * 5.2)
        s = (
            0.68 * math.sin(math.tau * freq * t)
            + 0.24 * math.sin(math.tau * freq * 2.0 * t) * math.exp(-t * 9.0)
            + 0.08 * math.sin(math.tau * freq * 3.0 * t) * math.exp(-t * 14.0)
        )
        samples.append(s * env * amp)
    add_stereo(t0, samples, gl, gr)


def synth_key_tick(t0: float, pitch=1.0, pan=0.5, amp=0.065):
    dur = 0.032
    n = int(dur * SR)
    gl = math.cos(pan * math.pi * 0.5)
    gr = math.sin(pan * math.pi * 0.5)
    samples = []
    f = 1900.0 * pitch
    for k in range(n):
        t = k / SR
        env = math.exp(-t * 190.0)
        noise = (random.random() * 2.0 - 1.0) * math.exp(-t * 280.0) * 0.45
        tone = math.sin(math.tau * f * t) * 0.55
        samples.append((tone + noise) * env * amp)
    add_stereo(t0, samples, gl, gr)


def synth_sub_pulse(t0: float, freq=62.0, dur=0.45, amp=0.18):
    n = int(dur * SR)
    samples = []
    ph = 0.0
    for k in range(n):
        t = k / SR
        cf = freq * (1.0 + 0.65 * math.exp(-t * 22.0))
        ph += math.tau * cf / SR
        env = min(1.0, t / 0.008) * math.exp(-t * 7.2)
        samples.append(math.sin(ph) * env * amp)
    add_stereo(t0, samples, 0.707, 0.707)


def synth_whoosh(t0: float, dur=0.55, amp=0.09, upward=True):
    n = int(dur * SR)
    lp = 0.0
    samples_l = []
    samples_r = []
    for k in range(n):
        u = k / max(1, n - 1)
        env = math.sin(math.pi * u) ** 1.6
        alpha = (0.015 + 0.22 * (u ** 1.8)) if upward else (0.24 - 0.21 * (u ** 1.2))
        noise = random.random() * 2.0 - 1.0
        lp = lp + alpha * (noise - lp)
        samples_l.append(lp * env * amp * (0.85 + 0.15 * (1.0 - u)))
        samples_r.append(lp * env * amp * (0.85 + 0.15 * u))
    i0 = int(t0 * SR)
    for k in range(n):
        if 0 <= i0 + k < N:
            buf_l[i0 + k] += samples_l[k]
            buf_r[i0 + k] += samples_r[k]


def synth_snap_thunk(t0: float, amp=0.22):
    synth_sub_pulse(t0, freq=88.0, dur=0.28, amp=amp)
    synth_pluck(t0, freq=349.23, dur=0.18, amp=amp * 0.45, pan=0.5)


def synth_shimmer(t0: float, freqs, dur=1.4, amp=0.065):
    for i, f in enumerate(freqs):
        synth_pluck(t0 + i * 0.045, f, dur=dur, amp=amp, pan=0.28 + 0.44 * (i / max(1, len(freqs) - 1)))


random.seed(42)

# --- 1. Ambient keynote chord progression (Fmaj9 -> Dm9 -> Bbmaj7 -> Csus4 -> Fmaj9) ---
# F3=174.61, A3=220, C4=261.63, E4=329.63, G4=392
synth_pad_chord(0.0, 5.8, [174.61, 220.00, 261.63, 329.63], amp=0.055, attack=0.75, release=1.2)
synth_pad_chord(5.2, 5.6, [146.83, 220.00, 261.63, 329.63, 392.00], amp=0.058, attack=0.6, release=1.2)
synth_pad_chord(10.2, 4.4, [116.54, 174.61, 220.00, 261.63, 349.23], amp=0.062, attack=0.5, release=1.0)
synth_pad_chord(14.0, 4.4, [130.81, 174.61, 196.00, 261.63, 392.00], amp=0.062, attack=0.45, release=1.1)
synth_pad_chord(18.0, 6.5, [174.61, 220.00, 261.63, 329.63, 392.00], amp=0.068, attack=0.55, release=2.2)

# Gentle pulse bass rhythm across Act II (momentum!)
for t in [7.5, 8.1, 8.7, 9.3, 9.9, 10.5, 11.1, 11.7, 12.3, 12.9, 13.5, 14.1, 14.7, 15.3, 15.9, 16.5, 17.1]:
    synth_sub_pulse(t, freq=58.27 if t < 13.8 else 65.41, dur=0.34, amp=0.075)

# --- 2. Synced Act I foley ---
synth_sub_pulse(0.35, freq=56.0, dur=0.5, amp=0.14)
synth_sub_pulse(1.15, freq=56.0, dur=0.5, amp=0.14)
synth_whoosh(1.85, dur=0.65, amp=0.11, upward=True)

# Typing ticks synced to "Daily hydration ring with +1 and Undo" (37 chars across 2.55s..4.95s)
prompt_text = "Daily hydration ring with +1 and Undo"
for idx, ch in enumerate(prompt_text):
    if ch == " ":
        continue
    t = 2.55 + (idx / len(prompt_text)) * 2.35
    synth_key_tick(t, pitch=0.92 + random.random() * 0.18, pan=0.35 + (idx / len(prompt_text)) * 0.30, amp=0.068)

# Send button pop + bloom chord
synth_pluck(5.12, 523.25, dur=0.22, amp=0.13, pan=0.55)
synth_whoosh(5.22, dur=0.45, amp=0.10, upward=True)
synth_shimmer(5.45, [349.23, 440.00, 523.25, 659.25, 783.99], dur=1.6, amp=0.085)

# --- 3. Synced Act II foley ---
# 5-beat AI Provider pulse: In-App AI, ChatGPT, Claude, Gemini, Your Key
ai_beats = [7.60, 8.18, 8.76, 9.34, 9.92]
ai_notes = [523.25, 587.33, 659.25, 783.99, 880.00]
for i, (t, f) in enumerate(zip(ai_beats, ai_notes)):
    synth_pluck(t, f, dur=0.55, amp=0.125, pan=0.30 + i * 0.10)

# Bento Gallery cascade sweep
synth_whoosh(10.55, dur=0.60, amp=0.105, upward=True)
for i, f in enumerate([392.0, 440.0, 523.25, 587.33, 659.25, 783.99]):
    synth_pluck(10.90 + i * 0.18, f, dur=0.42, amp=0.055, pan=0.2 + (i % 3) * 0.3)

# Customize S -> M -> L spring ticks & Light -> Dark flip
synth_pluck(14.15, 440.00, dur=0.28, amp=0.11, pan=0.42)
synth_pluck(15.05, 523.25, dur=0.28, amp=0.12, pan=0.50)
synth_pluck(15.95, 659.25, dur=0.32, amp=0.13, pan=0.58)
synth_whoosh(16.55, dur=0.48, amp=0.095, upward=False)
synth_shimmer(16.68, [293.66, 440.00, 587.33], dur=0.9, amp=0.06)

# --- 4. Synced Act III payoff ---
synth_whoosh(17.90, dur=0.50, amp=0.09, upward=False)
synth_snap_thunk(18.45, amp=0.21)

# +1 tap ripple -> 5/8 to 6/8!
synth_key_tick(19.65, pitch=1.35, pan=0.62, amp=0.11)
synth_pluck(19.68, 659.25, dur=0.65, amp=0.15, pan=0.56)
synth_pluck(19.82, 880.00, dur=0.95, amp=0.145, pan=0.50)
synth_shimmer(19.90, [523.25, 659.25, 783.99, 1046.50], dur=1.4, amp=0.065)

# End card bloom + resolution
synth_whoosh(21.10, dur=0.55, amp=0.075, upward=True)
synth_shimmer(21.35, [349.23, 523.25, 659.25, 783.99, 1046.50], dur=2.6, amp=0.075)

# Soft master fade-out + tanh soft limiter
fade_out_samples = int(1.6 * SR)
peak = 0.0
for i in range(N):
    if i > N - fade_out_samples:
        fade = max(0.0, (N - i) / fade_out_samples)
        fade = fade * fade
        buf_l[i] *= fade
        buf_r[i] *= fade
    buf_l[i] = math.tanh(buf_l[i] * 3.6) * 0.90
    buf_r[i] = math.tanh(buf_r[i] * 3.6) * 0.90
    peak = max(peak, abs(buf_l[i]), abs(buf_r[i]))

out_path = "/Users/prasad/Documents/Projects/AIWidgetMaker/promo/assets/soundtrack.wav"
os.makedirs(os.path.dirname(out_path), exist_ok=True)
with wave.open(out_path, "wb") as wf:
    wf.setnchannels(2)
    wf.setsampwidth(2)
    wf.setframerate(SR)
    frames = bytearray()
    for i in range(N):
        l = max(-32767, min(32767, int(buf_l[i] * 32767)))
        r = max(-32767, min(32767, int(buf_r[i] * 32767)))
        frames.extend(struct.pack("<hh", l, r))
    wf.writeframes(frames)

print(f"Wrote {out_path} ({DUR}s, peak={peak:.3f}, size={os.path.getsize(out_path)//1024}KB)")
