"""Synthesizes every Critter Clash sound from scratch (numpy/scipy - no samples, no downloads).
Same approach as ZombieGame's tools/make-sounds.py. Writes 16-bit mono WAVs to game/audio/.
Run: F:/ZombieGame/tools/ComfyUI_windows_portable/python_embeded/python.exe tools/make-sounds.py
"""
from pathlib import Path

import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, lfilter

SR = 44100
OUT = Path(__file__).resolve().parent.parent / "game" / "audio"
OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(11)


def t(sec):
    return np.arange(int(SR * sec)) / SR


def lp(x, hz, order=2):
    b, a = butter(order, min(hz, SR / 2 - 100) / (SR / 2), "low")
    return lfilter(b, a, x)


def hp(x, hz, order=2):
    b, a = butter(order, hz / (SR / 2), "high")
    return lfilter(b, a, x)


def bp(x, lo, hi, order=2):
    b, a = butter(order, [lo / (SR / 2), hi / (SR / 2)], "band")
    return lfilter(b, a, x)


def noise(sec):
    return rng.standard_normal(int(SR * sec))


def fade(x, a=0.003, r=0.02):
    x = x.copy()
    na, nr = int(SR * a), int(SR * r)
    if na:
        x[:na] *= np.linspace(0, 1, na)
    if nr:
        x[-nr:] *= np.linspace(1, 0, nr) ** 2
    return x


def sweep(f0, f1, sec, shape="sine"):
    tt = t(sec)
    f = np.geomspace(f0, f1, len(tt))
    ph = 2 * np.pi * np.cumsum(f) / SR
    if shape == "square":
        return np.sign(np.sin(ph)) * 0.6
    if shape == "saw":
        return 2 * ((ph / (2 * np.pi)) % 1) - 1
    if shape == "tri":
        return 2 * np.abs(2 * ((ph / (2 * np.pi)) % 1) - 1) - 1
    return np.sin(ph)


def tone(f, sec, shape="sine", decay=0.0):
    x = sweep(f, f * 1.0001, sec, shape)
    return x * np.exp(-t(sec) * decay) if decay else x


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[:len(p)] += p
    return out


def at(x, sec, total=None):
    pad = np.zeros(int(SR * sec))
    return np.concatenate([pad, x])


def save(name, x, gain=0.85):
    x = np.asarray(x, dtype=np.float64)
    x = fade(x, 0.001, 0.01)
    peak = np.max(np.abs(x)) or 1.0
    wavfile.write(OUT / f"{name}.wav", SR, (x / peak * gain * 32767).astype(np.int16))
    print(f"{name}.wav  {len(x) / SR:.2f}s")


def notes(seq, step, shape="square", decay=6, gain=1.0):
    """seq: list of frequencies (0 = rest) played every `step` seconds."""
    out = np.zeros(int(SR * step * (len(seq) + 2)))
    for i, f in enumerate(seq):
        if not f:
            continue
        x = tone(f, step * 1.6, shape, decay) * gain
        s = int(SR * step * i)
        out[s:s + len(x)] += fade(x, 0.002, 0.03)
    return out


def N(name):
    names = "C C# D D# E F F# G G# A A# B".split()
    o = int(name[-1])
    k = names.index(name[:-1])
    return 440.0 * 2 ** ((k - 9) / 12 + (o - 4))


# ---------------------------------------------------------------- UI / shop
save("click", tone(1500, 0.05, "square", 70) * 0.4, 0.4)
save("buy", notes([N("E5"), N("B5")], 0.06, "square", 12), 0.45)
save("sell", notes([N("G5"), N("C5")], 0.06, "square", 14), 0.4)
save("roll", mix(hp(noise(0.25), 2500) * np.exp(-t(0.25) * 14) * 0.5, sweep(300, 1200, 0.2, "tri") * np.exp(-t(0.2) * 8) * 0.4), 0.45)
save("upgrade", notes([N("C5"), N("E5"), N("G5"), N("C6")], 0.07, "square", 7), 0.5)
save("freeze", mix(sweep(2400, 900, 0.35, "sine") * np.exp(-t(0.35) * 6), hp(noise(0.35), 5000) * np.exp(-t(0.35) * 10) * 0.4), 0.4)
save("play", mix(sweep(200, 600, 0.12, "tri") * np.exp(-t(0.12) * 12), at(tone(N("A5"), 0.12, "square", 20) * 0.4, 0.05)), 0.45)
save("evolve", notes([N("C5"), N("E5"), N("G5"), N("C6"), N("E6"), N("G6"), N("C7")], 0.06, "square", 5), 0.5)
save("toast", notes([N("A5"), N("D6")], 0.05, "tri", 10), 0.35)

