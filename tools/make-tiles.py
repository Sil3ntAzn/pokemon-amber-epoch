"""Procedural 16x16 pixel tiles for the overworld, drawn by code (seamless and original), v2 (2026-12-12).

Writes:
  game/art/world/tiles.png   one row of 16x16 tiles (base tiles, their variants and animation frames)
  game/art/world/edges.png   one row of 16x16 RGBA overlay pieces: shorelines, grass/snow/ash/sand fringes, cliff lips and faces
  game/world/tiles.json      legend, tile order, variants, animation frames and the edge rules world.gd uses

The look aims at the classic handheld monster-game overworld: soft terrain edges, foam shorelines, cliffs with a lit lip
and a dark face, water with depth and moving light, tufted grass, pebbled paths. Tile names used by maps never change,
so maps keep working. v1 is kept in tools/raw/make-tiles_v1.py.
"""
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "game"
S = 16
TAU = math.tau


def hexc(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float32)


def solid(c):
    return np.zeros((S, S, 3), np.float32) + hexc(c)


def tnoise(seed, freqs=((1, 2), (2, 1), (2, 3), (3, 2))):
    """Seamless (tileable) smooth noise in [-1, 1] from integer-frequency sines."""
    r = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:S, 0:S] / S
    a = np.zeros((S, S), np.float32)
    for fx, fy in freqs:
        a += np.sin(TAU * (fx * xx + fy * yy) + r.random() * TAU)
    return a / max(1e-6, np.abs(a).max())


def shade(c1, c2, seed, k=0.5, speck=0.12, speck_col=None):
    """Two-colour ground: smooth blotches between c1 and c2 plus single-pixel specks."""
    n = (tnoise(seed) + 1) / 2
    a = hexc(c1) * (1 - n[..., None] * k) + hexc(c2) * (n[..., None] * k)
    r = np.random.default_rng(seed + 99)
    m = r.random((S, S)) < speck
    if speck_col:
        a[m] = hexc(speck_col)
    else:
        a[m] = a[m] * 0.92
    return a


def put(a, pts, col):
    for (x, y) in pts:
        a[y % S, x % S] = hexc(col)


# ------------------------------------------------------------------ base tiles
T = {}


def grass_tile(seed, base="#5eb24c", dark="#3c8434", light="#84d668", tufts=6, flowers=None):
    a = shade(base, "#52a242", seed, 0.55, 0.06, "#6ec25a")
    r = np.random.default_rng(seed)
    for _ in range(tufts):     # crisp Gen 4/5 Poké-valley fern & clover tufts
        x, y = int(r.integers(1, S - 2)), int(r.integers(2, S - 1))
        put(a, [(x, y), (x + 2, y)], dark)
        put(a, [(x + 1, y + 1)], dark)
        put(a, [(x, y - 1), (x + 2, y - 1)], light)
    for (x, y, c1, c2) in flowers or []:
        put(a, [(x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)], c1)
        put(a, [(x, y)], "#fff8dc")
        put(a, [(x + 1, y + 2)], c2)
    return a


T["grass"] = grass_tile(1)
T["grass2"] = grass_tile(4, base="#56a846", tufts=8)
FL = [(3, 3, "#ff9e3b", "#2f7028"), (11, 9, "#ffe866", "#2f7028"), (6, 12, "#ff6870", "#2f7028"), (12, 2, "#ff9e3b", "#2f7028")]
T["flowers"] = grass_tile(5, flowers=FL, tufts=3)
T["flowers_b"] = grass_tile(5, flowers=[(x + (1 if i % 2 else 0), y, c1, c2) for i, (x, y, c1, c2) in enumerate(FL)], tufts=3)
T["grass_v1"] = grass_tile(2, tufts=5)
T["grass_v2"] = grass_tile(3, tufts=7)
T["grass_v3"] = grass_tile(6, tufts=4, flowers=[(9, 6, "#ffe866", "#2f7028")])


