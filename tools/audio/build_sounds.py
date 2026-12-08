"""Lanternfall sound pack: every sound effect, ambience loop and music bed, synthesised from scratch (no samples,
no third-party audio), so it is original and free to use.

  pip install numpy
  python3 tools/audio/build_sounds.py            # build everything
  python3 tools/audio/build_sounds.py --wav      # also write each sound to assets/audio/wav/ to listen to

Writes
  assets/audio/Lanternfall_Audio.ogg       ONE file holding every sound back to back (an "audio atlas").
                                           Upload it once to Roblox and paste its id in src/shared/Config/Audio.luau.
  src/shared/Config/AudioAtlas.luau        where each sound starts and how long it is (generated, don't edit).

The game plays each sound with Sound.PlaybackRegion / LoopRegion, so one upload covers the whole game
(Roblox limits how many audio files an account may upload per month).
"""
import os
import subprocess
import sys
import wave

import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SR = 44100
GAP = 0.35  # seconds of silence between atlas entries, so regions never bleed into each other
rng = np.random.default_rng(7)


# ---------------------------------------------------------------- DSP helpers
def t_axis(dur):
    return np.arange(int(dur * SR)) / SR


def noise(dur):
    return rng.standard_normal(int(dur * SR))


def brown(dur):
    x = np.cumsum(noise(dur))
    x -= np.convolve(x, np.ones(2000) / 2000, mode="same")  # remove drift
    return x / (np.abs(x).max() + 1e-9)


def band(x, lo, hi):
    """Brick-wall-ish band filter in the frequency domain with soft edges."""
    n = len(x)
    f = np.fft.rfftfreq(n, 1 / SR)
    X = np.fft.rfft(x)
    m = np.ones_like(f)
    if lo:
        m *= 1 / (1 + (lo / np.maximum(f, 1)) ** 4)
    if hi:
        m *= 1 / (1 + (f / hi) ** 4)
    return np.fft.irfft(X * m, n)


def lowpass(x, hi):
    return band(x, None, hi)


def highpass(x, lo):
    return band(x, lo, None)


def sweep(x, f0, f1, width=1.0, curve=1.0):
    """Time-varying band-pass: centre moves from f0 to f1 (log), bandwidth = width octaves. Overlap-add."""
    n = len(x)
    hop = 512
    win = np.hanning(hop * 2)
    out = np.zeros(n + hop * 2)
    norm = np.zeros(n + hop * 2)
    xp = np.concatenate([x, np.zeros(hop * 2)])
    for start in range(0, n, hop):
        a = (start / max(n - 1, 1)) ** curve
        fc = f0 * (f1 / f0) ** a
        seg = xp[start:start + hop * 2] * win
        y = band(seg, fc / 2 ** (width / 2), fc * 2 ** (width / 2))
        out[start:start + hop * 2] += y * win
        norm[start:start + hop * 2] += win ** 2
    return (out / np.maximum(norm, 1e-3))[:n]


def env(dur, attack=0.005, decay=None, hold=0.0, curve=4.0):
    """Attack-hold-exponential decay envelope across the whole duration."""
    t = t_axis(dur)
    e = np.ones_like(t)
    a = max(attack, 1e-4)
    e[t < a] = t[t < a] / a
    rest = t >= a + hold
    d = decay or (dur - a - hold)
    e[rest] = np.exp(-curve * (t[rest] - a - hold) / max(d, 1e-4))
    fade = int(0.004 * SR)
    e[-fade:] *= np.linspace(1, 0, fade)
    return e


def swell(dur, peak=0.5, sharp=2.0):
    """Rise to a peak at `peak` (fraction) then fall: a whoosh shape."""
    t = np.linspace(0, 1, int(dur * SR))
    e = np.where(t < peak, (t / peak) ** sharp, ((1 - t) / (1 - peak)) ** (sharp * 0.8))
    return e


def sine(freq, dur, phase=0.0):
    """freq may be a number or an array (instantaneous frequency)."""
    n = int(dur * SR)
    f = np.full(n, freq, float) if np.isscalar(freq) else np.asarray(freq, float)[:n]
    return np.sin(2 * np.pi * np.cumsum(f) / SR + phase)


def saw(freq, dur):
    n = int(dur * SR)
    f = np.full(n, freq, float) if np.isscalar(freq) else np.asarray(freq, float)[:n]
    ph = np.cumsum(f) / SR
    return 2 * (ph % 1.0) - 1


def glide(f0, f1, dur, curve=1.0):
    a = np.linspace(0, 1, int(dur * SR)) ** curve
    return f0 * (f1 / f0) ** a


def thump(f0, f1, dur, decay=None):
    return sine(glide(f0, f1, dur, 0.5), dur) * env(dur, 0.002, decay or dur * 0.6)