# ---------------------------------------------------------------- battle flow
save("battle_start", mix(hp(noise(0.6), 800) * np.exp(-t(0.6) * 3) * 0.4, notes([N("G4"), N("C5"), N("G5")], 0.09, "square", 4)), 0.55)
save("fight", mix(sweep(120, 60, 0.5, "saw") * np.exp(-t(0.5) * 5), notes([N("C5"), N("C6")], 0.08, "square", 6) * 0.6), 0.6)
save("victory", notes([N("C5"), N("E5"), N("G5"), N("C6"), 0, N("G5"), N("C6")], 0.11, "square", 3), 0.55)
save("defeat", notes([N("G4"), N("F#4"), N("F4"), N("E4")], 0.18, "tri", 2.5), 0.55)
save("draw", notes([N("E5"), N("E5")], 0.15, "tri", 5), 0.45)
save("champion", notes([N("C5"), N("G4"), N("C5"), N("E5"), N("G5"), N("E5"), N("C6"), 0, N("C6"), N("C6")], 0.12, "square", 3), 0.55)
save("gameover", notes([N("C5"), N("G4"), N("E4"), N("C4")], 0.22, "tri", 2), 0.55)

# ---------------------------------------------------------------- moves
save("charge", sweep(200, 1400, 0.35, "tri") * np.linspace(0.2, 1, int(SR * 0.35)), 0.35)
save("whoosh", bp(noise(0.22), 500, 3000) * np.sin(np.linspace(0, np.pi, int(SR * 0.22))), 0.45)
save("shoot_fireball", mix(lp(noise(0.3), 1400) * np.exp(-t(0.3) * 9), sweep(500, 150, 0.25, "saw") * np.exp(-t(0.25) * 10) * 0.4), 0.5)
save("shoot_jet", mix(bp(noise(0.25), 1500, 6000) * np.exp(-t(0.25) * 8), sweep(900, 1800, 0.12, "sine") * np.exp(-t(0.12) * 20) * 0.3), 0.45)
save("shoot_leaf", mix(bp(noise(0.2), 2000, 7000) * np.exp(-t(0.2) * 12), sweep(1200, 2400, 0.1, "tri") * np.exp(-t(0.1) * 25) * 0.4), 0.4)
save("shoot_shade", mix(sweep(300, 120, 0.4, "sine") * (1 + 0.5 * np.sin(2 * np.pi * 9 * t(0.4))) * np.exp(-t(0.4) * 5), lp(noise(0.4), 600) * np.exp(-t(0.4) * 6) * 0.4), 0.45)
for k in ("spark", "bolt", "beam", "dust", "pulse", "slam", "claw", "buff"):
    save("shoot_" + k, mix(sweep(800, 1600, 0.12, "tri") * np.exp(-t(0.12) * 18), hp(noise(0.12), 3000) * np.exp(-t(0.12) * 25) * 0.3), 0.4)
zap = hp(noise(0.25), 1500) * (np.sign(np.sin(2 * np.pi * 60 * t(0.25))) * 0.5 + 0.5) * np.exp(-t(0.25) * 9)
save("zap", mix(zap, sweep(3000, 600, 0.18, "square") * np.exp(-t(0.18) * 14) * 0.3), 0.5)
save("pulse_charge", sweep(400, 900, 0.3, "sine") * (1 + 0.6 * np.sin(2 * np.pi * 22 * t(0.3))) * np.linspace(0.3, 1, int(SR * 0.3)), 0.35)
save("pulse", mix(sweep(900, 200, 0.35, "sine") * np.exp(-t(0.35) * 6), tone(N("E6"), 0.3, "tri", 10) * 0.3), 0.5)
save("nova", mix(lp(noise(0.8), 900) * np.exp(-t(0.8) * 4), sweep(220, 50, 0.7, "saw") * np.exp(-t(0.7) * 4) * 0.6), 0.6)
save("slam", mix(lp(noise(0.35), 400) * np.exp(-t(0.35) * 10), sweep(130, 40, 0.3, "sine") * np.exp(-t(0.3) * 9)), 0.7)
save("claw", mix(*[at(bp(noise(0.08), 2000, 8000) * np.exp(-t(0.08) * 40), i * 0.04) for i in range(3)]), 0.5)