def tall_grass(seed, sway, base, mid, light, dark, outline):
    """Rounded clumps of blades in a staggered 2x2 layout (2 frames: the tips lean one pixel).
    Each clump is a dome of blades, lit on the tips, dark at the roots, with a soft outline under it and gaps between clumps."""
    a = shade(base, dark, seed, 0.5, 0.0)
    prof = [3, 6, 7, 5, 7, 6, 4]          # blade heights across a clump: pointed tips, not a flat row
    for (ox, oy) in ((0, 0), (8, 0), (4, 8), (12, 8)):
        for k, h in enumerate(prof):
            x = (ox + k) % S
            bottom = oy + 7
            for j in range(h):
                y = bottom - j
                xx = (x + (sway if j >= h - 2 else 0)) % S
                col = light if j >= h - 2 else (mid if j >= 2 else dark)
                if k == 0 and j < h - 2:
                    col = dark
                a[y % S, xx] = hexc(col)
            if 1 <= k <= 5:
                a[(bottom + 1) % S, x] = hexc(outline)
    return a


for i in (0, 1):
    T[f"tallgrass{i}"] = tall_grass(7, i, "#287430", "#42a442", "#86de68", "#1d5824", "#123816")


def path_tile(seed, c1="#dfc088", c2="#cfb076", peb="#9e7a48", hi="#f2dab0", n=5):
    a = shade(c1, c2, seed, 0.7, 0.05)
    r = np.random.default_rng(seed)
    for _ in range(n):
        x, y = int(r.integers(0, S)), int(r.integers(0, S))
        put(a, [(x, y)], peb)
        put(a, [(x, y - 1)], hi)
    return a


T["path"] = path_tile(9)
T["path_v1"] = path_tile(10, n=4)
T["path_v2"] = path_tile(11, n=8)
T["sand"] = path_tile(12, "#eedca4", "#e2cc90", "#d0b478", "#fbf0c8", 5)
T["sand_v1"] = path_tile(13, "#eedca4", "#e2cc90", "#d0b478", "#fbf0c8", 3)


def water_tile(f, deep="#267cd0", mid="#389ce6", light="#8ee0ff", n=4):
    """Water with moving light: two crossing wave bands that slide each frame (n frames loop seamlessly)."""
    yy, xx = np.mgrid[0:S, 0:S]
    ph = f / n * TAU
    w1 = np.sin(TAU * (xx / S * 1 + yy / S * 2) + ph)
    w2 = np.sin(TAU * (xx / S * 2 - yy / S * 1) - ph + 1.3)
    v = ((w1 + w2) / 2 + 1) / 2
    a = hexc(deep) * (1 - v[..., None] * 0.6) + hexc(mid) * (v[..., None] * 0.6)
    soft = hexc(mid) * 0.5 + hexc(light) * 0.5
    a[(w1 > 0.72) & (w2 > -0.1)] = soft                # a soft ripple band
    a[(w1 > 0.9) & (w2 > 0.35)] = hexc(light)          # brighter crests, fewer of them
    a[(w1 > 0.985) & (w2 > 0.8)] = hexc("#ffffff")     # the odd sparkle
    return a


for i in range(4):
    T[f"water{i}"] = water_tile(i)

fw = solid("#b07a4a")
for y in range(0, S, 4):
    fw[y] = hexc("#8a5a34")
    fw[y + 1] = hexc("#c08a56")
