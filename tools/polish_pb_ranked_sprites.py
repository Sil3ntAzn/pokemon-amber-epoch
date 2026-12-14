"""Upgrade all 163 species' sprites to crisp PB Ranked pixel-art quality:
  1. Clean 1px dark-tinted ink outline around every frame's silhouette (pops sharply on arenas).
  2. Vivid Gen-5 / PB Ranked cel-shaded contrast (+saturation & crisp highlight pop).
  3. Elemental strike-smear crescents drawn into frames 2 & 3 of _attack.png so attacks look hand-animated!
"""
import json
import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
ART = GAME / "art" / "critters"
CELL = 80

TYPE_SMEAR = {
    "Fire": ((255, 110, 32, 230), (255, 240, 150, 255)),
    "Water": ((56, 168, 255, 230), (210, 248, 255, 255)),
    "Grass": ((82, 214, 72, 230), (225, 255, 175, 255)),
    "Electric": ((255, 218, 42, 235), (255, 255, 215, 255)),
    "Ice": ((118, 224, 255, 230), (240, 255, 255, 255)),
    "Rock": ((228, 176, 84, 230), (255, 242, 196, 255)),
    "Ground": ((214, 146, 68, 230), (255, 228, 160, 255)),
    "Dragon": ((132, 92, 255, 235), (235, 215, 255, 255)),
    "Flying": ((186, 224, 255, 225), (255, 255, 255, 255)),
    "Fighting": ((236, 84, 62, 230), (255, 220, 175, 255)),
    "Dark": ((142, 56, 178, 230), (255, 118, 154, 255)),
    "Ghost": ((128, 86, 214, 230), (220, 200, 255, 255)),
    "Psychic": ((248, 96, 176, 230), (255, 220, 245, 255)),
    "Steel": ((176, 198, 224, 230), (255, 255, 255, 255)),
    "Poison": ((186, 74, 232, 230), (242, 196, 255, 255)),
    "Bug": ((168, 212, 52, 230), (245, 255, 185, 255)),
    "Fairy": ((255, 142, 214, 230), (255, 240, 250, 255)),
    "Normal": ((232, 228, 214, 225), (255, 255, 255, 255)),
}


def polish_frame(frame: Image.Image) -> Image.Image:
    """Add crisp 1px dark-tinted outline & subtle Gen-5 PB Ranked cel-shaded vibrancy."""
    arr = np.array(frame, dtype=np.float32)
    alpha = arr[..., 3]
    opaque = alpha > 140
    if not opaque.any():
        return frame

    # Subtle cel-shaded contrast boost on interior pixels
    rgb = arr[..., :3]
    mean = rgb.mean(axis=-1, keepdims=True)
    # Gentle +10% saturation & +6% contrast so sprites pop cleanly against dark arenas
    rgb_pop = mean + (rgb - mean) * 1.10
    rgb_pop = (rgb_pop - 128.0) * 1.06 + 128.0
    arr[..., :3] = np.where(opaque[..., None], np.clip(rgb_pop, 0, 255), arr[..., :3])

    # Clean 1px dark-tinted silhouette outline on transparent pixels adjacent to opaque pixels
    h, w = opaque.shape
    padded = np.pad(opaque, 1, mode="constant", constant_values=False)
    neigh = padded[:-2, 1:-1] | padded[2:, 1:-1] | padded[1:-1, :-2] | padded[1:-1, 2:]
    border = (~opaque) & neigh
    # Only outline if the sprite doesn't already have a dark pixel right inside (keeps existing outlines crisp!)
    ys, xs = np.where(border)
    out = arr.astype(np.uint8)
    for y, x in zip(ys, xs):
        # Sample darkest adjacent opaque pixel and tint to deep rich ink
        best_v = 999
        best_rgb = (22, 18, 28)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and opaque[ny, nx]:
                r, g, b = int(out[ny, nx, 0]), int(out[ny, nx, 1]), int(out[ny, nx, 2])
                lum = r + g + b
                if lum < best_v:
                    best_v = lum
                    best_rgb = (r, g, b)
        # Skip adding an extra outer pixel if the adjacent pixel is already very dark outline
        if best_v < 130:
            continue
        out[y, x, 0] = max(14, int(best_rgb[0] * 0.24))
        out[y, x, 1] = max(12, int(best_rgb[1] * 0.22))
        out[y, x, 2] = max(20, int(best_rgb[2] * 0.28))
        out[y, x, 3] = 255
    return Image.fromarray(out, "RGBA")


def add_strike_smear(frame: Image.Image, mtype: str, peak: bool) -> Image.Image:
    """Draw a crisp PB Ranked pixel-art crescent strike smear on the front edge of an attack frame."""
    bbox = frame.getbbox()
    if not bbox:
        return frame
    out = frame.copy()
    c_main, c_core = TYPE_SMEAR.get(mtype, TYPE_SMEAR["Normal"])
    draw = ImageDraw.Draw(out)
    cx = min(CELL - 14, bbox[2] - 2)
    cy = (bbox[1] + bbox[3]) // 2
    rad = 22 if peak else 17
    # Pixelated crescent arc on the right (strike direction)
    for deg in range(-62, 63, 4):
        ang = math.radians(deg)
        px = int(round(cx + math.cos(ang) * rad))
        py = int(round(cy + math.sin(ang) * (rad * 1.15)))
        thick = 3 if (peak and abs(deg) < 35) else 2
        draw.rectangle([px - thick, py - thick, px + thick, py + thick], fill=c_main)
        if abs(deg) < 42:
            draw.rectangle([px - 1, py - 1, px + 1, py + 1], fill=c_core)
    return out


def main():
    cr = json.load(open(GAME / "data" / "critters.json", encoding="utf-8"))
    count = 0
    for c in cr["critters"]:
        cid = c["id"]
        mtype = c.get("type", "Normal")
        for state in ("idle", "walk", "attack", "hit", "dodge", "guard", "faint"):
            p = ART / f"{cid}_{state}.png"
            if not p.exists():
                continue
            im = Image.open(p).convert("RGBA")
            cell = im.height
            nf = max(1, im.width // cell)
            out = Image.new("RGBA", (cell * nf, cell), (0, 0, 0, 0))
            for i in range(nf):
                fr = im.crop((i * cell, 0, (i + 1) * cell, cell))
                fr = polish_frame(fr)
                if state == "attack" and nf >= 4 and i in (2, 3):
                    fr = add_strike_smear(fr, mtype, peak=(i == 2))
                out.paste(fr, (i * cell, 0))
            out.save(p)
        count += 1
    print(f"Polished all {count} species with PB Ranked crisp outlines, vibrancy & animated attack smears!")


if __name__ == "__main__":
    main()
