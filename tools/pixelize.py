"""Turn an AI render into a crisp pixel-art sprite.

Steps: remove the flat background (flood fill from the edges), crop,
downscale to a real pixel-art size, limit the palette, add a dark outline.

Usage: python pixelize.py input.png output.png [--height 150] [--colors 24]
"""
import argparse
from collections import deque

import numpy as np
from PIL import Image, ImageEnhance

p = argparse.ArgumentParser()
p.add_argument("src")
p.add_argument("dst")
p.add_argument("--height", type=int, default=150, help="sprite height in pixels")
p.add_argument("--colors", type=int, default=24, help="palette size")
p.add_argument("--tolerance", type=int, default=60, help="how close to the background colour counts as background")
p.add_argument("--pocket", type=float, default=0.002, help="enclosed background patches larger than this fraction of the image are removed")
p.add_argument("--box", type=int, default=0, help="fit the longer side to this many pixels instead of --height")
p.add_argument("--factor", type=float, default=0, help="shrink by this fixed factor instead of to --height (keeps animation frames at one scale)")
p.add_argument("--outline", choices=["soft", "dark", "none"], default="soft",
               help="soft = edge pixels become a darker shade of their own colour (anime pixel-art look); dark = 1px near-black line")
p.add_argument("--boost", type=float, default=1.0, help="contrast/saturation boost (1.0 = keep the soft palette)")
p.add_argument("--method", choices=["mode", "average"], default="mode",
               help="mode = pick a palette first, then each output pixel takes the MOST COMMON palette colour in its cell (crisp, hand-pixelled look); average = blend the cell (softer, muddier)")
a = p.parse_args()

rgb = np.asarray(Image.open(a.src).convert("RGB")).astype(np.int16)
h, w, _ = rgb.shape

# 1. Background mask: flood fill from the border over pixels near the border colour.
border = np.concatenate([rgb[0], rgb[-1], rgb[:, 0], rgb[:, -1]])
bg_col = np.median(border, axis=0)
near = np.abs(rgb - bg_col).sum(axis=2) < a.tolerance
bg = np.zeros((h, w), bool)
q = deque()
for x in range(w):
    for y in (0, h - 1):
        if near[y, x] and not bg[y, x]:
            bg[y, x] = True
            q.append((y, x))
for y in range(h):
    for x in (0, w - 1):
        if near[y, x] and not bg[y, x]:
            bg[y, x] = True
            q.append((y, x))
while q:
    y, x = q.popleft()
    for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
        if 0 <= ny < h and 0 <= nx < w and near[ny, nx] and not bg[ny, nx]:
            bg[ny, nx] = True
            q.append((ny, nx))
# Also remove enclosed background pockets (e.g. the gap between the legs):
# any other patch of background colour bigger than min_area pixels.
min_area = int(h * w * a.pocket)
seen = bg.copy()
for sy, sx in zip(*np.nonzero(near & ~seen)):
    if seen[sy, sx]:
        continue
    comp = [(sy, sx)]
    seen[sy, sx] = True
    q.append((sy, sx))
    while q:
        y, x = q.popleft()
        for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
            if 0 <= ny < h and 0 <= nx < w and near[ny, nx] and not seen[ny, nx]:
                seen[ny, nx] = True
                q.append((ny, nx))
                comp.append((ny, nx))
    if len(comp) >= min_area:
        cy, cx = zip(*comp)
        bg[list(cy), list(cx)] = True
alpha = (~bg).astype(np.float32)

# 2. Crop to the character.
ys, xs = np.nonzero(alpha)
if len(ys) == 0:
    raise SystemExit("No character found - background removal took everything.")
y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
rgb = rgb[y0:y1, x0:x1].astype(np.float32)
alpha = alpha[y0:y1, x0:x1]

# 3. Downscale, averaging only character pixels (no white fringe).
scale = (1.0 / a.factor) if a.factor > 0 else (a.box / max(rgb.shape[:2]) if a.box > 0 else a.height / rgb.shape[0])
size = (max(1, round(rgb.shape[1] * scale)), max(1, round(rgb.shape[0] * scale)))