def ring(freqs, dur, decays, amps=None):
    out = np.zeros(int(dur * SR))
    t = t_axis(dur)
    amps = amps or [1.0] * len(freqs)
    for f, d, a in zip(freqs, decays, amps):
        out += a * np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t / d)
    return out * env(dur, 0.001, dur, curve=0.0001)


def pluck(freq, dur, damp=0.996):
    """Karplus-Strong plucked string."""
    n = int(dur * SR)
    period = int(SR / freq)
    buf = rng.uniform(-1, 1, period)
    out = np.zeros(n)
    for i in range(n):
        out[i] = buf[i % period]
        buf[i % period] = damp * 0.5 * (buf[i % period] + buf[(i + 1) % period])
    return out


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[:len(p)] += p
    return out


def place(dur, items):
    """items: [(time, signal, gain)] -> one signal of `dur` seconds."""
    out = np.zeros(int(dur * SR))
    for t0, sig, g in items:
        i = max(0, int(t0 * SR))
        if i >= len(out):
            continue
        seg = sig[: len(out) - i]
        out[i:i + len(seg)] += seg * g
    return out


def norm(x, peak=0.9):
    m = np.abs(x).max()
    return x * (peak / m) if m > 0 else x


def loopify(x, xfade=1.0):
    """Make a seamless loop: crossfade the tail into the head."""
    n = int(xfade * SR)
    head, body, tail = x[:n], x[n:-n] if n else x, x[-n:]
    w = np.linspace(0, 1, n)
    joined = tail * (1 - w) + head * w
    return np.concatenate([body, joined]) if n else x


def crackle(dur, rate=30, lo=1500, hi=7000):
    out = np.zeros(int(dur * SR))
    count = int(dur * rate)
    for _ in range(count):
        i = rng.integers(0, len(out) - 400)
        ln = rng.integers(40, 300)
        out[i:i + ln] += rng.standard_normal(ln) * np.exp(-np.arange(ln) / (ln / 5)) * rng.uniform(0.2, 1)
    return band(out, lo, hi)


# ---------------------------------------------------------------- sound recipes
def whoosh(dur, f0, f1, width=1.2, peak=0.55):
    return sweep(noise(dur), f0, f1, width) * swell(dur, peak)


def s_swing_light():
    return whoosh(0.3, 500, 2600, 1.0, 0.45)


def s_swing_heavy():
    return mix(whoosh(0.55, 220, 1300, 1.3, 0.6), 0.5 * lowpass(noise(0.55), 200) * swell(0.55, 0.6))


def s_hit():
    d = 0.28
    return mix(thump(110, 50, d, 0.12), 0.5 * band(noise(d), 800, 4000) * env(d, 0.001, 0.03),
               0.35 * band(noise(d), 200, 900) * env(d, 0.002, 0.08))


def s_hit_heavy():
    d = 0.5
    return mix(thump(85, 35, d, 0.22), 0.6 * band(noise(d), 250, 1200) * env(d, 0.002, 0.14),
               0.4 * band(noise(d), 1500, 6000) * env(d, 0.001, 0.04))


def s_hit_crit():
    d = 0.7
    return mix(s_hit(), 0.35 * ring([1240, 1867, 2650, 3410], d, [0.25, 0.18, 0.12, 0.08]))


def s_block():
    d = 0.35
    return mix(0.7 * thump(240, 200, d, 0.05), 0.5 * band(noise(d), 500, 2500) * env(d, 0.001, 0.04),
               0.3 * ring([980, 1430, 2210], d, [0.08, 0.06, 0.05]))


def s_parry():
    d = 1.1
    clang = ring([523, 1187, 1763, 2593, 3524, 4410], d, [0.6, 0.45, 0.35, 0.25, 0.18, 0.12], [1, 0.8, 0.7, 0.5, 0.35, 0.25])
    shing = highpass(noise(d), 3000) * env(d, 0.001, 0.12)
    return mix(clang, 0.5 * shing, 0.4 * thump(200, 120, d, 0.05))


def s_guard_break():
    d = 0.7
    return mix(0.7 * highpass(noise(d), 1500) * env(d, 0.001, 0.05), 0.5 * sine(glide(420, 110, d), d) * env(d, 0.002, 0.3),
               0.6 * thump(70, 40, d, 0.25))


def s_dodge():
    return 0.8 * whoosh(0.32, 300, 1000, 1.5, 0.35)


