"""Packs pixelized animation frames into the horizontal strips the game loads.

Every frame of a character goes into a square cell of the SAME size (the largest
frame decides it), aligned bottom-centre so the feet stay planted between frames.

Usage: python build_sheet.py <frames_dir> <out_dir> <name>
  frames_dir holds <state>_<n>.png files (e.g. walk_1.png, walk_2.png ...)
  writes <out_dir>/<name>_<state>.png for each state, plus prints the cell size.
"""
import re
import sys
from collections import defaultdict
from pathlib import Path

from PIL import Image

frames_dir, out_dir, name = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
groups = defaultdict(list)
for f in frames_dir.glob("*.png"):
    m = re.fullmatch(r"([a-z]+)_(\d+)\.png", f.name)
    if m:
        groups[m.group(1)].append((int(m.group(2)), Image.open(f).convert("RGBA")))
if not groups:
    raise SystemExit(f"No <state>_<n>.png frames in {frames_dir}")

# Standing poses must keep one height: MiniMax sometimes draws a frame bigger or smaller.
# Idle and walk frames (and the standing story actions: talk, phone, read, radio, aim, grief) more than 6% off
# the median idle/walk height are rescaled to it, so nobody shrinks or grows when they start talking.
standing = [im.height for st in ("idle", "walk") for _, im in groups.get(st, [])]
if standing:
    target = sorted(standing)[len(standing) // 2]
    for st in ("idle", "walk", "talk", "phone", "read", "radio", "aim", "grief"):
        fixed = []
        for n, im in groups.get(st, []):
            if abs(im.height - target) > 0.06 * target:
                k = target / im.height
                im = im.resize((max(1, round(im.width * k)), target), Image.NEAREST)
            fixed.append((n, im))
        if fixed:
            groups[st] = fixed

# Sitting and kneeling poses have no standing height to match, and MiniMax tends to draw them zoomed in.
# Scale them to a fixed share of the standing height instead (seated ~56%, kneeling ~72%).
POSE_RATIO = {"sit": 0.56, "heal": 0.72}
if standing:
    for st, ratio in POSE_RATIO.items():
        want = round(target * ratio)
        fixed = []
        for n, im in groups.get(st, []):
            if abs(im.height - want) > 0.06 * want:
                k = want / im.height
                im = im.resize((max(1, round(im.width * k)), want), Image.NEAREST)
            fixed.append((n, im))
        if fixed:
            groups[st] = fixed

# The crouch in a "search" (frame 1) is drawn at a random zoom too: keep it near 72% of standing height.
# (Rae's bow sticks up above her head, so her crouch measures tall and is left alone.)
if standing and name not in ("rae",):
    fixed = []
    for n, im in sorted(groups.get("search", []), key=lambda x: x[0]):
        want = round(target * 0.72)
        if n == 1 and abs(im.height - want) > 0.12 * want:
            k = want / im.height
            im = im.resize((max(1, round(im.width * k)), want), Image.NEAREST)
        fixed.append((n, im))
    if fixed:
        groups["search"] = fixed

cell = max(max(im.width, im.height) for frames in groups.values() for _, im in frames) + 2
for state, frames in groups.items():
    frames.sort(key=lambda x: x[0])
    strip = Image.new("RGBA", (cell * len(frames), cell), (0, 0, 0, 0))
    for i, (_, im) in enumerate(frames):
        strip.alpha_composite(im, (i * cell + (cell - im.width) // 2, cell - im.height - 1))
    out = out_dir / f"{name}_{state}.png"
    strip.save(out)
    print(f"{out.name}: {len(frames)} frames, {cell}px cells")