# ---------------------------------------------------------------- impacts and defence
save("hit", mix(lp(noise(0.15), 2500) * np.exp(-t(0.15) * 25), sweep(260, 90, 0.12, "square") * np.exp(-t(0.12) * 25) * 0.6), 0.55)
save("hit_super", mix(lp(noise(0.3), 3500) * np.exp(-t(0.3) * 12), sweep(400, 70, 0.25, "square") * np.exp(-t(0.25) * 12) * 0.7, at(tone(N("C6"), 0.15, "square", 18) * 0.25, 0.03)), 0.65)
save("hit_guarded", mix(tone(700, 0.18, "tri", 22), hp(noise(0.1), 3000) * np.exp(-t(0.1) * 40) * 0.4), 0.4)
save("dodge", bp(noise(0.18), 1200, 6000) * np.sin(np.linspace(0, np.pi, int(SR * 0.18))) ** 2, 0.4)
save("guard", mix(tone(N("A5"), 0.15, "tri", 20), tone(N("E6"), 0.15, "sine", 25) * 0.5), 0.35)
save("guard_hit", mix(tone(1100, 0.25, "square", 18) * 0.5, tone(1650, 0.25, "sine", 14) * 0.5, hp(noise(0.06), 4000) * 0.4), 0.5)
save("guard_break", mix(hp(noise(0.45), 1500) * np.exp(-t(0.45) * 7), *[at(tone(f, 0.25, "tri", 16) * 0.4, i * 0.03) for i, f in enumerate([1800, 1350, 1000, 700])]), 0.6)
clang = mix(*[tone(f, 0.6, "sine", 7) * a for f, a in [(820, 1), (1310, 0.7), (2150, 0.5), (3270, 0.35)]])
save("clash", mix(clang, hp(noise(0.2), 2000) * np.exp(-t(0.2) * 20) * 0.8, lp(noise(0.25), 300) * np.exp(-t(0.25) * 12)), 0.7)
save("block", mix(tone(N("E6"), 0.3, "sine", 10), tone(N("B6"), 0.3, "sine", 12) * 0.6), 0.45)
save("status", mix(sweep(600, 300, 0.25, "tri") * (1 + 0.5 * np.sin(2 * np.pi * 30 * t(0.25))) * np.exp(-t(0.25) * 8)), 0.4)
save("stat_up", notes([N("C5"), N("E5"), N("G5")], 0.045, "tri", 14), 0.4)
save("stat_down", notes([N("G5"), N("E5"), N("C5")], 0.045, "tri", 14), 0.4)
save("buff", notes([N("E5"), N("A5")], 0.05, "tri", 14), 0.4)
save("summon", mix(sweep(300, 1200, 0.3, "sine") * np.exp(-t(0.3) * 5), hp(noise(0.3), 4000) * np.exp(-t(0.3) * 10) * 0.3), 0.45)
save("faint", mix(sweep(700, 120, 0.55, "square") * np.exp(-t(0.55) * 4) * 0.6, lp(noise(0.3), 500) * np.exp(-t(0.3) * 10)), 0.5)


# ---------------------------------------------------------------- music loops (chiptune)
def song(bpm, bars, chords, lead, name, bass_oct=2):
    beat = 60 / bpm
    total = int(SR * beat * 4 * bars)
    out = np.zeros(total + SR)
    for bi in range(bars):
        root = chords[bi % len(chords)]
        for k in range(8):  # eighth-note bass
            f = N(root + str(bass_oct)) * (1.5 if k % 4 == 2 else 1)
            x = fade(tone(f, beat / 2 * 0.95, "tri", 3), 0.002, 0.02) * 0.5
            s = int(SR * (bi * 4 + k / 2) * beat)
            out[s:s + len(x)] += x
        for k in range(4):  # hats and kick
            s = int(SR * (bi * 4 + k) * beat)
            h = hp(noise(0.05), 6000) * np.exp(-t(0.05) * 60) * 0.12
            out[s + int(SR * beat / 2):s + int(SR * beat / 2) + len(h)] += h
            if k % 2 == 0:
                kk = sweep(150, 45, 0.15, "sine") * np.exp(-t(0.15) * 18) * 0.6
                out[s:s + len(kk)] += kk
    for i, nm in enumerate(lead):  # sixteenth-note-ish lead
        if not nm:
            continue
        step = beat / 2
        x = fade(tone(N(nm), step * 0.9, "square", 4), 0.002, 0.02) * 0.22
        s = int(SR * i * step)
        if s + len(x) < total:
            out[s:s + len(x)] += x
    out = out[:total]
    save(name, lp(out, 7000), 0.5)


song(112, 8, ["C", "A", "F", "G"],
     ["E5", "G5", "C6", "G5", "A5", "G5", "E5", "D5", "C5", "E5", "A5", "E5", "G5", "E5", "C5", "D5",
      "F5", "A5", "C6", "A5", "G5", "F5", "E5", "D5", "D5", "G5", "B5", "G5", "A5", "G5", "F5", "D5"] * 2, "music_shop")
song(150, 8, ["A", "F", "G", "E"],
     ["A5", "C6", "E6", "C6", "A5", "E5", "A5", "C6", "F5", "A5", "C6", "A5", "F5", "C5", "F5", "A5",
      "G5", "B5", "D6", "B5", "G5", "D5", "G5", "B5", "E5", "G#5", "B5", "E6", "D6", "B5", "G#5", "E5"] * 2, "music_battle")