def s_perfect_dodge():
    d = 0.9
    w = whoosh(d, 400, 3000, 1.0, 0.25)
    t = t_axis(d)
    shimmer = sum(np.sin(2 * np.pi * f * t) for f in (2093, 2637, 3136)) * (0.5 + 0.5 * np.sin(2 * np.pi * 14 * t))
    return mix(0.6 * w, 0.25 * shimmer * env(d, 0.08, 0.6, curve=3))


def s_hurt():
    d = 0.3
    return mix(thump(130, 60, d, 0.1), 0.4 * band(noise(d), 300, 1500) * env(d, 0.002, 0.06))


def s_bow_draw():
    d = 0.6
    out = np.zeros(int(d * SR))
    tt = 0.0
    while tt < d - 0.02:
        i = int(tt * SR)
        click = band(noise(0.01), 700, 2500) * env(0.01, 0.0005, 0.004)
        out[i:i + len(click)] += click * rng.uniform(0.3, 1)
        tt += 0.035 - 0.025 * (tt / d)
    return out * np.linspace(0.4, 1, len(out))


def s_bow_release():
    d = 0.45
    return mix(0.8 * pluck(98, d, 0.993) * env(d, 0.001, 0.15), 0.4 * whoosh(d, 800, 3000, 1.0, 0.2))


def s_arrow_hit():
    d = 0.22
    return mix(thump(240, 150, d, 0.04), 0.5 * band(noise(d), 1000, 5000) * env(d, 0.0005, 0.015))


def s_grab():
    d = 0.3
    return place(d, [(0, band(noise(0.08), 500, 1800) * env(0.08, 0.002, 0.03), 1), (0.07, thump(160, 90, 0.2, 0.06), 0.7)])


def s_slam():
    d = 0.9
    debris = place(d, [(0.05 + rng.uniform(0, 0.4), band(noise(0.03), 1500, 6000) * env(0.03, 0.0005, 0.01), rng.uniform(0.1, 0.4)) for _ in range(14)])
    return mix(thump(60, 28, d, 0.35), 0.6 * lowpass(noise(d), 400) * env(d, 0.003, 0.25), debris)


def s_throw():
    return mix(whoosh(0.5, 180, 900, 1.4, 0.5), 0.3 * lowpass(noise(0.5), 300) * swell(0.5, 0.5))


def s_finisher():
    d = 1.4
    boom = mix(thump(55, 25, d, 0.6), 0.6 * lowpass(noise(d), 300) * env(d, 0.003, 0.5))
    return mix(boom, s_hit_heavy(), 0.25 * ring([311, 622, 933, 1244], d, [0.9, 0.6, 0.45, 0.3]))


def s_ignite():
    d = 0.9
    return mix(sweep(noise(d), 300, 2500, 1.8) * swell(d, 0.3), 0.6 * crackle(d, 40) * env(d, 0.05, 0.5))


def s_skyfall():
    d = 2.0
    debris = place(d, [(0.05 + rng.uniform(0, 0.9), band(noise(0.04), 1200, 6000) * env(0.04, 0.0005, 0.012), rng.uniform(0.1, 0.35)) for _ in range(28)])
    return mix(thump(48, 20, d, 0.8), 0.8 * lowpass(brown(d), 250) * env(d, 0.01, 0.9), 0.5 * highpass(noise(d), 2000) * env(d, 0.001, 0.08), debris)


def s_last_stand():
    d = 1.6
    beat = thump(70, 45, 0.25, 0.08)
    hb = place(d, [(0.0, beat, 1), (0.22, beat, 0.7), (0.8, beat, 1), (1.02, beat, 0.7)])
    drone = 0.25 * sine(55, d) * swell(d, 0.5, 1.0)
    return mix(hb, drone)


def s_telegraph():
    d = 0.5
    scrape = sweep(noise(d), 2500, 6000, 0.6) * swell(d, 0.8, 1.5)
    return mix(0.6 * scrape, 0.3 * ring([1760, 2349], d, [0.15, 0.12]) * swell(d, 0.85, 3))


def s_telegraph_danger():
    d = 0.8
    f = 110 * (1 + 0.01 * np.sin(2 * np.pi * 5 * t_axis(d)))
    horn = lowpass(saw(f, d) + saw(f * 1.06, d) + 0.5 * saw(f * 1.5, d), 900)
    return horn * env(d, 0.06, 0.5, hold=0.2, curve=3)


def s_enemy_death():
    d = 0.8
    return mix(thump(90, 40, d, 0.2), 0.5 * band(noise(d), 2000, 8000) * env(d, 0.05, 0.5, curve=3))


def s_stagger():
    d = 0.35
    return mix(s_hit() * 0.7, 0.3 * sine(glide(300, 180, d), d) * env(d, 0.002, 0.2))


