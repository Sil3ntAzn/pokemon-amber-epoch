"""Fixes critter frames drawn at the wrong scale (the creature visibly grows or shrinks mid-animation).

For every game/art/critters/<id>_<state>.png sheet: compares each frame's height with idle frame 1. A frame more than
18% taller (or 25% shorter, except faint) is scaled back to the idle height, keeping its feet on the same row and its
centre column. Nearest-neighbour, so pixels stay crisp. Run after a redraw (finish-redraw.bat does).
  python -I tools/fix-frame-scale.py            # fix all
  python -I tools/fix-frame-scale.py --dry      # only report"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ART = Path(__file__).resolve().parent.parent / "game" / "art" / "critters"
DRY = "--dry" in sys.argv
STATES = ["idle", "attack", "hit", "dodge", "guard"]   # faint lies down, so its height differs on purpose


def bbox(f):
    a = np.array(f)[..., 3] > 0
    if not a.any():
        return None
    ys, xs = np.where(a)
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1


fixed = 0
for idle in sorted(ART.glob("*_idle.png")):
    cid = idle.name[:-9]
    im = Image.open(idle).convert("RGBA")
    h = im.height
    b0 = bbox(im.crop((0, 0, h, h)))
    if not b0:
        continue
    ref_h = b0[3] - b0[1]
    for st in STATES:
        p = ART / f"{cid}_{st}.png"
        if not p.exists():
            continue
        sheet = Image.open(p).convert("RGBA")
        n = sheet.width // sheet.height
        changed = False
        for i in range(n):
            if st == "idle" and i == 0:
                continue
            f = sheet.crop((i * h, 0, (i + 1) * h, h))
            b = bbox(f)
            if not b:
                continue
            fh = b[3] - b[1]
            r = ref_h / fh
            if 1 / 1.18 <= r <= 1.25:
                continue
            print(f"{cid} {st} frame {i + 1}: height {fh} vs idle {ref_h} -> x{r:.2f}")
            if DRY:
                continue
            part = f.crop(b)
            part = part.resize((max(1, round(part.width * r)), max(1, round(part.height * r))), Image.NEAREST)
            cx = (b[0] + b[2]) // 2
            x = min(max(0, cx - part.width // 2), h - part.width)
            y = b[3] - part.height
            cell = Image.new("RGBA", (h, h))
            cell.alpha_composite(part, (max(0, x), max(0, y)))
            sheet.paste(cell, (i * h, 0))
            changed = True
            fixed += 1
        if changed:
            sheet.save(p)
print(f"{fixed} frames {'would be ' if DRY else ''}rescaled")