def shrink(arr):
    return np.asarray(Image.fromarray(arr.astype(np.float32), mode="F").resize(size, Image.BOX))


small_a = shrink(alpha)
solid = small_a > 0.5

if a.method == "average":
    small = np.stack([shrink(rgb[..., c] * alpha) for c in range(3)], axis=2) / np.maximum(small_a[..., None], 1e-4)
    img = Image.fromarray(np.clip(small, 0, 255).astype(np.uint8), "RGB")
    if a.boost != 1.0:
        img = ImageEnhance.Contrast(img).enhance(a.boost)
        img = ImageEnhance.Color(img).enhance(a.boost)
    out = np.asarray(img.quantize(colors=a.colors, method=Image.Quantize.MEDIANCUT).convert("RGB")).copy()
else:
    # 4. Palette first (from the character's pixels only), then majority vote per cell.
    full = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")
    if a.boost != 1.0:
        full = ImageEnhance.Contrast(full).enhance(a.boost)
        full = ImageEnhance.Color(full).enhance(a.boost)
    fg_pixels = np.asarray(full)[alpha > 0.5].reshape(1, -1, 3)
    pal_img = Image.fromarray(fg_pixels, "RGB").quantize(colors=a.colors, method=Image.Quantize.MEDIANCUT)
    idx = np.asarray(full.quantize(palette=pal_img, dither=Image.Dither.NONE))
    palette = np.array(pal_img.getpalette()[: a.colors * 3], np.uint8).reshape(-1, 3)
    H0, W0 = idx.shape
    out = np.zeros((size[1], size[0], 3), np.uint8)
    ys = np.linspace(0, H0, size[1] + 1).astype(int)
    xs = np.linspace(0, W0, size[0] + 1).astype(int)
    for cy in range(size[1]):
        for cx in range(size[0]):
            if not solid[cy, cx]:
                continue
            cell = idx[ys[cy]:max(ys[cy + 1], ys[cy] + 1), xs[cx]:max(xs[cx + 1], xs[cx] + 1)]
            m = alpha[ys[cy]:max(ys[cy + 1], ys[cy] + 1), xs[cx]:max(xs[cx + 1], xs[cx] + 1)] > 0.5
            vals = cell[m] if m.any() else cell.ravel()
            out[cy, cx] = palette[np.bincount(vals.ravel(), minlength=len(palette)).argmax()]

# Trim leftover background-coloured fringe pixels on the silhouette edge (2 passes).
for _ in range(2):
    inner = solid.copy()
    inner[1:] &= solid[:-1]
    inner[:-1] &= solid[1:]
    inner[:, 1:] &= solid[:, :-1]
    inner[:, :-1] &= solid[:, 1:]
    rim = solid & ~inner
    close = np.abs(out.astype(np.int16) - bg_col).sum(axis=2) < a.tolerance * 1.5
    solid = solid & ~(rim & close)

# 5. Outline.
pad = 1
H, W = solid.shape
canvas = np.zeros((H + 2 * pad, W + 2 * pad, 4), np.uint8)
canvas[pad:pad + H, pad:pad + W, :3] = out
canvas[pad:pad + H, pad:pad + W, 3] = solid * 255
m = canvas[..., 3] > 0
if a.outline == "dark":
    grow = m.copy()
    grow[1:] |= m[:-1]
    grow[:-1] |= m[1:]
    grow[:, 1:] |= m[:, :-1]
    grow[:, :-1] |= m[:, 1:]
    canvas[grow & ~m] = (22, 14, 18, 255)
elif a.outline == "soft":
    # "Selective outline": the character's own edge pixels become a darker shade
    # of their colour, so the silhouette reads clearly without a black line.
    inner = m.copy()
    inner[1:] &= m[:-1]
    inner[:-1] &= m[1:]
    inner[:, 1:] &= m[:, :-1]
    inner[:, :-1] &= m[:, 1:]
    rim = m & ~inner
    canvas[rim, :3] = (canvas[rim, :3].astype(np.float32) * 0.55).astype(np.uint8)

Image.fromarray(canvas, "RGBA").save(a.dst)
print(f"Saved {a.dst}  ({canvas.shape[1]}x{canvas.shape[0]})")