def s_chain_throw():
    d = 0.5
    items = []
    for _ in range(22):
        f = rng.uniform(2500, 5000)
        items.append((rng.uniform(0, 0.42), ring([f, f * 1.37], 0.05, [0.012, 0.01]), rng.uniform(0.3, 1)))
    return mix(place(d, items), 0.4 * whoosh(d, 600, 2000, 1, 0.3))


def s_chain_latch():
    d = 0.3
    return mix(0.6 * ring([1520, 2280, 3190], d, [0.06, 0.05, 0.04]), thump(300, 200, d, 0.04))


def s_glide_open():
    d = 0.45
    flap = band(noise(d), 200, 1500) * (0.5 + 0.5 * np.sign(np.sin(2 * np.pi * 18 * t_axis(d)))) * swell(d, 0.2)
    return flap


def s_climb_grip():
    d = 0.22
    return mix(0.7 * band(noise(d), 1500, 5000) * env(d, 0.003, 0.05), 0.5 * thump(200, 140, d, 0.03))


def s_mantle():
    d = 0.5
    return place(d, [(0, s_climb_grip(), 0.8), (0.18, band(noise(0.25), 300, 1200) * swell(0.25, 0.3), 0.6), (0.38, thump(140, 80, 0.12, 0.04), 0.6)])


def s_land_heavy():
    d = 0.35
    return mix(thump(90, 45, d, 0.12), 0.4 * band(noise(d), 300, 2000) * env(d, 0.002, 0.07))


def s_whistle():
    d = 1.0
    f = np.concatenate([glide(1700, 2500, 0.25), np.full(int(0.1 * SR), 2500.0), glide(2100, 2100, 0.65)])
    f = f * (1 + 0.012 * np.sin(2 * np.pi * 6 * np.arange(len(f)) / SR))
    e = np.concatenate([np.linspace(0, 1, int(0.03 * SR)), np.ones(int(0.27 * SR)), np.linspace(1, 0.2, int(0.05 * SR)),
                        np.linspace(0.2, 1, int(0.05 * SR)), np.ones(int(0.4 * SR)), np.linspace(1, 0, int(0.2 * SR))])
    n = min(len(f), len(e), int(d * SR))
    tone = sine(f[:n], n / SR) * e[:n]
    breath = band(noise(n / SR), 1500, 4000) * e[:n] * 0.08
    return tone + breath


def hoof():
    d = 0.12
    return mix(thump(180, 90, d, 0.03), 0.5 * band(noise(d), 600, 3000) * env(d, 0.0005, 0.012))


def s_gallop_loop():
    # three-beat gallop at ~2.3 strides/s
    stride = 0.43
    n = 8
    items = []
    for s in range(n):
        base = s * stride
        for off, g in ((0.0, 0.8), (0.07, 0.7), (0.15, 1.0)):
            items.append((base + off + rng.uniform(-0.005, 0.005), hoof(), g * rng.uniform(0.8, 1.0)))
    d = n * stride
    breath = 0.15 * band(noise(d), 300, 1200) * (0.5 + 0.5 * np.sin(2 * np.pi * t_axis(d) / stride))
    return place(d, items) + breath


def s_trot_loop():
    step = 0.3
    n = 12
    items = [(i * step + rng.uniform(-0.004, 0.004), hoof(), rng.uniform(0.6, 0.9)) for i in range(n)]
    return place(n * step, items)


def s_wing_flap():
    d = 0.6
    return mix(lowpass(noise(d), 350) * swell(d, 0.35, 1.5), 0.3 * band(noise(d), 400, 1500) * swell(d, 0.4, 2))


def s_wyvern_roar():
    d = 1.6
    t = t_axis(d)
    f = glide(90, 140, d, 0.6) * (1 + 0.04 * np.sin(2 * np.pi * 7 * t))
    src = saw(f, d) + 0.6 * saw(f * 1.01, d) + 0.6 * rng.standard_normal(len(t))
    formants = band(src, 300, 900) + 0.6 * band(src, 1100, 1700) + 0.3 * band(src, 2300, 3000)
    return formants * env(d, 0.12, 0.9, hold=0.4, curve=3)


def s_fire_breath():
    d = 1.4
    roar = sweep(noise(d), 200, 1200, 2.0) * env(d, 0.05, 0.8, hold=0.4, curve=2.5)
    return mix(roar, 0.6 * crackle(d, 60) * env(d, 0.1, 1.0, curve=2))


def s_boar_charge():
    d = 0.8
    pulses = np.sign(np.sin(2 * np.pi * 38 * t_axis(d))) * 0.5 + rng.standard_normal(int(d * SR)) * 0.4
    grunt = band(pulses, 150, 700) * env(d, 0.03, 0.3, hold=0.15)
    return mix(grunt, 0.5 * place(d, [(0.25, hoof(), 1), (0.45, hoof(), 1), (0.62, hoof(), 1)]))


