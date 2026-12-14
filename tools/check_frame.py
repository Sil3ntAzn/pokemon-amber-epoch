"""Checks a pixelized animation frame against the character's base sprite.

Both images are mapped onto the base sprite's 24 main colours, and the colour proportions are
compared, and colours that appear nowhere in the sprite (e.g. a pose guide's grey leaking onto
a limb) are counted too. Prints a score from 0 (identical) to 100. A frame where MiniMax drew
someone else or swapped the outfit scores high; a pose change of the same character scores low.

Usage: python check_frame.py <base_sprite.png> <frame.png>
"""
import sys

from PIL import Image


def opaque(path):
    im = Image.open(path).convert("RGBA")
    px = [p[:3] for p in im.get_flattened_data() if p[3] > 128] if hasattr(im, "get_flattened_data") else [p[:3] for p in im.getdata() if p[3] > 128]
    out = Image.new("RGB", (max(1, len(px)), 1))
    out.putdata(px or [(0, 0, 0)])
    return out


base = opaque(sys.argv[1])
pal = base.quantize(24, method=Image.Quantize.MEDIANCUT)


def mix(img):
    q = img.quantize(palette=pal, dither=Image.Dither.NONE)
    counts = q.histogram()[:24]
    total = sum(counts) or 1
    return [c / total for c in counts]


frame = opaque(sys.argv[2])
a, b = mix(base), mix(frame)
mix_score = 50 * sum(abs(x - y) for x, y in zip(a, b))

# share of pixels whose colour is far from every sprite colour
pal_rgb = pal.convert("RGB")
cols = set(pal_rgb.get_flattened_data() if hasattr(pal_rgb, "get_flattened_data") else pal_rgb.getdata())
px = list(frame.get_flattened_data() if hasattr(frame, "get_flattened_data") else frame.getdata())
step = max(1, len(px) // 4000)
sample = px[::step]
far = sum(1 for c in sample if min((c[0] - p[0]) ** 2 + (c[1] - p[1]) ** 2 + (c[2] - p[2]) ** 2 for p in cols) > 60 ** 2)


# The walk pose guide is a flat grey mannequin. If the sprite already has grey in it (a silver
# bat, a grey hoodie), the colour test above can't see a grey leg leak, so compare how much flat
# mid-grey the frame has against the sprite: a leaked limb adds a big block of it.
def grey_share(img):
    p = list(img.get_flattened_data() if hasattr(img, "get_flattened_data") else img.getdata())
    p = p[::max(1, len(p) // 4000)]
    g = sum(1 for c in p if max(c) - min(c) < 14 and 95 <= sum(c) / 3 <= 190)
    return g / max(1, len(p))


leak = max(0.0, grey_share(frame) - grey_share(base))
print(round(max(mix_score, 400 * far / max(1, len(sample)), 600 * leak)))
