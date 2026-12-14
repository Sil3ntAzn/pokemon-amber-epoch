"""Split every painted arena backdrop into three layers for the battle view's depth stack.

  python -I tools/split-arenas.py            # all of game/art/arenas/*.png
  python -I tools/split-arenas.py meadow     # just one
  python -I tools/split-arenas.py --sheet    # also write a contact sheet to tools/raw/arena_layers.png

For each <key>.png it writes game/art/arenas/layers/:
  <key>_far.png    the scenery around the fight (the floor hole filled from its rim), drawn behind with a slow drift
  <key>_floor.png  the open, low-detail fighting ground found from the centre (alpha = floor)
  <key>_front.png  props nearest the camera (bottom band and lower corners, off the floor), drawn over the critters
and game/art/arenas/layers/layers.json: the floor's bounding box as fractions of the picture, per arena.
The paintings are top-down, so "far" means the outer ring of scenery rather than a sky.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "game" / "art" / "arenas"
OUT = SRC / "layers"


def floor_mask(rgb: np.ndarray) -> np.ndarray:
    h, w, _ = rgb.shape
    g = rgb.mean(axis=2)
    detail = np.hypot(ndi.sobel(g, 0), ndi.sobel(g, 1))
    detail = ndi.uniform_filter(detail, 31)
    cy, cx = h // 2, w // 2
    core = rgb[cy - h // 8:cy + h // 8, cx - w // 8:cx + w // 8].reshape(-1, 3)
    ref = np.median(core, axis=0)
    cdist = ndi.uniform_filter(np.linalg.norm(rgb - ref, axis=2), 15)
    core_detail = np.percentile(detail[cy - h // 8:cy + h // 8, cx - w // 8:cx + w // 8], 90)
    core_cd = np.percentile(cdist[cy - h // 8:cy + h // 8, cx - w // 8:cx + w // 8], 90)
    cand = (detail < max(core_detail * 2.2, 24.0)) & (cdist < max(core_cd * 2.4, 46.0))
    cand = ndi.binary_opening(cand, iterations=4)
    lab, _ = ndi.label(cand)
    keep = lab[cy, cx]
    if keep == 0:   # centre not in a component: take the largest one near the middle
        ids, counts = np.unique(lab[cy - h // 6:cy + h // 6, cx - w // 6:cx + w // 6], return_counts=True)
        counts[ids == 0] = 0
        keep = ids[counts.argmax()]
    m = lab == keep
    m = ndi.binary_closing(m, iterations=10)
    m = ndi.binary_fill_holes(m)
    m = ndi.uniform_filter(m.astype(float), 21) > 0.5          # smooth outline
    # never let the floor reach the picture edge (keeps a frame of scenery all round)
    m[:h // 14] = False
    m[-h // 18:] = False
    m[:, :w // 24] = False
    m[:, -w // 24:] = False
    lab, n = ndi.label(m)
    if n > 1:
        m = lab == lab[cy, cx] if lab[cy, cx] else lab == (np.bincount(lab.ravel())[1:].argmax() + 1)
    # a busy room where the "floor" ran into the walls on most sides: keep only a central oval of it
    ys, xs = np.nonzero(m)
    touch = int(ys.min() <= h // 14 + 2) + int(ys.max() >= h - h // 18 - 3) + int(xs.min() <= w // 24 + 2) + int(xs.max() >= w - w // 24 - 3)
    if touch >= 3:
        yy, xx = np.mgrid[0:h, 0:w]
        m &= ((xx - w / 2) / (w * 0.40)) ** 2 + ((yy - h * 0.53) / (h * 0.38)) ** 2 <= 1.0
    return m


def front_mask(rgb: np.ndarray, m: np.ndarray) -> np.ndarray:
    """Foreground props only (rocks, plants, pillars...) in the bottom band and lower corners. Drafted by Gemini."""
    h, w = m.shape
    if not np.any(m):
        return np.zeros((h, w), dtype=bool)
    # candidate zone, kept clear of the fighting floor
    yy, xx = np.ogrid[:h, :w]
    zone = (yy > h * 0.80) | (((xx < w * 0.13) | (xx > w * 0.87)) & (yy > h * 0.55))
    cand = zone & ~ndi.binary_dilation(m, iterations=10)
    # local detail: smoothed Sobel magnitude on luminance
    gray = rgb @ np.array([0.299, 0.587, 0.114])
    detail = ndi.uniform_filter(np.hypot(ndi.sobel(gray, axis=0), ndi.sobel(gray, axis=1)), size=15)
    detail_thresh = np.percentile(detail[m], 95) * 1.25
    # colour distance from the median floor colour
    color_dist = np.linalg.norm(rgb - np.median(rgb[m], axis=0), axis=-1)
    color_thresh = max(45.0, float(np.percentile(color_dist[m], 95)) * 1.35)
    fm = cand & ((detail > detail_thresh) | (color_dist > color_thresh))
    fm = ndi.binary_opening(fm, iterations=2)
    labels, n = ndi.label(fm)
    if n == 0:
        return np.zeros((h, w), dtype=bool)
    keep = np.bincount(labels.ravel()) >= 0.0015 * h * w   # drop specks under 0.15% of the picture
    keep[0] = False
    fm = ndi.binary_fill_holes(keep[labels]) & cand
    if fm.mean() < 0.01:   # no front layer beats a bad one
        return np.zeros((h, w), dtype=bool)
    return fm


def split(path: Path) -> dict:
    im = Image.open(path).convert("RGB")
    rgb = np.asarray(im).astype(float)
    h, w, _ = rgb.shape
    m = floor_mask(rgb)
    if m.sum() < 0.12 * h * w:        # nothing clean found (busy room, odd art): a central ellipse
        yy, xx = np.mgrid[0:h, 0:w]
        m = ((xx - w / 2) / (w * 0.36)) ** 2 + ((yy - h * 0.54) / (h * 0.34)) ** 2 <= 1.0
    src = np.asarray(im)
    # floor
    floor = np.dstack([src, (m * 255).astype(np.uint8)])
    # far: the floor hole filled with the nearest rim colour, a touch darker and cooler so it reads as further away
    _, (iy, ix) = ndi.distance_transform_edt(m, return_indices=True)
    far = src[iy, ix].astype(float)
    # darken and cool gradually with distance from the floor, so the floor's outline leaves no seam
    d = np.clip(ndi.distance_transform_edt(~m) / 140.0, 0.0, 1.0)[..., None]
    far = far * (1.0 - 0.12 * d) + np.array([3, 5, 12]) * d
    far = np.clip(far, 0, 255).astype(np.uint8)
    # front: detailed props in the bottom band and lower corners only (plain ground stays on the floor layer)
    fm = front_mask(rgb, m)
    front = np.dstack([src, (fm * 255).astype(np.uint8)])
    OUT.mkdir(parents=True, exist_ok=True)
    key = path.stem
    Image.fromarray(far).save(OUT / f"{key}_far.png")
    Image.fromarray(floor, "RGBA").save(OUT / f"{key}_floor.png")
    Image.fromarray(front, "RGBA").save(OUT / f"{key}_front.png")
    ys, xs = np.nonzero(m)
    return {"floor": [round(float(xs.min()) / w, 4), round(float(ys.min()) / h, 4), round(float(xs.max() - xs.min()) / w, 4), round(float(ys.max() - ys.min()) / h, 4)],
            "floor_share": round(float(m.mean()), 3)}


def sheet(keys):
    tiles = []
    for k in keys:
        base = Image.open(SRC / f"{k}.png").convert("RGB").resize((320, 176))
        fl = Image.open(OUT / f"{k}_floor.png").resize((320, 176))
        fr = Image.open(OUT / f"{k}_front.png").resize((320, 176))
        t = Image.new("RGB", (960, 176), (255, 0, 255))
        t.paste(base, (0, 0))
        mag = Image.new("RGB", (320, 176), (255, 0, 255))
        mag.paste(fl, (0, 0), fl)
        t.paste(mag, (320, 0))
        mag = Image.new("RGB", (320, 176), (40, 40, 40))
        mag.paste(fr, (0, 0), fr)
        t.paste(mag, (640, 0))
        tiles.append(t)
    cols = 2
    rows = (len(tiles) + 1) // cols
    out = Image.new("RGB", (960 * cols, 176 * rows))
    for i, t in enumerate(tiles):
        out.paste(t, ((i % cols) * 960, (i // cols) * 176))
    out.save(ROOT / "tools" / "raw" / "arena_layers.png")


if __name__ == "__main__":
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    keys = args or sorted(p.stem for p in SRC.glob("*.png"))
    meta_path = OUT / "layers.json"
    meta = json.loads(meta_path.read_text(encoding="utf-8")) if meta_path.exists() else {}
    for k in keys:
        meta[k] = split(SRC / f"{k}.png")
        print(k, meta[k], flush=True)
    meta["_comment"] = "Written by tools/split-arenas.py. floor = [x, y, w, h] of the open fighting ground as fractions of the backdrop."
    meta_path.write_text(json.dumps(meta, indent=1), encoding="utf-8")
    if "--sheet" in sys.argv:
        sheet(keys)