def s_saddle():
    d = 0.45
    return mix(band(noise(d), 300, 1400) * swell(d, 0.35), 0.4 * s_bow_draw()[: int(d * SR)])


# ---- weather & ambience loops (seamless)
def s_rain_loop(heavy=False):
    d = 9.0 + 1.0
    bed = band(noise(d), 500, 9000) * (0.35 if heavy else 0.22)
    drops = np.zeros(int(d * SR))
    for _ in range(int(d * (900 if heavy else 450))):
        i = rng.integers(0, len(drops) - 300)
        ln = rng.integers(30, 200)
        drops[i:i + ln] += rng.standard_normal(ln) * np.exp(-np.arange(ln) / (ln / 6)) * rng.uniform(0.05, 0.4)
    drops = band(drops, 1500, 9000)
    low = lowpass(brown(d), 400) * (0.35 if heavy else 0.12)
    return loopify(bed + drops + low, 1.0)


def s_wind_loop(lo=200, hi=1400, gust=0.12):
    d = 12.0 + 2.0
    t = t_axis(d)
    base = sweep(noise(d), lo, hi, 1.4, 1.0)
    base2 = sweep(noise(d), hi, lo, 1.4, 1.0)
    mod = 0.55 + 0.25 * np.sin(2 * np.pi * gust * t) + 0.2 * np.sin(2 * np.pi * gust * 2.7 * t + 1)
    return loopify((base + base2) * mod, 2.0)


def s_thunder(seed):
    r = np.random.default_rng(seed)
    d = 5.0
    crack = highpass(r.standard_normal(int(d * SR)), 1200) * env(d, 0.002, 0.12)
    rum = lowpass(brown(d), 180)
    t = t_axis(d)
    swells = np.zeros_like(t)
    for _ in range(6):
        c = r.uniform(0.1, 3.5)
        swells += r.uniform(0.4, 1) * np.exp(-((t - c) / r.uniform(0.2, 0.7)) ** 2)
    return mix(0.12 * crack, rum * (swells + 0.2) * env(d, 0.01, 4.5, curve=2.5))


def chirp(f0, f1, d):
    return sine(glide(f0, f1, d), d) * np.sin(np.linspace(0, np.pi, int(d * SR))) ** 2


def s_birds_loop():
    d = 16.0 + 1.0
    items = []
    tt = 0.3
    while tt < d - 1:
        kind = rng.integers(0, 3)
        base = rng.uniform(2400, 4200)
        if kind == 0:  # trill
            for k in range(rng.integers(4, 9)):
                items.append((tt + k * 0.07, chirp(base, base * 1.25, 0.05), 0.25))
        elif kind == 1:  # two-note call
            items.append((tt, chirp(base, base * 0.8, 0.18), 0.3))
            items.append((tt + 0.25, chirp(base * 0.9, base * 0.7, 0.2), 0.25))
        else:  # quick tweet
            items.append((tt, chirp(base * 1.2, base * 1.6, 0.08), 0.22))
        tt += rng.uniform(0.6, 2.2)
    leaves = band(noise(d), 800, 5000) * 0.03 * (0.6 + 0.4 * np.sin(2 * np.pi * 0.2 * t_axis(d)))
    return loopify(place(d, items) + leaves, 1.0)


def s_crickets_loop():
    d = 12.0 + 1.0
    t = t_axis(d)
    out = np.zeros_like(t)
    for f, rate, ph, g in ((4300, 3.1, 0, 0.3), (4700, 2.6, 1.3, 0.22), (3900, 3.6, 2.1, 0.18)):
        gate = (np.sin(2 * np.pi * rate * t + ph) > 0.3).astype(float)
        pulse = (np.sin(2 * np.pi * 30 * t) > 0).astype(float)
        out += g * np.sin(2 * np.pi * f * t) * gate * pulse
    out = lowpass(out, 7000)
    frogs = place(d, [(rng.uniform(0, d - 0.5), band(saw(rng.uniform(90, 140), 0.25), 200, 900) * env(0.25, 0.02, 0.15), 0.15) for _ in range(10)])
    return loopify(out + frogs + 0.02 * lowpass(noise(d), 600), 1.0)


def s_fire_loop():
    d = 8.0 + 1.0
    roar = lowpass(brown(d), 500) * 0.5
    return loopify(roar + crackle(d, 25), 1.0)


def s_ocean_loop():
    d = 14.0 + 2.0
    t = t_axis(d)
    waves = 0.5 + 0.5 * np.sin(2 * np.pi * t / 7.0) ** 3
    surf = band(noise(d), 200, 5000) * waves + 0.6 * lowpass(brown(d), 300) * (0.5 + 0.5 * waves)
    return loopify(surf, 2.0)


