"""Overhaul overworld buildings, prehistoric trees/props, and NPC sprites to crisp
Gen 4/5 Pokemon RPG (HGSS / B2W2) x Mesozoic pixel-art quality.
Preserves exact pixel dimensions of every asset so all 54 maps, doors & collisions stay aligned!
"""
import math
import shutil
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import polish_pb_ranked_sprites as pol

ROOT = Path(__file__).resolve().parent.parent
WORLD = ROOT / "game" / "art" / "world"
BACKUP = ROOT / "tools" / "raw" / "world_pre_overhaul"


def draw_shadow(im: Image.Image, rx0, ry0, rx1, ry1):
    d = ImageDraw.Draw(im)
    d.ellipse([rx0, ry0, rx1, ry1], fill=(16, 18, 28, 95))


def draw_window(d: ImageDraw.Draw, x, y, w, h, frame=(72, 46, 30, 255), glass=(255, 224, 128, 255), hi=(255, 250, 212, 255)):
    d.rectangle([x, y, x + w, y + h], fill=frame)
    d.rectangle([x + 1, y + 1, x + w - 1, y + h - 1], fill=glass)
    d.rectangle([x + 1, y + 1, x + w - 2, y + max(2, h // 2)], fill=hi)
    # Mullion cross
    mx, my = x + w // 2, y + h // 2
    d.line([(mx, y + 1), (mx, y + h - 1)], fill=frame)
    d.line([(x + 1, my), (x + w - 1, my)], fill=frame)


def draw_pokeball_emblem(d: ImageDraw.Draw, cx, cy, r=7):
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(32, 20, 24, 255))
    d.pieslice([cx - r + 1, cy - r + 1, cx + r - 1, cy + r - 1], 180, 360, fill=(230, 56, 56, 255))
    d.pieslice([cx - r + 1, cy - r + 1, cx + r - 1, cy + r - 1], 0, 180, fill=(248, 246, 240, 255))
    d.rectangle([cx - r + 1, cy - 1, cx + r - 1, cy + 1], fill=(32, 20, 24, 255))
    d.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=(255, 255, 255, 255), outline=(32, 20, 24, 255))


def make_pokemon_center(w=89, h=98) -> Image.Image:
    """Mesozoic Pokemon Center (heal_lodge.png): iconic crimson roof, Poke Ball emblem, warm timber & stone."""
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw_shadow(im, 4, h - 14, w - 5, h - 1)
    d = ImageDraw.Draw(im)
    # Stone foundation & warm cream plaster walls
    d.rectangle([8, 46, w - 9, h - 6], fill=(236, 224, 198, 255), outline=(48, 34, 28, 255))
    d.rectangle([8, h - 16, w - 9, h - 6], fill=(134, 122, 112, 255), outline=(48, 34, 28, 255))
    # Timber corner beams
    for bx in (9, 10, w - 12, w - 11):
        d.line([(bx, 48), (bx, h - 7)], fill=(108, 70, 42, 255))
    # Iconic Pokemon Center arched crimson shingle roof (curved dome silhouette!)
    d.rounded_rectangle([3, 12, w - 4, 52], radius=16, fill=(198, 46, 48, 255), outline=(64, 18, 22, 255))
    d.rounded_rectangle([6, 15, w - 7, 34], radius=12, fill=(232, 72, 68, 255))
    d.rounded_rectangle([12, 18, w - 13, 25], radius=6, fill=(250, 122, 98, 255))
    # Roof horizontal shingle lines & golden amber trim eaves
    for ry in range(26, 49, 5):
        d.line([(6, ry), (w - 7, ry)], fill=(150, 32, 36, 255))
    d.rectangle([4, 48, w - 5, 53], fill=(238, 196, 98, 255), outline=(64, 38, 18, 255))
    # Giant Poke Ball emblem centered on roof front!
    draw_pokeball_emblem(d, w // 2, 34, r=10)
    # Arched sliding glass doors + stone threshold
    cx = w // 2
    d.rectangle([cx - 11, 64, cx + 11, h - 6], fill=(64, 42, 28, 255))
    d.rectangle([cx - 9, 66, cx + 9, h - 7], fill=(104, 198, 224, 255))
    d.line([(cx, 66), (cx, h - 7)], fill=(48, 34, 28, 255))
    d.rectangle([cx - 13, h - 7, cx + 13, h - 4], fill=(182, 168, 148, 255), outline=(48, 34, 28, 255))
    # Warm glowing windows + lush Mesozoic fern boxes
    draw_window(d, 14, 59, 13, 14)
    draw_window(d, w - 28, 59, 13, 14)
    for fx in (13, w - 29):
        d.rectangle([fx, 74, fx + 15, 79], fill=(116, 74, 42, 255), outline=(48, 30, 18, 255))
        d.ellipse([fx, 70, fx + 8, 76], fill=(66, 164, 62, 255))
        d.ellipse([fx + 6, 69, fx + 15, 76], fill=(96, 202, 74, 255))
    return im


def make_professor_lab(w=108, h=114) -> Image.Image:
    """Professor's Mesozoic Fossil & Fusion Lab (barn_lab.png): amber skylight dome, basalt & cedar hall."""
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw_shadow(im, 4, h - 14, w - 5, h - 1)
    d = ImageDraw.Draw(im)
    # Main basalt-and-sandstone lab walls
    d.rectangle([8, 48, w - 9, h - 6], fill=(214, 198, 168, 255), outline=(42, 34, 30, 255))
    d.rectangle([8, h - 18, w - 9, h - 6], fill=(116, 108, 102, 255), outline=(42, 34, 30, 255))
    # Terraced conifer-teal slate roof
    d.polygon([(4, 52), (18, 24), (w - 19, 24), (w - 5, 52)], fill=(54, 118, 108, 255), outline=(24, 54, 52, 255))
    d.polygon([(12, 46), (22, 27), (w - 23, 27), (w - 13, 46)], fill=(74, 152, 136, 255))
    for ry in range(32, 50, 5):
        d.line([(10, ry), (w - 11, ry)], fill=(40, 92, 84, 255))
    # Glowing Amber-Glass Observatory Dome on roof!
    cx = w // 2
    d.pieslice([cx - 22, 6, cx + 22, 46], 180, 360, fill=(242, 174, 52, 255), outline=(66, 38, 14, 255))
    d.pieslice([cx - 16, 10, cx + 16, 40], 200, 340, fill=(255, 224, 118, 255))
    d.line([(cx, 7), (cx, 26)], fill=(92, 56, 22, 255))
    # Amber-gold eaves beam
    d.rectangle([6, 48, w - 7, 54], fill=(178, 128, 66, 255), outline=(48, 32, 18, 255))
    # Grand double doors + Fossil/DNA Amber Crest
    d.rectangle([cx - 14, 68, cx + 14, h - 6], fill=(74, 48, 30, 255), outline=(36, 22, 14, 255))
    d.rectangle([cx - 11, 71, cx - 1, h - 7], fill=(124, 84, 48, 255))
    d.rectangle([cx + 1, 71, cx + 11, h - 7], fill=(124, 84, 48, 255))
    d.ellipse([cx - 6, 56, cx + 6, 66], fill=(248, 186, 48, 255), outline=(64, 34, 12, 255))
    d.ellipse([cx - 3, 59, cx + 3, 63], fill=(255, 246, 188, 255))
    # Large lab windows
    draw_window(d, 15, 62, 18, 18)
    draw_window(d, w - 34, 62, 18, 18)
    return im


def make_cottage(w=64, h=98, roof_main=(188, 102, 52, 255), roof_hi=(222, 134, 72, 255), roof_lo=(136, 66, 32, 255)) -> Image.Image:
    """Cozy Gen 4/5 Pokemon Mesozoic cottage (farmhouse.png / house.png)."""
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw_shadow(im, 4, h - 12, w - 5, h - 1)
    d = ImageDraw.Draw(im)
    wall_top = int(h * 0.48)
    # Warm timber-framed cottage walls
    d.rectangle([7, wall_top, w - 8, h - 6], fill=(238, 222, 188, 255), outline=(52, 36, 24, 255))
    d.rectangle([7, h - 14, w - 8, h - 6], fill=(142, 128, 114, 255), outline=(52, 36, 24, 255))
    # Stone chimney
    d.rectangle([w - 19, 10, w - 10, wall_top], fill=(138, 126, 118, 255), outline=(48, 40, 36, 255))
    d.rectangle([w - 21, 8, w - 8, 13], fill=(168, 156, 146, 255), outline=(48, 40, 36, 255))
    # Pitched layered Mesozoic thatch/terracotta roof
    d.polygon([(2, wall_top + 4), (w // 2, 12), (w - 3, wall_top + 4)], fill=roof_main, outline=(56, 28, 18, 255))
    d.polygon([(9, wall_top), (w // 2, 16), (w - 10, wall_top)], fill=roof_hi)
    for ry in range(24, wall_top + 2, 5):
        frac = (ry - 12) / max(1, wall_top - 8)
        span = int((w // 2 - 4) * frac)
        d.line([(w // 2 - span, ry), (w // 2 + span, ry)], fill=roof_lo)
    # Door & warm glowing window
    dx = 13
    d.rectangle([dx, h - 30, dx + 14, h - 6], fill=(116, 72, 40, 255), outline=(48, 28, 16, 255))
    d.point((dx + 11, h - 18), fill=(246, 206, 86, 255))
    draw_window(d, w - 26, h - 32, 13, 13)
    return im


def make_pokemart_stall(w=48, h=66) -> Image.Image:
    """Pokemon Mart canopy stall (market_stall.png): iconic blue & gold awning over Poke Balls & Potions."""
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw_shadow(im, 4, h - 10, w - 5, h - 1)
    d = ImageDraw.Draw(im)
    # Timber posts & counter
    d.rectangle([6, 24, 9, h - 6], fill=(114, 74, 42, 255), outline=(46, 28, 16, 255))
    d.rectangle([w - 10, 24, w - 7, h - 6], fill=(114, 74, 42, 255), outline=(46, 28, 16, 255))
    d.rectangle([5, h - 24, w - 6, h - 6], fill=(146, 98, 56, 255), outline=(48, 30, 18, 255))
    d.rectangle([4, h - 26, w - 5, h - 22], fill=(184, 132, 78, 255), outline=(48, 30, 18, 255))
    # Displayed Poke Balls & Potion bottle on counter
    draw_pokeball_emblem(d, 14, h - 29, r=3)
    draw_pokeball_emblem(d, 22, h - 29, r=3)
    d.rectangle([30, h - 33, 35, h - 26], fill=(166, 92, 232, 255), outline=(42, 22, 64, 255))
    # Classic Poke Mart blue & ivory striped awning!
    d.rounded_rectangle([2, 8, w - 3, 28], radius=5, fill=(44, 114, 214, 255), outline=(20, 44, 92, 255))
    for sx in range(6, w - 6, 8):
        d.rectangle([sx, 10, sx + 3, 26], fill=(242, 244, 252, 255))
    d.rectangle([2, 25, w - 3, 29], fill=(242, 198, 72, 255), outline=(48, 34, 14, 255))
    return im


def make_canopy_tree(w=51, h=58) -> Image.Image:
    """HGSS-style lush Mesozoic jungle canopy tree (tree.png)."""
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw_shadow(im, 6, h - 13, w - 7, h - 1)
    d = ImageDraw.Draw(im)
    cx = w // 2
    # Sturdy prehistoric trunk with root flare
    d.polygon([(cx - 6, h - 24), (cx + 6, h - 24), (cx + 9, h - 6), (cx - 9, h - 6)], fill=(116, 76, 46, 255), outline=(48, 30, 18, 255))
    d.line([(cx - 2, h - 22), (cx - 3, h - 8)], fill=(148, 102, 64, 255))
    # Layered 4-tone cel-shaded HGSS foliage puffs
    puffs = [(cx, 24, 21, 18), (cx - 12, 28, 12, 11), (cx + 12, 28, 12, 11), (cx, 15, 16, 13)]
    for x, y, rx, ry in puffs:
        d.ellipse([x - rx, y - ry, x + rx, y + ry], fill=(28, 74, 34, 255), outline=(18, 44, 22, 255))
    for x, y, rx, ry in [(cx, 22, 18, 15), (cx - 11, 26, 10, 9), (cx + 11, 26, 10, 9), (cx, 14, 14, 11)]:
        d.ellipse([x - rx, y - ry, x + rx, y + ry], fill=(56, 136, 52, 255))
    for x, y, rx, ry in [(cx - 3, 16, 12, 9), (cx + 7, 21, 8, 6), (cx - 9, 23, 7, 5)]:
        d.ellipse([x - rx, y - ry, x + rx, y + ry], fill=(96, 184, 72, 255))
    for x, y, rx, ry in [(cx - 5, 12, 7, 4), (cx + 5, 17, 4, 3)]:
        d.ellipse([x - rx, y - ry, x + rx, y + ry], fill=(154, 222, 102, 255))
    # Subtle golden Mesozoic amber blossoms in the canopy
    for ax, ay in [(cx - 10, 22), (cx + 8, 19), (cx - 1, 28)]:
        d.rectangle([ax, ay, ax + 1, ay + 1], fill=(248, 196, 68, 255))
    return im


def make_conifer_pine(w=30, h=62) -> Image.Image:
    """Towering Jurassic monkey-puzzle conifer (pine.png)."""
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw_shadow(im, 4, h - 10, w - 5, h - 1)
    d = ImageDraw.Draw(im)
    cx = w // 2
    d.rectangle([cx - 3, h - 18, cx + 3, h - 5], fill=(104, 68, 42, 255), outline=(44, 28, 18, 255))
    tiers = [(44, 13), (32, 11), (21, 9), (11, 6)]
    for ty, rw in tiers:
        d.polygon([(cx, ty - 11), (cx + rw, ty + 4), (cx - rw, ty + 4)], fill=(30, 82, 48, 255), outline=(16, 46, 28, 255))
        d.polygon([(cx, ty - 9), (cx + rw - 3, ty + 1), (cx - rw + 2, ty + 1)], fill=(54, 134, 72, 255))
        d.polygon([(cx - 1, ty - 8), (cx + rw // 2 - 1, ty - 2), (cx - rw // 2, ty - 2)], fill=(96, 182, 98, 255))
    return im


def make_bush(w=26, h=25) -> Image.Image:
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw_shadow(im, 2, h - 7, w - 3, h - 1)
    d = ImageDraw.Draw(im)
    d.ellipse([2, 4, w - 3, h - 3], fill=(32, 86, 38, 255), outline=(18, 48, 22, 255))
    d.ellipse([4, 5, w - 5, h - 6], fill=(64, 148, 56, 255))
    d.ellipse([6, 6, w - 9, h - 11], fill=(116, 198, 82, 255))
    for bx, by in [(8, 12), (16, 10), (13, 15)]:
        d.rectangle([bx, by, bx + 1, by + 1], fill=(246, 168, 54, 255))
    return im


def make_rock(w=26, h=26) -> Image.Image:
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw_shadow(im, 2, h - 7, w - 3, h - 1)
    d = ImageDraw.Draw(im)
    d.polygon([(4, 20), (3, 12), (9, 5), (18, 5), (23, 13), (21, 20)], fill=(112, 102, 94, 255), outline=(44, 38, 36, 255))
    d.polygon([(6, 15), (9, 7), (17, 7), (20, 13)], fill=(154, 142, 130, 255))
    d.polygon([(9, 7), (15, 7), (14, 10), (8, 10)], fill=(192, 180, 166, 255))
    # Moss patch & amber glint
    d.ellipse([5, 13, 11, 17], fill=(74, 146, 62, 255))
    d.rectangle([16, 12, 17, 13], fill=(246, 186, 58, 255))
    return im


def main():
    BACKUP.mkdir(parents=True, exist_ok=True)
    redrawn = {
        "heal_lodge.png": make_pokemon_center(89, 98),
        "barn_lab.png": make_professor_lab(108, 114),
        "farmhouse.png": make_cottage(64, 98, (186, 98, 50, 255), (222, 132, 72, 255), (134, 64, 30, 255)),
        "house.png": make_cottage(56, 82, (162, 118, 56, 255), (198, 152, 78, 255), (118, 82, 36, 255)),
        "market_stall.png": make_pokemart_stall(48, 66),
        "tree.png": make_canopy_tree(51, 58),
        "pine.png": make_conifer_pine(30, 62),
        "bush.png": make_bush(26, 25),
        "rock.png": make_rock(26, 26),
    }
    for name, img in redrawn.items():
        dst = WORLD / name
        if dst.exists() and not (BACKUP / name).exists():
            shutil.copy2(dst, BACKUP / name)
        img.save(dst)
    print(f"Redrew {len(redrawn)} core overworld buildings & prehistoric foliage sprites!")

    # Polish all overworld NPC / Trainer / Player sprites with crisp Gen 4/5 outlines & vibrancy
    npc_count = 0
    for p in sorted(WORLD.glob("*.png")):
        nm = p.name
        if nm.endswith(("_down.png", "_up.png", "_side.png")):
            if not (BACKUP / nm).exists():
                shutil.copy2(p, BACKUP / nm)
            src = Image.open(BACKUP / nm).convert("RGBA")
            pol.polish_frame(src).save(p)
            npc_count += 1
    print(f"Polished {npc_count} overworld NPC, Trainer, Villain & Player sprites!")

    # Render showcase sheet of the new buildings & foliage
    sheet = Image.new("RGBA", (420, 240), (74, 146, 66, 255))
    placements = [
        ("heal_lodge.png", 10, 12), ("barn_lab.png", 110, 4), ("farmhouse.png", 230, 14), ("house.png", 306, 28),
        ("market_stall.png", 16, 132), ("tree.png", 84, 138), ("pine.png", 152, 134), ("bush.png", 198, 166), ("rock.png", 236, 166),
    ]
    for nm, x, y in placements:
        im = Image.open(WORLD / nm).convert("RGBA")
        sheet.paste(im, (x, y), im)
    out_p = ROOT / "docs" / "art_tests" / "overworld_overhaul_sheet.png"
    sheet.save(out_p)
    print("Saved overworld overhaul showcase:", out_p)


if __name__ == "__main__":
    main()
