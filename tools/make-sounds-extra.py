"""Extra battle sounds from the user's procedural synth recipes (BattleAudio.gd), rendered to WAVs like the rest.
Writes only these files to game/audio/.
Run: F:/ZombieGame/tools/ComfyUI_windows_portable/python_embeded/python.exe tools/make-sounds-extra.py
"""
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter

# Self-contained on purpose: importing make-sounds.py runs its top-level code and rewrites
# existing sounds (the music in game/audio no longer matches that script's current output).
SR = 44100
OUT = Path(__file__).resolve().parent.parent / "game" / "audio"


def t(sec):
    return np.arange(int(SR * sec)) / SR


def lp(x, hz, order=2):
    b, a = butter(order, min(hz, SR / 2 - 100) / (SR / 2), "low")
    return lfilter(b, a, x)


def save(name, x, gain=0.85):
    x = np.asarray(x, dtype=np.float64)
    na, nr = int(SR * 0.001), int(SR * 0.01)
    x = x.copy()
    x[:na] *= np.linspace(0, 1, na)
    x[-nr:] *= np.linspace(1, 0, nr) ** 2
    peak = np.max(np.abs(x)) or 1.0
    wavfile.write(OUT / f"{name}.wav", SR, (x / peak * gain * 32767).astype(np.int16))
    print(f"{name}.wav  {len(x) / SR:.2f}s")


rng = np.random.default_rng(29)


def stepped(sec, step):
    """Retro noise: a random value held for `step` samples (at 22 kHz feel)."""
    n = int(SR * sec)
    k = max(1, step * 2)
    v = rng.uniform(-1, 1, n // k + 2)
    return np.repeat(v, k)[:n]


def phase(f):
    return 2 * np.pi * np.cumsum(f) / SR


# crystal parry: bright chime (root, fifth, inharmonic bell partial) with a tiny strike
def parry_ping():
    sec = 0.34
    tt = t(sec)
    env = (1 - tt / sec) ** 2.2
    f1 = 1046.5
    ring = np.sin(2 * np.pi * f1 * tt) * 0.5 + np.sin(2 * np.pi * f1 * 1.5 * tt) * 0.32 + np.sin(2 * np.pi * f1 * 2.756 * tt) * 0.18
    strike = stepped(sec, 1) * np.clip(1 - tt / 0.06, 0, 1) * 0.4
    return (ring + strike) * env


# brace: a short rising shimmer
def guard_brace():
    sec = 0.24
    tt = t(sec)
    f = np.linspace(320, 560, len(tt))
    env = np.where(tt < 0.024, tt / 0.024, 1 - tt / sec)
    return (np.sin(phase(f)) * 0.6 + np.sin(phase(f * 1.25)) * 0.4) * env


# impact frame: a sharp click, then a sub-bass drop 210 -> 34 Hz with crunch
def impact_frame():
    sec = 0.46
    click = stepped(0.022, 2) * 0.95
    rest = sec - 0.022
    u = t(rest) / rest
    f = 34 + 176 * (1 - u) ** 3.2
    sub = np.sin(phase(f))
    crunch = stepped(rest, 6) * (1 - u) ** 4 * 0.45
    return np.concatenate([click, (sub * 0.85 + crunch) * (1 - u) ** 1.35])


# beam clash: two tones a tritone-ish apart beating, with electric crackle bursts
def beam_clash():
    sec = 1.4
    tt = t(sec)
    u = tt / sec
    f1 = 190 + np.sin(u * 45) * 30
    energy = np.sin(phase(f1)) * 0.45 + (2 * ((phase(f1 * 1.414) / (2 * np.pi)) % 1) - 1) * 0.25
    crackle = stepped(sec, 2) * (rng.random(len(tt)) < 0.35) * 0.55
    env = np.minimum(1, u / 0.05) * np.where(u < 0.85, 1, (1 - u) / 0.15)
    return lp(energy + crackle, 6000) * env


# primal awakening: a riser that bursts into a deep boom (matches the 1.65 s VFX, burst at 72%)
def primal_rise():
    sec = 1.65
    n1 = int(SR * sec * 0.72)
    u = np.arange(n1) / n1
    f = 150 + 470 * u ** 1.6
    rise = ((2 * ((phase(f) / (2 * np.pi)) % 1) - 1) * 0.5 + np.sin(phase(f * 1.5)) * 0.5) * (0.25 + 0.75 * u)
    n2 = int(SR * sec) - n1
    b = np.arange(n2) / n2
    fb = 260 + (48 - 260) * b
    burst = (np.sin(phase(fb)) * 0.7 + stepped(n2 / SR, 4)[:n2] * 0.45) * (1 - b)
    return np.concatenate([lp(rise, 7000), burst])


# capture charm: throw whistle, success arpeggio, break-out pop
def orb_throw():
    sec = 0.22
    tt = t(sec)
    return np.sin(phase(np.linspace(320, 880, len(tt)))) * np.sin(tt / sec * np.pi)


def orb_caught():
    out = []
    for i, f in enumerate([523.25, 659.25, 783.99, 1046.5]):
        tt = t(0.17)
        u = tt / 0.17
        sq = np.where((f * tt) % 1 < 0.35, 1.0, -1.0)
        out.append(sq * (1 - u * 0.55) * (1 if i < 3 else 1 - u * 0.8))
    return lp(np.concatenate(out), 5000)


def orb_break():
    sec = 0.28
    tt = t(sec)
    u = tt / sec
    f = 420 + (110 - 420) * u
    sq = np.where((phase(f) / (2 * np.pi)) % 1 < 0.5, 1.0, -1.0)
    return (sq * 0.5 + stepped(sec, 3) * 0.5) * (1 - u)


if __name__ == "__main__":
    save("parry", parry_ping(), 0.6)
    save("brace", guard_brace(), 0.45)
    save("impact_frame", impact_frame(), 0.85)
    save("beam_clash", beam_clash(), 0.55)
    save("primal_rise", primal_rise(), 0.65)
    save("charm_throw", orb_throw(), 0.45)
    save("charm_caught", orb_caught(), 0.5)
    save("charm_break", orb_break(), 0.55)