def s_rift_loop():
    d = 14.0 + 2.0
    t = t_axis(d)
    drone = sum(np.sin(2 * np.pi * f * t + k) for k, f in enumerate((55, 55.4, 82.4, 110.7)))
    drone *= 0.6 + 0.4 * np.sin(2 * np.pi * 0.07 * t)
    rumble = lowpass(brown(d), 120)
    hiss = band(noise(d), 3000, 8000) * 0.04 * (0.5 + 0.5 * np.sin(2 * np.pi * 0.13 * t))
    return loopify(0.25 * drone + rumble + hiss + 0.4 * crackle(d, 4, 800, 3000), 2.0)


def s_cave_drip_loop():
    d = 10.0 + 1.0
    items = [(rng.uniform(0, d - 0.5), ring([rng.uniform(900, 1800)], 0.4, [0.08]), rng.uniform(0.2, 0.5)) for _ in range(9)]
    return loopify(place(d, items) + 0.03 * lowpass(noise(d), 300), 1.0)


# ---- music beds (original, generated). Equal-tempered note helper.
def note(n):  # n semitones from A4
    return 440.0 * 2 ** (n / 12)


def pad(freqs, d, bright=1200):
    x = np.zeros(int(d * SR))
    for f in freqs:
        for det in (-0.004, 0.0, 0.0045):
            x += saw(f * (1 + det), d)
    x = lowpass(x, bright)
    a = min(1.2, d / 3)
    e = np.minimum(1, np.minimum(t_axis(d) / a, (d - t_axis(d)) / a))
    return x * e


def bell(f, d=1.6):
    return ring([f, f * 2.01, f * 3.03], d, [0.8, 0.4, 0.2], [1, 0.4, 0.2])