for y in range(S):
    fw[y, (y // 4 * 7) % S] = hexc("#8a5a34")
T["floor"] = fw
T["wall"] = shade("#e9dcc0", "#dccdae", 13, 0.5, 0.05)
T["wall"][12:] = hexc("#a87850")
T["wall"][11] = hexc("#7a5434")
T["walltop"] = shade("#5a3c28", "#4a3020", 14, 0.5, 0.05)
rug = solid("#b8443c")
rug[2:14, 2:14] = hexc("#d6604f")
rug[6:10, 6:10] = hexc("#f0c060")
T["rug"] = rug
fe = T["grass"].copy()
fe[5:7, :] = hexc("#b0804a")
fe[9:11, :] = hexc("#b0804a")
fe[7, :] = hexc("#6a4424")
fe[11, :] = hexc("#6a4424")
fe[3:14, 2:4] = hexc("#8a5a34")
fe[3:14, 12:14] = hexc("#8a5a34")
fe[3, 2:4] = hexc("#c89a66")
fe[3, 12:14] = hexc("#c89a66")
fe[14, 1:5] = hexc("#3c7a30")
fe[14, 11:15] = hexc("#3c7a30")
T["fence"] = fe


def hedge_tile(seed):
    a = shade("#2f7a34", "#3a8a3c", seed, 0.7, 0.0)
    r = np.random.default_rng(seed)
    for _ in range(26):
        x, y = int(r.integers(0, S)), int(r.integers(0, 12))
        put(a, [(x, y)], "#56aa4e")
        put(a, [(x, y + 1)], "#225e26")
    a[12:] = hexc("#1f5523")
    a[12] = hexc("#2a6a2c")
    a[15] = hexc("#163c18")
    return a


T["hedge"] = hedge_tile(15)
st = solid("#a9a9b4")
for y in (0, 8):
    st[y] = hexc("#7a7a88")
    st[y + 1] = hexc("#c4c4ce")
for x in (0, 8):
    st[0:8, x] = hexc("#7a7a88")
    st[8:16, (x + 4) % S] = hexc("#7a7a88")
T["stone"] = st
cr = shade("#8a5a34", "#7a4c2a", 16, 0.5, 0.05)
for x in range(1, S, 4):
    for y in range(2, S - 1, 4):
        put(cr, [(x, y), (x + 1, y)], "#6fbf3a")
        put(cr, [(x, y - 1)], "#a0e070")
        put(cr, [(x + 1, y + 1)], "#4a8a2a")
T["crops"] = cr
T["void"] = solid("#0b0c1c")
mat = T["floor"].copy()
mat[4:12, 2:14] = hexc("#5a7ab8")
mat[4, 2:14] = hexc("#7a9ad8")
T["mat"] = mat
stairs = solid("#8a5a34")
for y in range(0, S, 4):
    stairs[y] = hexc("#5a3a20")
    stairs[y + 1] = hexc("#b0804a")
T["stairs"] = stairs


# ---- island tiles
def bricks(c1, c2, c3, seed, rows=4, hi=None):
    a = shade(c1, c2, seed, 0.5, 0.04)
    for y in range(0, S, rows):
        a[y] = hexc(c3)
        if hi:
            a[(y + 1) % S] = hexc(hi)
    for y in range(S):
        a[y, ((y // rows) % 2) * (S // 2)] = hexc(c3)
    return a


T["ash"] = shade("#6e5a50", "#7a665a", 20, 0.6, 0.08, "#5a4840")
T["ash2"] = T["ash"].copy()
put(T["ash2"], [(3, 5), (4, 4), (10, 11), (11, 10), (12, 11)], "#9a7a5a")
for i in (0, 1):
    T[f"ashgrass{i}"] = tall_grass(23, i, "#6a3e26", "#a8683a", "#d8944a", "#4a2c1a", "#2e1a10")


def boulder(c1, c2, hi, lo, seed, n=5):
    """Seamless rocky ground: lumpy stones lit from the top left."""
    r = np.random.default_rng(seed)
    a = shade(c1, c2, seed, 0.6, 0.0)
    for _ in range(n):
        cx, cy, rad = int(r.integers(0, S)), int(r.integers(0, S)), int(r.integers(3, 6))
        for y in range(S):
            for x in range(S):
                dx = (x - cx + S // 2) % S - S // 2
                dy = (y - cy + S // 2) % S - S // 2
                dd = dx * dx + dy * dy
                if dd <= rad * rad:
                    a[y, x] = hexc(c1) * 1.05
                    if dd > (rad - 1.2) ** 2:
                        a[y, x] = hexc(hi) if (dx + dy) < 0 else hexc(lo)
    return a


T["rock"] = boulder("#8a786c", "#7c6c62", "#b4a294", "#4e403a", 24)
for i in (0, 1):
    T[f"lava{i}"] = water_tile(i * 2, deep="#c8401a", mid="#ec6a1e", light="#ffd24a")
T["basalt"] = bricks("#45404c", "#4e4856", "#2a2630", 26, hi="#5e5868")
T["cavewall"] = boulder("#4a4048", "#40383f", "#6a5e68", "#241e24", 27)
bw = solid("#9a7448")
for y in range(0, S, 4):
    bw[y] = hexc("#5e4228")
    bw[y + 1] = hexc("#bc925e")
for y in range(S):
    bw[y, 7 if (y // 4) % 2 else 15] = hexc("#6e4e30")
put(bw, [(3, 2), (11, 6), (4, 10), (12, 14)], "#4a321c")
T["boardwalk"] = bw
for i in (0, 1):
    T[f"bog{i}"] = water_tile(i * 2, deep="#2e4c3c", mid="#3a5a46", light="#4e705a")
T["mud"] = shade("#5e4c36", "#4e402c", 30, 0.7, 0.08, "#6e5a40")
for i in (0, 1):
    T[f"reeds{i}"] = tall_grass(31, i, "#3e5a36", "#6a8a46", "#a8c06a", "#2e4228", "#1c2a18")
T["pavement"] = bricks("#8f7e6c", "#9c8a76", "#645648", 32, 8, hi="#b2a08c")
mt = solid("#5a4d42")
mt[0] = hexc("#3a3028")
mt[:, 0] = hexc("#3a3028")
mt[1, 1:] = hexc("#7a6a5a")
for (x, y) in [(3, 3), (12, 3), (3, 12), (12, 12)]:
    mt[y, x] = hexc("#d4a45a")
    mt[y + 1, x] = hexc("#2e241c")
T["metal"] = mt
nw = shade("#362b26", "#42342e", 33, 0.5, 0.0)
nw[6:8] = hexc("#f4a636")
nw[5] = hexc("#b06820")
nw[12:] = hexc("#221916")
T["neonwall"] = nw
T["dune"] = shade("#e8c67c", "#d6b066", 34, 0.8, 0.06, "#f4dc9c")
for i in (0, 1):
    T[f"dunegrass{i}"] = tall_grass(35, i, "#c8a860", "#a8a04a", "#d4cc6a", "#8a7a3a", "#5a4e22")
T["sandstone"] = bricks("#c89a5a", "#d2a666", "#8a643a", 36, hi="#e4bc80")
T["snow"] = shade("#f2f7fc", "#dfe9f4", 37, 0.8, 0.05, "#ffffff")
T["snow_v1"] = shade("#f2f7fc", "#dfe9f4", 41, 0.8, 0.07, "#cddbea")
for i in (0, 1):
    T[f"snowgrass{i}"] = tall_grass(38, i, "#d6e2ec", "#7a9a8a", "#b4d0c4", "#5a7a6a", "#3a5448")
ic = shade("#a8d8f0", "#bce4f8", 39, 0.6, 0.0)
for k in range(3, 10):
    ic[k, k + 2] = hexc("#f0fbff")
    ic[k + 4, k - 2] = hexc("#e0f4ff")
T["ice"] = ic
T["icewall"] = boulder("#7ab0d0", "#6ea6c8", "#e0f4ff", "#3a6a8a", 40)
br = solid("#a87a4a")
for x in range(0, S, 4):
    br[:, x] = hexc("#6a4a2a")
    br[:, x + 1] = hexc("#c4965e")
br[0] = hexc("#5a3a20")
br[15] = hexc("#3a2410")
br[1] = hexc("#7a5434")
T["bridge"] = br
cm = T["rock"].copy()
for y in range(S):
    for x in range(S):
        dx = (x - 7.5) / 7.0
        dy = (y - 15.0) / 13.0
        dd = dx * dx + dy * dy
        if dd < 1.0:
            cm[y, x] = hexc("#0e080c") if dd < 0.7 else (hexc("#2e2420") if dd < 0.85 else hexc("#5a4a42"))
T["cavemouth"] = cm

# ------------------------------------------------------------------ edge overlays (RGBA, drawn on top of the base tile)
E = {}


def blank():
    return np.zeros((S, S, 4), np.float32)


def rot(a, side):
    """Pieces are drawn for the north side (the neighbour above) and rotated for e, s, w."""
    return np.rot90(a, {"n": 0, "w": 1, "s": 2, "e": 3}[side]).copy()


def corner(a, which):
    """Corner pieces are drawn for the north-west corner and rotated."""
    return np.rot90(a, {"nw": 0, "sw": 1, "se": 2, "ne": 3}[which]).copy()


def mk_fringe(name, cols, seed, depth=4):
    """A soft terrain (grass, snow, ash, sand) spilling a ragged edge over a lower neighbour, with a thin shadow."""
    r = np.random.default_rng(seed)
    top = blank()
    for x in range(S):
        h = max(1, min(depth + 1, depth - 1 + int(r.integers(-1, 2)) + (1 if x % 5 == 2 else 0)))
        for y in range(h):
            top[y, x, :3] = hexc(cols["fill"] if y < h - 1 else cols["edge"])
            top[y, x, 3] = 255
        top[h, x, :3] = hexc(cols["shadow"])
        top[h, x, 3] = 110
    for x in range(1, S, 4):
        top[0, x, :3] = hexc(cols["light"])
    cor = blank()
    for y in range(S):
        for x in range(S):
            d = x * x + y * y
            if d <= (depth + 0.5) ** 2:
                cor[y, x, :3] = hexc(cols["fill"])
                cor[y, x, 3] = 255
            elif d <= (depth + 1.5) ** 2:
                cor[y, x, :3] = hexc(cols["shadow"])
                cor[y, x, 3] = 110
    for s in "nesw":
        E[f"{name}_{s}"] = rot(top, s)
    for c in ("nw", "ne", "sw", "se"):
        E[f"{name}_{c}"] = corner(cor, c)


mk_fringe("grass", {"fill": "#4d9240", "edge": "#3b7b32", "light": "#6db856", "shadow": "#284c1e"}, 1)
mk_fringe("snow", {"fill": "#f2f7fc", "edge": "#d2deea", "light": "#ffffff", "shadow": "#8aa0b4"}, 2)
mk_fringe("ash", {"fill": "#6e5a50", "edge": "#5e4c44", "light": "#8a7466", "shadow": "#2e2420"}, 3)
mk_fringe("mudf", {"fill": "#5e4c36", "edge": "#4a3a28", "light": "#6e5a40", "shadow": "#1c2a20"}, 5, 3)
mk_fringe("sandf", {"fill": "#eedca4", "edge": "#dcc68c", "light": "#fbf0c8", "shadow": "#a08a5a"}, 4, 3)


def mk_shore(f):
    """On a water tile next to land: a wet sandy lip, then a line of foam that moves in and out (2 frames)."""
    top = blank()
    for x in range(S):
        wob = 1 if (x + f * 3) % 7 < 3 else 0
        for y in range(2 + wob):
            top[y, x] = [*hexc("#d8c08a" if y < 1 + wob else "#b8a070"), 255]
        fy = 2 + wob + f
        top[fy, x] = [*hexc("#ffffff"), 235]
        top[fy + 1, x] = [*hexc("#d8f0ff"), 150 if (x + f) % 3 else 90]
        top[fy + 2, x] = [*hexc("#9fd4ff"), 60]
    cor = blank()
    for y in range(S):
        for x in range(S):
            d = math.hypot(x, y)
            if d < 2.5:
                cor[y, x] = [*hexc("#d8c08a"), 255]
            elif d < 3.5 + f:
                cor[y, x] = [*hexc("#ffffff"), 230]
            elif d < 4.5 + f:
                cor[y, x] = [*hexc("#d8f0ff"), 120]
    for s in "nesw":
        E[f"shore{f}_{s}"] = rot(top, s)
    for c in ("nw", "ne", "sw", "se"):
        E[f"shore{f}_{c}"] = corner(cor, c)


mk_shore(0)
mk_shore(1)

# cliffs, on solid rock-like tiles: a lit lip on the top edge, a dark face on the bottom edge, a drop shadow on the ground below
lip = blank()
lip[0] = [255, 255, 255, 80]
lip[1] = [255, 255, 255, 40]
E["lip"] = lip
face = blank()
for y in range(9, S):
    face[y, :, 3] = 40 + 120 * (y - 9) / 6
for x in range(0, S, 3):
    face[10:15, x, 3] = 150
face[15, :, 3] = 200
E["face"] = face
drop = blank()
for y in range(5):
    drop[y, :, 3] = 110 * (1 - y / 5)
E["drop"] = drop

# ------------------------------------------------------------------ write
names = list(T.keys())
atlas = np.concatenate([T[n] for n in names], axis=1)
(OUT / "art" / "world").mkdir(parents=True, exist_ok=True)
Image.fromarray(np.clip(atlas, 0, 255).astype(np.uint8), "RGB").save(OUT / "art" / "world" / "tiles.png")
enames = list(E.keys())
eatlas = np.concatenate([E[n] for n in enames], axis=1)
Image.fromarray(np.clip(eatlas, 0, 255).astype(np.uint8), "RGBA").save(OUT / "art" / "world" / "edges.png")

legend = {
    ".": ["grass", False], ",": ["grass2", False], "*": ["flowers", False], '"': ["tallgrass0", False, "grass"], "=": ["path", False],
    ":": ["sand", False], "~": ["water0", True], "w": ["floor", False], "#": ["wall", True], "T": ["walltop", True], "r": ["rug", False],
    "f": ["fence", True], "h": ["hedge", True], "s": ["stone", False], "c": ["crops", True], " ": ["void", True], "m": ["mat", False], "S": ["stairs", False],
    # island tiles
    "a": ["ash", False], "A": ["ash2", False], "g": ["ashgrass0", False, "grass"], "R": ["rock", True], "L": ["lava0", True],
    "b": ["basalt", False], "X": ["cavewall", True], "B": ["boardwalk", False], "o": ["bog0", True], "u": ["mud", False],
    "e": ["reeds0", False, "grass"], "p": ["pavement", False], "M": ["metal", False], "N": ["neonwall", True], "d": ["dune", False],
    "D": ["dunegrass0", False, "grass"], "Z": ["sandstone", True], "n": ["snow", False], "G": ["snowgrass0", False, "grass"],
    "i": ["ice", False], "I": ["icewall", True], "k": ["bridge", False],
    "O": ["cavemouth", False], "v": ["basalt", False, "cave"], "y": ["ice", False, "cave"], "x": ["sand", False, "cave"],
}
# animation: base name -> frames, played 4 a second
ANIM = {"tallgrass0": ["tallgrass0", "tallgrass1"], "water0": ["water0", "water1", "water2", "water3"],
        "ashgrass0": ["ashgrass0", "ashgrass1"], "lava0": ["lava0", "lava1"], "bog0": ["bog0", "bog1"],
        "reeds0": ["reeds0", "reeds1"], "dunegrass0": ["dunegrass0", "dunegrass1"],
        "snowgrass0": ["snowgrass0", "snowgrass1"], "flowers": ["flowers", "flowers_b"]}
# variants: picked per cell from its position, so big lawns and roads don't repeat one tile
VARIANTS = {"grass": ["grass", "grass_v1", "grass_v2", "grass", "grass_v1", "grass_v3"], "path": ["path", "path_v1", "path_v2"],
            "sand": ["sand", "sand_v1"], "snow": ["snow", "snow", "snow_v1"]}
EDGES = {
    "_comment": "world.gd builds these overlays when a map loads. water: chars that get a foam shoreline where they meet any char not in "
                "'noshore'. fringe: char -> [piece set, rank]; a cell's piece set spills over any neighbour with a lower rank. "
                "cliff: raised solid chars that get a lit lip on top, a dark face at the bottom and a shadow on the ground below.",
    "water": "~", "noshore": "~kBoLMN#T fhsw",
    "fringe": {".": ["grass", 5], ",": ["grass", 5], "*": ["grass", 5], '"': ["grass", 5], "n": ["snow", 5], "G": ["snow", 5],
               "a": ["ash", 4], "A": ["ash", 4], "g": ["ash", 4], ":": ["sandf", 2], "d": ["sandf", 2], "D": ["sandf", 2],
               "=": ["", 1], "u": ["mudf", 1], "o": ["", 0], "x": ["", 1], "b": ["", 1], "v": ["", 1], "p": ["", 1], "i": ["", 1], "y": ["", 1]},
    "cliff": "RXIZ", "shadow_from": "Bk",
}
(OUT / "world").mkdir(parents=True, exist_ok=True)
(OUT / "world" / "tiles.json").write_text(json.dumps({
    "_comment": "Map legend: char -> [tile name, solid, terrain]. tiles.png holds the tiles in 'order', 16 px each; edges.png the overlay "
                "pieces in 'edge_order'. anim: frames played 4 a second; variants: picked per cell by position; edges: overlay rules. "
                "Built by tools/make-tiles.py.",
    "size": 16, "order": names, "edge_order": enames, "legend": legend,
    "animated": {k: v[1] for k, v in ANIM.items()}, "anim": ANIM, "variants": VARIANTS, "edges": EDGES}, indent=1), encoding="utf-8")
print(len(names), "tiles,", len(enames), "edge pieces")
