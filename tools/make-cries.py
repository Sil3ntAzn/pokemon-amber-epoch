"""Synthesizes a unique cry for every critter (numpy/scipy, no samples, no downloads).
Voice = primary type (timbre), size/tier (pitch and length), and a seed from the critter id
(syllable count, pitch contour), so each species sounds different but fits its type.
Evolutions share their line's contour family but sound deeper and longer.
Writes game/audio/cry_<id>.wav.
Run: F:/ZombieGame/tools/ComfyUI_windows_portable/python_embeded/python.exe -I tools/make-cries.py [ids...]
"""
import json
import sys
import zlib
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter

SR = 44100
ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "game" / "audio"


def lp(x, hz):
    b, a = butter(2, min(hz, SR / 2 - 100) / (SR / 2), "low")
    return lfilter(b, a, x)


def hp(x, hz):
    b, a = butter(2, hz / (SR / 2), "high")
    return lfilter(b, a, x)


def osc(freqs, shape):
    ph = 2 * np.pi * np.cumsum(freqs) / SR
    if shape == "square":
        return np.sign(np.sin(ph)) * 0.55
    if shape == "saw":
        return 2 * ((ph / (2 * np.pi)) % 1) - 1
    if shape == "tri":
        return 2 * np.abs(2 * ((ph / (2 * np.pi)) % 1) - 1) - 1
    return np.sin(ph)


# timbre per type: wave shape, vibrato (rate Hz, depth), noise mix, filter cutoff, extra
VOICE = {
    "Fire": ("saw", 7, 0.02, 0.18, 3200, "crackle"),
    "Water": ("sine", 9, 0.05, 0.02, 2600, "bubble"),
    "Grass": ("tri", 5, 0.02, 0.04, 2400, ""),
    "Electric": ("square", 30, 0.015, 0.10, 5200, "buzz"),
    "Ghost": ("sine", 4, 0.10, 0.03, 1800, "echo"),
    "Rock": ("square", 6, 0.01, 0.25, 1400, "grit"),
    "Ground": ("saw", 5, 0.01, 0.22, 1200, "grit"),
    "Psychic": ("sine", 6, 0.03, 0.0, 3000, "fm"),
    "Dragon": ("saw", 5, 0.02, 0.12, 2000, "growl"),
    "Flying": ("tri", 12, 0.04, 0.05, 5000, "chirp"),
    "Bug": ("square", 45, 0.02, 0.06, 4200, "trem"),
    "Poison": ("saw", 3, 0.08, 0.06, 1900, ""),
    "Dark": ("saw", 4, 0.02, 0.10, 1100, "echo"),
    "Fairy": ("sine", 8, 0.02, 0.0, 6000, "bell"),
    "Steel": ("square", 6, 0.005, 0.04, 3800, "ring"),
    "Ice": ("sine", 10, 0.02, 0.02, 6500, "bell"),
    "Fighting": ("square", 6, 0.01, 0.10, 2400, "punch"),
    "Normal": ("tri", 6, 0.02, 0.05, 3000, ""),
}


def syllable(f0, f1, sec, voice, rng):
    shape, vr, vd, nz, cut, extra = voice
    n = int(SR * sec)
    tt = np.arange(n) / SR
    f = np.geomspace(f0, f1, n)
    f = f * (1 + vd * np.sin(2 * np.pi * vr * tt))
    x = osc(f, shape)
    if extra == "fm":
        x = np.sin(2 * np.pi * np.cumsum(f) / SR + 2.0 * np.sin(2 * np.pi * np.cumsum(f * 2.01) / SR))
    if extra == "bell":
        x = x + 0.4 * np.sin(2 * np.pi * np.cumsum(f * 2.76) / SR) * np.exp(-tt * 8)
    if extra == "ring":
        x = x + 0.5 * np.sin(2 * np.pi * np.cumsum(f * 3.41) / SR)
    if extra == "growl":
        x = x * (0.7 + 0.3 * np.sign(np.sin(2 * np.pi * 38 * tt)))
    if extra == "trem":
        x = x * (0.6 + 0.4 * np.sin(2 * np.pi * 22 * tt))
    if extra == "buzz":
        x = x + 0.3 * np.sign(np.sin(2 * np.pi * np.cumsum(f * 0.5) / SR))
    if extra == "bubble":
        x = x * (0.75 + 0.25 * np.sin(2 * np.pi * 14 * tt))
    noise = rng.standard_normal(n)
    if extra in ("grit", "crackle"):
        noise = noise * (rng.random(n) < (0.08 if extra == "crackle" else 0.4))
    x = x * (1 - nz) + noise * nz
    x = lp(x, cut)
    att = min(n, int(SR * (0.004 if extra == "punch" else 0.02)))
    env = np.ones(n)
    env[:att] = np.linspace(0, 1, att)
    env *= np.linspace(1, 0.15, n) ** (1.6 if extra == "punch" else 0.8)
    return x * env


def cry(c, rng, seed):
    types = c.get("types", [c.get("type", "Normal")])
    v = VOICE.get(types[0], VOICE["Normal"])
    tier = int(c.get("tier", 1))
    big = tier >= 7
    # small critters squeak high, big ones bellow low
    base = 900 * (0.80 ** (tier - 1)) * (0.85 + 0.3 * ((seed >> 4) % 100) / 100)
    syl = 1 + (seed % 3) + (1 if tier >= 5 else 0)
    length = 0.12 + 0.035 * tier
    parts = []
    up = (seed >> 8) % 2 == 0
    for i in range(syl):
        a = base * (1.25 if up else 0.85) ** (i % 2)
        b = a * (1.35 if (up ^ (i % 2 == 1)) else 0.7)
        if v[5] == "chirp":
            b = a * 1.8
        s = syllable(a, b, length * (1.4 if i == syl - 1 else 1.0), v, rng)
        parts.append(s)
        parts.append(np.zeros(int(SR * 0.03)))
    x = np.concatenate(parts)
    if len(types) > 1:  # second type adds a quiet layer of its own timbre
        v2 = VOICE.get(types[1], VOICE["Normal"])
        layer = syllable(base * 1.5, base * 1.2, len(x) / SR, v2, rng)
        m = min(len(x), len(layer))
        x = x[:m] + 0.25 * layer[:m]
    if v[5] in ("echo",) or big:
        d = int(SR * (0.11 if not big else 0.16))
        y = np.concatenate([x, np.zeros(d * 3)])
        for k, g in ((1, 0.45), (2, 0.22), (3, 0.1)):
            y[d * k:d * k + len(x)] += x * g
        x = y
    if big:
        x = x + 0.4 * lp(np.concatenate([x[: len(x)]]), 400)
    x = hp(x, 80)
    return x


def main():
    data = json.load(open(ROOT / "game" / "data" / "critters.json", encoding="utf-8"))
    only = set(sys.argv[1:])
    for c in data["critters"]:
        if c.get("token") or (only and c["id"] not in only):
            continue
        seed = zlib.crc32(c["id"].encode())
        rng = np.random.default_rng(seed)
        x = cry(c, rng, seed)
        n = min(len(x), int(SR * 0.004))
        x[:n] *= np.linspace(0, 1, n)
        x[-int(SR * 0.02):] *= np.linspace(1, 0, int(SR * 0.02))
        peak = np.max(np.abs(x)) or 1.0
        wavfile.write(OUT / f"cry_{c['id']}.wav", SR, (x / peak * 0.8 * 32767).astype(np.int16))
        print(f"cry_{c['id']}.wav {len(x) / SR:.2f}s", flush=True)


if __name__ == "__main__":
    main()