# ---------------------------------------------------------------- Adventure music
song(96, 8, ["F", "C", "D", "A#"],
     ["A5", "C6", "A5", "F5", "G5", "A5", "C6", "D6", "C6", "A5", "G5", "F5", "D5", "F5", "G5", "A5",
      "A#5", "D6", "C6", "A#5", "A5", "G5", "F5", "G5", "A5", 0, "F5", 0, "C6", 0, "A5", 0] * 2, "music_town")
song(126, 8, ["G", "E", "C", "D"],
     ["D5", "G5", "B5", "D6", "B5", "G5", "A5", "B5", "E5", "G5", "B5", "E6", "D6", "B5", "G5", "E5",
      "C5", "E5", "G5", "C6", "B5", "G5", "E5", "G5", "D5", "F#5", "A5", "D6", "C6", "A5", "F#5", "D5"] * 2, "music_route")
song(160, 8, ["D", "A#", "C", "A"],
     ["D6", "A5", "F5", "A5", "D6", "E6", "F6", "E6", "D6", "A#5", "F5", "A#5", "D6", "C6", "A#5", "A5",
      "C6", "G5", "E5", "G5", "C6", "D6", "E6", "C6", "A5", "C#6", "E6", "A6", "G6", "E6", "C#6", "A5"] * 2, "music_warden")
song(140, 8, ["E", "C", "D", "B"],
     ["E5", "E5", "G5", "E5", "B5", "A5", "G5", "F#5", "E5", "E5", "G5", "B5", "E6", "D6", "B5", "G5",
      "D5", "F#5", "A5", "D6", "C6", "A5", "F#5", "D5", "B4", "D#5", "F#5", "B5", "A5", "F#5", "D#5", "B4"] * 2, "music_boss", bass_oct=1)


# ---------------------------------------------------------------- catch jingle (original 8-bit fanfare, ~2.3 s)
def catch_jingle():
    step = 0.11
    lead = notes([N("C6"), 0, N("G5"), N("C6"), N("E6"), N("D6"), N("E6"), N("G6"), N("F6"), N("A6"), N("G6"), 0], step, "square", 4, 0.55)
    harm = notes([N("E5"), 0, N("E5"), N("G5"), N("C6"), N("B5"), N("C6"), N("E6"), N("D6"), N("F6"), N("E6"), 0], step, "square", 5, 0.28)
    bass = notes([N("C3"), 0, 0, 0, N("G3"), 0, 0, 0, N("F3"), 0, N("G3"), 0], step, "tri", 2, 0.7)
    hold = 0.75   # held final chord with a gentle vibrato
    tt = t(hold)
    vib = 1 + 0.006 * np.sin(2 * np.pi * 6 * tt)
    chord = sum(np.sign(np.sin(2 * np.pi * np.cumsum(np.full_like(tt, f) * vib) / SR)) * g for f, g in ((N("C7"), 0.35), (N("G6"), 0.22), (N("E6"), 0.2)))
    chord += np.sin(2 * np.pi * np.cumsum(np.full_like(tt, N("C3")) * vib) / SR) * 0.6
    chord *= np.exp(-tt * 2.2)
    sparkle = mix(*[at(tone(f, 0.12, "sine", 30) * 0.25, d) for f, d in ((N("C8"), 0.05), (N("G7"), 0.2), (N("E8"), 0.35))])
    head = mix(lead, harm, bass)
    return mix(head, at(mix(chord, sparkle), step * 12))


if __name__ == "__main__" and "--only-jingle" not in __import__("sys").argv:
    save("catch_jingle", catch_jingle(), 0.6)


# ---------------------------------------------------------------- boss and legend themes
# Every legend and boss has its own theme whose mood matches it (the series' habit: grand brass and drums for
# mighty ones, flowing harp-like arpeggios in a lilting 3/4 for graceful ones, low chromatic riffs and pounding
# drums for menacing ones, light staccato for playful mythicals). All melodies are original.
# A theme = a 2-bar intro (stabs + timpani, or a soft swell) and a 16-bar loop: the theme's 2-bar motif carried
# over its chord progression, lifted an octave with an inverted tail in the B half.
# Writes music_<x>.wav (intro + loop) and music_<x>_loop.wav (loop only; Sfx plays it after the first pass).
SCALES = {"minor": [0, 2, 3, 5, 7, 8, 10], "harmonic": [0, 2, 3, 5, 7, 8, 11], "phrygian": [0, 1, 3, 5, 7, 8, 10],
          "dorian": [0, 2, 3, 5, 7, 9, 10], "major": [0, 2, 4, 5, 7, 9, 11], "lydian": [0, 2, 4, 6, 7, 9, 11]}