def s_music(chords, bar, arp_notes, bright, arp_gain=0.12, bass_gain=0.5):
    d = bar * len(chords)
    out = np.zeros(int(d * SR) + SR)
    for i, ch in enumerate(chords):
        fr = [note(n) for n in ch]
        seg = pad(fr, bar + 0.6, bright) * 0.12
        bass = sine(note(ch[0] - 12), bar + 0.6) * env(bar + 0.6, 0.3, bar, curve=1.5) * bass_gain * 0.4
        s = int(i * bar * SR)
        out[s:s + len(seg)] += seg + bass
        if arp_notes:
            step = bar / arp_notes
            for k in range(arp_notes):
                n = ch[k % len(ch)] + (12 if (k // len(ch)) % 2 else 0)
                b = bell(note(n + 12), 1.2) * arp_gain
                j = int((i * bar + k * step) * SR)
                out[j:j + len(b)] += b[: len(out) - j]
    # wrap the tail (release past the end) into the start so it loops
    tail = out[int(d * SR):]
    out = out[:int(d * SR)]
    out[:len(tail)] += tail
    return out


def drum_kick():
    return thump(120, 40, 0.35, 0.12)


def drum_tom(f):
    return mix(thump(f, f * 0.6, 0.4, 0.15), 0.3 * band(noise(0.4), 200, 1500) * env(0.4, 0.001, 0.05))


def s_music_combat(bpm=118, dark=False):
    beat = 60 / bpm
    bars = 8
    d = bars * 4 * beat
    items = []
    for b in range(bars):
        t0 = b * 4 * beat
        for k, g in ((0, 1.0), (1.5, 0.8), (2, 0.9), (3.5, 0.6)):
            items.append((t0 + k * beat, drum_kick(), g))
        for k in (1, 3):
            items.append((t0 + k * beat, drum_tom(160 if not dark else 130), 0.6))
        if b % 2 == 1:
            for k in range(4):
                items.append((t0 + 3 * beat + k * beat / 4, drum_tom(220), 0.25 + 0.1 * k))
    drums = place(d, items)
    roots = [-12, -12, -16, -14] if not dark else [-11, -11, -15, -9]
    ost = np.zeros(int(d * SR))
    for b in range(bars):
        r = roots[b % 4]
        for k in range(8):
            f = note(r - 12 + (7 if k % 4 == 3 else 0))
            s = lowpass(saw(f, beat / 2 * 0.9), 700) * env(beat / 2 * 0.9, 0.005, 0.15)
            j = int((b * 4 * beat + k * beat / 2) * SR)
            ost[j:j + len(s)] += s[: len(ost) - j] * 0.25
    chords = [[r, r + 3, r + 7] for r in roots] * 2
    bed = s_music(chords, 4 * beat, 0, 900 if not dark else 700, 0, 0.3)
    return drums * 0.7 + ost + bed[: len(drums)] * 0.8


def s_music_explore():
    # A minor-ish, slow and open: Am  F  C  G  Am  F  Em  G
    ch = [[0, 3, 7], [-4, 0, 3], [3, 7, 10], [-2, 2, 5], [0, 3, 7], [-4, 0, 3], [-5, -2, 2], [-2, 2, 5]]
    return s_music([[n - 12 for n in c] for c in ch], 4.0, 6, 1400)


def s_music_night():
    ch = [[-7, -4, 0], [-11, -7, -4], [-14, -11, -7], [-12, -8, -5]]
    return s_music([[n - 5 for n in c] for c in ch] * 2, 4.5, 3, 800, 0.08)


# ---- UI
def s_ui_click():
    return mix(0.6 * ring([1800], 0.08, [0.015]), 0.3 * band(noise(0.08), 2000, 6000) * env(0.08, 0.0005, 0.006))


def s_ui_notify():
    return mix(bell(note(15), 0.9) * 0.6, bell(note(22), 0.9) * 0.3)


def s_ui_unlock():
    d = 1.4
    return place(d, [(0.0, bell(note(12), 1.2), 0.5), (0.09, bell(note(16), 1.2), 0.5), (0.18, bell(note(19), 1.2), 0.5), (0.3, bell(note(24), 1.1), 0.6)])


def s_ui_item():
    return place(0.4, [(0, bell(note(19), 0.35), 0.5), (0.06, bell(note(26), 0.3), 0.4)])


def s_ui_quest():
    d = 2.2
    swellpad = pad([note(n) for n in (0, 4, 7, 12)], d, 2000) * 0.15
    return mix(swellpad, place(d, [(0.05, bell(note(12), 1.6), 0.4), (0.25, bell(note(19), 1.6), 0.35), (0.45, bell(note(24), 1.6), 0.35)]))


def s_ui_warn():
    d = 0.5
    return place(d, [(0, lowpass(saw(note(-14), 0.18), 1200) * env(0.18, 0.005, 0.12), 0.5), (0.2, lowpass(saw(note(-17), 0.22), 1200) * env(0.22, 0.005, 0.15), 0.5)])


def s_lantern_lit():
    d = 1.8
    return mix(0.6 * s_ignite(), place(d, [(0.25, bell(note(7), 1.5), 0.35), (0.4, bell(note(14), 1.4), 0.3)]))


def s_coins():
    d = 0.5
    return place(d, [(rng.uniform(0, 0.25), ring([rng.uniform(3000, 5200), rng.uniform(5500, 7000)], 0.15, [0.04, 0.03]), rng.uniform(0.3, 0.7)) for _ in range(7)])


# ---------------------------------------------------------------- the list: key -> (builder, loop?, peak)
SOUNDS = {
    # combat
    "SwingLight": (s_swing_light, False, 0.7), "SwingHeavy": (s_swing_heavy, False, 0.8),
    "Hit": (s_hit, False, 0.9), "HitHeavy": (s_hit_heavy, False, 0.95), "HitCrit": (s_hit_crit, False, 0.95),
    "Block": (s_block, False, 0.85), "Parry": (s_parry, False, 0.95), "GuardBreak": (s_guard_break, False, 0.95),
    "Dodge": (s_dodge, False, 0.6), "PerfectDodge": (s_perfect_dodge, False, 0.8), "Hurt": (s_hurt, False, 0.85),
    "BowDraw": (s_bow_draw, False, 0.6), "BowRelease": (s_bow_release, False, 0.85), "ArrowHit": (s_arrow_hit, False, 0.8),
    "Grab": (s_grab, False, 0.75), "Slam": (s_slam, False, 0.95), "Throw": (s_throw, False, 0.8),
    "Finisher": (s_finisher, False, 0.95), "Ignite": (s_ignite, False, 0.8), "Skyfall": (s_skyfall, False, 0.95),
    "LastStand": (s_last_stand, False, 0.9), "Telegraph": (s_telegraph, False, 0.6), "TelegraphDanger": (s_telegraph_danger, False, 0.7),
    "EnemyDeath": (s_enemy_death, False, 0.8), "Stagger": (s_stagger, False, 0.8),
    # traversal
    "ChainThrow": (s_chain_throw, False, 0.7), "ChainLatch": (s_chain_latch, False, 0.8), "GlideOpen": (s_glide_open, False, 0.6),
    "ClimbGrip": (s_climb_grip, False, 0.5), "Mantle": (s_mantle, False, 0.6), "LandHeavy": (s_land_heavy, False, 0.8),
    # mounts
    "Whistle": (s_whistle, False, 0.4), "Saddle": (s_saddle, False, 0.6), "WingFlap": (s_wing_flap, False, 0.8),
    "WyvernRoar": (s_wyvern_roar, False, 0.9), "FireBreath": (s_fire_breath, False, 0.9), "BoarCharge": (s_boar_charge, False, 0.85),
    "GallopLoop": (s_gallop_loop, True, 0.6), "TrotLoop": (s_trot_loop, True, 0.5),
    # weather & ambience
    "RainLoop": (lambda: s_rain_loop(False), True, 0.5), "StormLoop": (lambda: s_rain_loop(True), True, 0.6),
    "WindLoop": (s_wind_loop, True, 0.5), "GlideWindLoop": (lambda: s_wind_loop(400, 2200, 0.5), True, 0.5),
    "SandWindLoop": (lambda: s_wind_loop(150, 900, 0.08), True, 0.5),
    "Thunder1": (lambda: s_thunder(1), False, 0.95), "Thunder2": (lambda: s_thunder(2), False, 0.95),
    "BirdsLoop": (s_birds_loop, True, 0.45), "CricketsLoop": (s_crickets_loop, True, 0.35), "FireLoop": (s_fire_loop, True, 0.5),
    "OceanLoop": (s_ocean_loop, True, 0.5), "RiftLoop": (s_rift_loop, True, 0.55), "DripLoop": (s_cave_drip_loop, True, 0.4),
    # music
    "MusicExplore": (s_music_explore, True, 0.5), "MusicNight": (s_music_night, True, 0.45),
    "MusicCombat": (lambda: s_music_combat(118, False), True, 0.6), "MusicBoss": (lambda: s_music_combat(132, True), True, 0.65),
    # ui
    "UIClick": (s_ui_click, False, 0.5), "UINotify": (s_ui_notify, False, 0.5), "UIUnlock": (s_ui_unlock, False, 0.6),
    "UIItem": (s_ui_item, False, 0.5), "UIQuest": (s_ui_quest, False, 0.6), "UIWarn": (s_ui_warn, False, 0.5),
    "LanternLit": (s_lantern_lit, False, 0.7), "Coins": (s_coins, False, 0.5),
}


def to_pcm16(x):
    return (np.clip(x, -1, 1) * 32767).astype(np.int16)


def write_wav(path, x):
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(to_pcm16(x).tobytes())


def lua_num(v):
    return f"{v:.3f}".rstrip("0").rstrip(".")


def main():
    want_wav = "--wav" in sys.argv
    out_dir = os.path.join(ROOT, "assets", "audio")
    os.makedirs(out_dir, exist_ok=True)
    if want_wav:
        os.makedirs(os.path.join(out_dir, "wav"), exist_ok=True)
    chunks, entries, cursor = [np.zeros(int(0.1 * SR))], [], 0.1
    for key, (fn, loop, peak) in SOUNDS.items():
        x = norm(np.nan_to_num(fn()), peak)
        if not loop:  # trim trailing silence
            above = np.nonzero(np.abs(x) > 0.002)[0]
            if len(above):
                x = x[: above[-1] + int(0.01 * SR)]
            fade = min(len(x), int(0.01 * SR))
            x[-fade:] *= np.linspace(1, 0, fade)
        dur = len(x) / SR
        entries.append((key, cursor, dur, loop))
        chunks += [x, np.zeros(int(GAP * SR))]
        cursor += dur + GAP
        if want_wav:
            write_wav(os.path.join(out_dir, "wav", key + ".wav"), x)
    atlas = np.concatenate(chunks)
    tmp = os.path.join(out_dir, "_atlas.wav")
    write_wav(tmp, atlas)
    ogg = os.path.join(out_dir, "Lanternfall_Audio.ogg")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "5", ogg], check=True)
    os.remove(tmp)

    lines = ["--!nonstrict", "-- GENERATED by tools/audio/build_sounds.py: where each sound sits inside assets/audio/Lanternfall_Audio.ogg.",
             "-- Don't edit; rerun the script. Set the uploaded file's id in Config/Audio.luau (AtlasId).",
             f"-- {len(entries)} sounds, {cursor:.1f} seconds in total.", "return {"]
    for key, start, dur, loop in entries:
        lines.append(f"\t{key} = {{ Start = {lua_num(start)}, Length = {lua_num(dur)}, Loop = {'true' if loop else 'false'} }},")
    lines.append("}")
    with open(os.path.join(ROOT, "src", "shared", "Config", "AudioAtlas.luau"), "w") as f:
        f.write("\n".join(lines) + "\n")
    print(f"{len(entries)} sounds, {cursor:.1f}s -> {ogg} ({os.path.getsize(ogg) // 1024} KB)")


if __name__ == "__main__":
    main()
