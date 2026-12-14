"""Snap a background to a real pixel grid so it matches the pixel-art sprites.

Shrinks by --factor (averaging), limits the palette, then scales back up with
nearest-neighbour so every "pixel" is a crisp square block.

Usage: python pixelize_bg.py input.png output.png [--factor 4] [--colors 64]
"""
import argparse

from PIL import Image

p = argparse.ArgumentParser()
p.add_argument("src")
p.add_argument("dst")
p.add_argument("--factor", type=int, default=4)
p.add_argument("--colors", type=int, default=64)
a = p.parse_args()

img = Image.open(a.src).convert("RGB")
w, h = img.size
small = img.resize((w // a.factor, h // a.factor), Image.BOX)
small = small.quantize(colors=a.colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
small.resize((small.width * a.factor, small.height * a.factor), Image.NEAREST).save(a.dst)
print(f"Pixelized {a.dst} ({small.width}x{small.height} pixel grid)")