KEYS = {"C": 0, "C#": 1, "D": 2, "Eb": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "Ab": 8, "A": 9, "Bb": 10, "B": 11}
T = "-"   # tie: hold the previous note


def osc(f, sec, shape, duty=0.5):
    tt = t(sec)
    ph = (f * tt) % 1.0
    if shape == "saw":
        return 2 * ph - 1
    if shape == "pulse":
        return np.where(ph < duty, 1.0, -1.0)
    if shape == "tri":
        return 2 * np.abs(2 * ph - 1) - 1
    if shape == "flute":
        return np.sin(2 * np.pi * f * tt) + 0.25 * np.sin(4 * np.pi * f * tt)
    if shape == "bell":
        return np.sin(2 * np.pi * f * tt) * 0.7 + np.sin(2 * np.pi * f * 2.76 * tt) * 0.3 * np.exp(-tt * 6)
    if shape == "piano":
        return (np.sin(2 * np.pi * f * tt) + 0.5 * np.sin(4 * np.pi * f * tt) + 0.22 * np.sin(6 * np.pi * f * tt) + 0.1 * np.sin(8 * np.pi * f * tt)) * np.exp(-tt * 3.5) * np.minimum(1, tt * 400)
    if shape == "harp":
        return (np.sin(2 * np.pi * f * tt) + 0.4 * np.sin(4 * np.pi * f * tt)) * np.exp(-tt * 5)
    return np.sign(np.sin(2 * np.pi * f * tt))


MOODS = {
 # drums: none / soft / full / heavy;  intro: stabs / swell
 "menacing": dict(lead="saw", oct=4, double=True, bass="gallop", pad="organ", arps=None, drums="heavy", intro="stabs", meter=4, legato=False, trem=False),
 "grand":    dict(lead="saw", oct=5, double=True, bass="octave", pad="saw", arps="bell", drums="full", intro="stabs", meter=4, legato=False, trem=False),
 "heroic":   dict(lead="square", oct=5, double=True, bass="octave", pad="saw", arps="bell", drums="full", intro="stabs", meter=4, legato=False, trem=False),
 "graceful": dict(lead="flute", oct=5, double=False, bass="waltz", pad="organ", arps="harp", drums="soft", intro="swell", meter=3, legato=True, trem=False),
 "eerie":    dict(lead="pulse", oct=5, double=False, bass="drone", pad="organ", arps="bell", drums="soft", intro="swell", meter=3, legato=True, trem=True),
 "playful":  dict(lead="square", oct=5, double=False, bass="bounce", pad="saw", arps="bell", drums="full", intro="swell", meter=4, legato=False, trem=False),
 "frantic":  dict(lead="pulse", oct=5, double=True, bass="gallop", pad="saw", arps=None, drums="heavy", intro="stabs", meter=4, legato=False, trem=False, ostinato=True),
 # the big trainer battles: a solo piano riff opens, keeps running under strings and a brass melody
 "champion": dict(lead="saw", oct=5, double=True, bass="octave", pad="saw", arps=None, drums="heavy", intro="piano", meter=4, legato=False, trem=False, piano=True),
 "primeval": dict(lead="square", oct=4, double=True, bass="drive", pad="organ", arps=None, drums="heavy", intro="stabs", meter=4, legato=False, trem=False, ostinato=True),
}


def theme(name, key, mode, bpm, prog, motif, mood, **over):
    m = dict(MOODS[mood]); m.update(over)
    sc, root, meter = SCALES[mode], KEYS[key], m["meter"]
    epb = meter * 2                      # eighths per bar
    assert len(motif) == epb * 2, (name, len(motif), epb * 2)
    def freq(deg, o):
        semi = 1 if (deg % 1) else 0     # x.5 = a chromatic step up
        deg = int(np.floor(deg))
        o += deg // 7
        return 440.0 * 2 ** ((root + sc[deg % 7] + semi - 9) / 12 + (o - 4))
    beat = 60 / bpm
    e = beat / 2
    bar = meter * beat
    pr_riff = m.get("riff", [7, 4, 2, 0, 2, 4, 7, 9])   # the piano figure, in scale steps over the chord
    def render(bars, intro):
        total = int(SR * bar * bars)
        out = np.zeros(total + SR * 3)
        def put(x, sec, g=1.0):
            s = int(SR * sec)
            out[s:s + len(x)] += x * g
        for b in range(bars):
            t0 = b * bar
            d = prog[0] if intro else prog[b % len(prog)]
            chord = [freq(d, 3), freq(d + 2, 3), freq(d + 4, 3)]
            for f in chord:   # pad
                if m["pad"] == "organ":
                    x = sum(np.sin(2 * np.pi * f * h * t(bar)) / h for h in (1, 2, 3, 4))
                else:
                    x = (osc(f * 1.003, bar, "saw") + osc(f * 0.997, bar, "saw")) * 0.5
                put(lp(fade(x, 0.12 if m["intro"] == "swell" else 0.06, 0.15), 1800), t0, 0.07 if not intro or m["intro"] == "stabs" else 0.07 * (b + 1) / 2)
            dr = m["drums"]
            for k in range(epb):   # drums
                s = t0 + k * e
                if dr == "none":
                    break
                if dr != "soft" or k % 2 == 0:
                    put(hp(noise(0.04), 7000) * np.exp(-t(0.04) * 70), s, 0.05 if dr == "soft" else 0.10)
                kick = (k == 0) if dr == "soft" else (k % 4 == 0 or (dr == "heavy" and k % 4 == 3 and b % 2))
                if kick:
                    put(sweep(160, 40, 0.18, "sine") * np.exp(-t(0.18) * 16), s, 0.5 if dr == "soft" else 0.8)
                if dr in ("full", "heavy") and k % 4 == 2:
                    put(bp(noise(0.16), 900, 5000) * np.exp(-t(0.16) * 18), s, 0.38 if dr == "heavy" else 0.3)
            if dr == "heavy" and b % 4 == 3 and not intro:
                for j, f in enumerate((220, 180, 150, 120)):
                    put(sweep(f, f * 0.6, 0.12, "sine") * np.exp(-t(0.12) * 14), t0 + (meter - 1) * beat + j * e / 2, 0.5)
            if intro:
                if m["intro"] == "stabs":
                    for hit in ((0, 1.5, 3) if b == 0 else (0, 0.75, 1.5, 2.25, 3, 3.5)):
                        if hit >= meter:
                            continue
                        for f in chord:
                            put(fade(osc(f * 2, 0.22, "saw"), 0.003, 0.08), t0 + hit * beat, 0.12)
                        put(sweep(90, 60, 0.5, "sine") * np.exp(-t(0.5) * 6), t0 + hit * beat, 0.8)
                elif m["intro"] == "piano":   # solo piano: the riff alone, then with a low octave
                    for k in range(epb * 2):
                        pat = pr_riff[k % len(pr_riff)]
                        put(fade(osc(freq(d + pat, 5), e * 0.9, "piano"), 0.001, 0.03), t0 + k * e / 2, 0.22)
                        if b == 1 and k % 4 == 0:
                            put(fade(osc(freq(d, 2), e * 1.8, "piano"), 0.001, 0.05), t0 + k * e / 2, 0.3)
                else:   # swell: a rising harp glissando
                    for k in range(epb * 2):
                        f = freq(d + k, 4 + b)
                        put(fade(osc(f, e, "harp"), 0.002, 0.03), t0 + k * e / 2, 0.10)
                continue
            for k in range(epb):   # bass
                f = freq(d, 2)
                bs = m["bass"]
                if bs == "gallop":
                    hits = [(0, e * 0.5, f), (e * 0.5, e * 0.25, f), (e * 0.75, e * 0.25, f)] if k % 2 == 0 else [(0, e * 0.9, f)]
                elif bs == "octave":
                    hits = [(0, e * 0.9, f * (2 if k % 2 else 1))]
                elif bs == "waltz":   # oom-pah-pah
                    hits = [(0, beat * 0.9, f)] if k == 0 else ([(0, e * 0.8, freq(d + 4, 3))] if k in (2, 4) else [])
                elif bs == "drone":
                    hits = [(0, bar * 0.98, f)] if k == 0 else []
                elif bs == "bounce":
                    hits = [(0, e * 0.5, f if k % 2 == 0 else freq(d + 4, 2))]
                else:
                    hits = [(0, e * 0.9, f)]
                for (dt, ln, ff) in hits:
                    put(fade(lp(osc(ff, ln, "tri" if bs in ("waltz", "drone", "bounce") else "saw"), 900), 0.004, 0.03), t0 + k * e + dt, 0.34)
            half = (b // 8) % 2
            k = 0
            while k < epb:   # lead
                deg = motif[(b % 2) * epb + k]
                if deg is None or deg == T:
                    k += 1
                    continue
                ln = 1
                while k + ln < epb and motif[(b % 2) * epb + k + ln] == T:
                    ln += 1
                pivot = motif[(b % 2) * epb + epb // 2 - 1]
                if half and k >= epb // 2 and isinstance(pivot, (int, float)):
                    deg = pivot - (deg - pivot)
                f = freq(deg + d, m["oct"] + half)
                dur = e * ln * (0.98 if m["legato"] else 0.85)
                env = np.exp(-t(dur) * (0.8 if m["legato"] else 2.5))
                x = osc(f, dur, m["lead"], 0.25) * env
                vib = np.sin(2 * np.pi * 5.5 * t(dur)) * (0.6 if m["legato"] else 0.2)
                x = x * (1 + 0.01 * vib)
                if m["trem"]:
                    x = x * (0.75 + 0.25 * np.sin(2 * np.pi * 7 * t(dur)))
                if m["double"]:
                    x = x + osc(f / 2, dur, m["lead"], 0.25) * env * 0.6
                put(fade(x, 0.01 if m["legato"] else 0.003, 0.04), t0 + k * e, 0.15)
                k += ln
            if m.get("piano"):   # the piano riff keeps running under the band
                for k in range(epb * 2):
                    put(fade(osc(freq(d + pr_riff[k % len(pr_riff)], 5), e * 0.9, "piano"), 0.001, 0.03), t0 + k * e / 2, 0.11)
            if m.get("ostinato"):   # a driving low sixteenth riff under everything (the mechanical, ancient feel)
                for k in range(epb * 2):
                    f = [freq(d, 3), freq(d, 3), freq(d + 4, 3), freq(d + 7, 3)][k % 4]
                    put(fade(osc(f, e / 2 * 0.8, "square") * np.exp(-t(e / 2 * 0.8) * 9), 0.002, 0.01), t0 + k * e / 2, 0.05)
            if m["arps"]:
                for k in range(epb * 2):
                    f = [freq(d, 6), freq(d + 2, 6), freq(d + 4, 6), freq(d + 7, 6)][k % 4 if m["arps"] != "harp" else [0, 1, 2, 3, 2, 1][k % 6]]
                    put(fade(osc(f, e * (1.6 if m["arps"] == "harp" else 0.45), m["arps"]), 0.002, 0.03), t0 + k * e / 2, 0.07 if m["arps"] == "harp" else 0.05)
        return lp(out[:total], 8000)
    intro = render(2, True)
    loop = render(16, False)
    save(name, np.concatenate([intro, loop]), 0.55)
    save(name + "_loop", loop, 0.55)


THEMES = {
 # ---- legends and mythicals (one each, mood from what they are)
 "music_legend_pyrrhosk":  ("C#", "phrygian", 138, [0, 1, 0, 6, 5, 1, 0, 4], [0, T, 1, 0, 3, T, 1, 0.5, 0, 0, 1, 3, 4.5, 4, 1, T], "menacing"),
 "music_legend_morrowisp": ("A", "harmonic", 112, [0, 3, 5, 4, 0, 6, 5, 4], [4, T, T, 5, 4, 1, 2, T, T, 3, 4, None], "eerie"),
 "music_legend_fulgaron":  ("E", "minor", 176, [0, 5, 6, 4, 0, 5, 3, 6], [0, 0, 7, 0, 6, 0, 4, 5, 0, 0, 7, 0, 9, 7, 6, 4], "frantic"),
 "music_legend_sarcolith": ("C", "minor", 108, [0, 6, 5, 4, 0, 3, 5, 4], [0, T, 0, 2, 3, T, 2, 0, 4, T, 3, 2, 0, T, -1, T], "primeval"),
 "music_legend_thalassyr": ("B", "dorian", 120, [0, 3, 5, 4, 0, 3, 6, 4], [4, T, 2, 4, 7, T, 6, T, 4, 2, 3, T], "graceful", dict(lead="flute")),
 "music_legend_aurelith":  ("Eb", "lydian", 136, [0, 1, 5, 4, 0, 1, 3, 4], [0, 4, 7, T, 9, 7, 4, 3, 1, 4, 8, 7, 6, 4, 7, T], "grand", dict(pad="organ")),
 "music_legend_elderbough":("G", "lydian", 100, [0, 1, 0, 4, 5, 1, 3, 4], [2, T, 4, 5, 4, 2, 1, T, 2, 1, 0, T], "graceful", dict(drums="none")),
 "music_legend_echo":      ("F#", "harmonic", 124, [0, 5, 0, 4, 0, 5, 1, 4], [4, 3, 4, None, 7, 6, 7, None, 6, 4, 3, 1], "eerie", dict(lead="bell", trem=False)),
 "music_legend_nyxaurel":  ("D", "harmonic", 166, [0, 0, 5, 4, 0, 1, 5, 4], [0, 0, 3, 0, 4.5, 4, 3, 1, 0, 0, 3, 0, 6, 5, 4, 3], "menacing", dict(oct=5)),
 "music_legend_aeonyx":    ("Ab", "minor", 116, [0, 5, 6, 4, 0, 3, 5, 4], [0, T, 4, T, 3, 2, 3, 4, 7, T, 6, 4, 3, T, 4, T], "primeval", dict(arps="bell")),
 "music_legend_cryodon":   ("B", "phrygian", 134, [0, 1, 6, 0, 5, 1, 0, 4], [0, 0, 1, 0, 4, 3, 1, T, 0, 0, 1, 3, 4.5, 5, 4, T], "menacing"),
 "music_legend_voltaptera":("E", "harmonic", 174, [0, 5, 3, 4, 0, 5, 1, 4], [7, 4, 0, 4, 7, 9, 7, 4, 6, 4, 2, 4, 6, 7, 6, 4], "frantic"),
 "music_legend_zenithar":  ("D", "major", 156, [0, 4, 5, 3, 0, 4, 1, 4], [0, 2, 4, 7, T, 6, 4, 6, 7, 9, 11, 9, 7, T, 4, T], "heroic"),
 "music_legend_zenithar_ascended": ("Eb", "lydian", 160, [0, 1, 5, 4, 3, 1, 5, 4], [7, T, 11, T, 9, 7, 4, 7, 8, T, 7, 4, 6, 4, 2, T], "grand"),
 "music_legend_meteorath": ("F", "phrygian", 150, [0, 1, 6, 5, 0, 1, 3, 4], [0, 7, 6, 4, 1, T, 0, T, 0, 7, 8, 7, 4.5, 4, 1, T], "menacing", dict(arps="bell", oct=5)),
 "music_legend_origenix":  ("F", "major", 132, [0, 3, 4, 0, 5, 3, 1, 4], [4, 5, 7, T, 4, 2, 0, T, 2, 4, 5, 4, 2, 1, 2, None], "playful"),
 "music_legend_nacrelle":  ("F#", "lydian", 112, [0, 1, 5, 3, 0, 1, 4, 4], [4, T, 6, 7, T, 9, 7, T, 4, 3, 2, T], "graceful", dict(lead="flute")),
 # ---- bosses
 "music_champion":   ("E", "minor", 168, [0, 5, 3, 6, 0, 5, 1, 4], [7, T, 4, 7, 9, T, 7, 4, 6, T, 4, 2, 4, T, T, None], "champion", dict(riff=[7, 4, 0, 4, 9, 7, 4, 2])),
 "music_council":    ("F", "harmonic", 152, [0, 3, 4, 0, 5, 1, 4, 4], [4, T, 7, 6, 4, 3, 1, 3, 4, T, 2, 3, 4, 6, 7, T], "champion", dict(pad="organ", riff=[4, 2, 0, -1, 0, 2, 4, 7])),
 "music_warden":     ("A", "minor", 160, [0, 5, 6, 4, 0, 3, 6, 4], [0, 2, 4, T, 7, 6, 4, 2, 4, T, 6, 7, 9, T, 7, T], "champion", dict(lead="square", riff=[0, 4, 7, 4, 2, 4, 7, 9], drums="full")),
 "music_talon_boss": ("C#", "harmonic", 172, [0, 0, 5, 4, 0, 0, 1, 4], [0, 0, 3, 0, 4, 0, 3, 1, 0, 0, 3, 0, 6, 5, 4, 3], "frantic"),
 "music_hale":       ("Bb", "harmonic", 140, [0, 5, 3, 4, 0, 1, 5, 4], [4, T, 7, 6, 4, 3, 4, T, 5, T, 4, 3, 1, 3, 4, T], "menacing", dict(lead="square", oct=5, arps="bell")),
 "music_tower_boss": ("G", "minor", 158, [0, 6, 5, 6, 0, 3, 4, 4], [0, 4, 3, 4, 7, 4, 3, 1, 2, 3, 4, 6, 7, 6, 4, 2], "heroic"),
}

if __name__ == "__main__" and "--only-jingle" not in __import__("sys").argv:
    for nm, spec in THEMES.items():
        k, md, bpm, pr, mo, mood = spec[:6]
        theme(nm, k, md, bpm, pr, mo, mood, **(spec[6] if len(spec) > 6 else {}))


# ---------------------------------------------------------------- shiny sparkle (a shiny critter appears)
def shiny_sparkle():
    tw = [(N("E7"), 0.0), (N("B7"), 0.06), (N("G#7"), 0.12), (N("E8"), 0.18), (N("B7"), 0.30), (N("E8"), 0.36)]
    parts = [at(tone(f, 0.35, "sine", 12) * (0.5 + 0.3 * (i % 2)), d) for i, (f, d) in enumerate(tw)]
    shimmer = at(hp(noise(0.5), 9000) * np.exp(-t(0.5) * 7) * 0.12, 0.05)
    return mix(*parts, shimmer)


if __name__ == "__main__" and "--only-jingle" not in __import__("sys").argv:
    save("shiny_sparkle", shiny_sparkle(), 0.5)
