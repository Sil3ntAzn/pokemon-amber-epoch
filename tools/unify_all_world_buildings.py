"""
Unify ALL remaining overworld buildings and props in game/art/world/ into one cohesive
Gen 4-5 / PB Ranked / Infinite Fusion 2 Mesozoic pixel-art style:
- Crisp 1px dark-tinted outlines
- Harmonized sunlit warm-stone / obsidian / terracotta / emerald-slate roof palettes
- Glowing amber windows, Poké Ball / Gym crest emblems, and soft grounded shadows
Preserves exact pixel dimensions of every asset so all 54 maps stay 100% aligned!
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance

WORLD_DIR = r"F:\CritterClash\game\art\world"
PREVIEW = r"F:\CritterClash\docs\art_tests\unified_world_buildings.png"


def crisp_outline(im, col=(22, 18, 30, 255)):
    arr = np.array(im)
    a = arr[:, :, 3] > 24
    out = arr.copy()
    h, w = a.shape
    for dy, dx in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
        sh = np.zeros_like(a)
        y0, y1 = max(0, dy), h + min(0, dy)
        x0, x1 = max(0, dx), w + min(0, dx)
        sh[y0:y1, x0:x1] = a[y0 - dy:y1 - dy, x0 - dx:x1 - dx]
        edge = sh & (~a)
        out[edge] = col
    return Image.fromarray(out, "RGBA")


def draw_pokeball_crest(d, cx, cy, r=5, top_col=(224, 58, 52, 255)):
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(246, 244, 240, 255), outline=(24, 20, 32, 255))
    d.pieslice([cx - r, cy - r, cx + r, cy + r], 180, 360, fill=top_col, outline=(24, 20, 32, 255))
    d.line([(cx - r, cy), (cx + r, cy)], fill=(24, 20, 32, 255), width=2)
    d.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=(255, 248, 220, 255), outline=(24, 20, 32, 255))


def draw_building(w, h, roof_c, roof_hi, wall_c, wall_sh, trim_c, accent_c, style="hall"):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # Soft cast ground shadow
    d.rectangle([2, h - 5, w - 2, h - 1], fill=(16, 18, 28, 95))
    roof_h = max(14, int(h * (0.42 if style != "tower" else 0.24)))
    wall_top = roof_h - 3
    # Main stone/timber facade
    d.rectangle([4, wall_top, w - 5, h - 4], fill=wall_c, outline=(24, 20, 32, 255))
    d.rectangle([4, h - 10, w - 5, h - 4], fill=wall_sh)
    # Subtle masonry courses
    for y in range(wall_top + 6, h - 8, 6):
        d.line([(5, y), (w - 6, y)], fill=wall_sh, width=1)
    # Pitched / stepped Gen 4-5 roof
    if style == "dome":
        d.pieslice([2, 2, w - 3, roof_h * 2], 180, 360, fill=roof_c, outline=(24, 20, 32, 255))
        d.pieslice([6, 5, w - 7, roof_h * 2 - 4], 195, 345, fill=roof_hi)
        d.rectangle([2, roof_h - 4, w - 3, roof_h + 1], fill=trim_c, outline=(24, 20, 32, 255))
    elif style == "tower":
        d.rectangle([6, 4, w - 7, h - 4], fill=wall_c, outline=(24, 20, 32, 255))
        d.polygon([(3, roof_h), (w // 2, 2), (w - 4, roof_h)], fill=roof_c, outline=(24, 20, 32, 255))
        d.polygon([(8, roof_h - 2), (w // 2, 6), (w - 9, roof_h - 2)], fill=roof_hi)
        d.rectangle([4, roof_h - 2, w - 5, roof_h + 2], fill=trim_c, outline=(24, 20, 32, 255))
    else:
        d.polygon([(2, roof_h), (8, 3), (w - 9, 3), (w - 3, roof_h)], fill=roof_c, outline=(24, 20, 32, 255))
        d.polygon([(7, roof_h - 4), (11, 6), (w - 12, 6), (w - 8, roof_h - 4)], fill=roof_hi)
        # Shingle / ridge lines
        for sy in range(10, roof_h - 2, 5):
            d.line([(6, sy), (w - 7, sy)], fill=roof_c, width=1)
        d.rectangle([2, roof_h - 3, w - 3, roof_h + 1], fill=trim_c, outline=(24, 20, 32, 255))

    # Glowing amber-tinted windows
    win_y0 = wall_top + 6
    win_y1 = min(h - 14, win_y0 + 10)
    if win_y1 > win_y0 + 3:
        for wx in [10, w - 20]:
            if wx + 10 < w - 5 and abs(wx + 5 - w // 2) > 9:
                d.rectangle([wx, win_y0, wx + 9, win_y1], fill=(255, 224, 128, 255), outline=(28, 22, 36, 255))
                d.rectangle([wx + 1, win_y0 + 1, wx + 4, win_y0 + 4], fill=(255, 250, 220, 255))
        if style == "tower":
            for ty in range(roof_h + 10, h - 22, 16):
                d.rectangle([w // 2 - 4, ty, w // 2 + 4, ty + 8], fill=(130, 238, 245, 255), outline=(28, 22, 36, 255))

    # Arched recessed doorway + architectural pillars & upper windows for large Gym Halls
    dw = min(18, max(12, w // 5))
    dh = min(20, max(12, (h - wall_top) // 2))
    dx0 = w // 2 - dw // 2
    # Framing columns & awning on wide buildings (Gyms / Museums / Palaces)
    if w >= 88 and style != "tower":
        col_c = tuple(max(0, c - 22) for c in wall_c[:3]) + (255,)
        for px in [12, dx0 - 9, dx0 + dw + 3, w - 18]:
            d.rectangle([px, wall_top + 2, px + 6, h - 4], fill=col_c, outline=(28, 22, 36, 255))
            d.rectangle([px + 1, wall_top + 3, px + 3, h - 5], fill=wall_c)
        # Double-row sunlit arched windows between columns
        for wy in [wall_top + 10, wall_top + 28]:
            if wy + 12 < h - 8:
                for wx in [24, w - 38]:
                    if wx + 13 < dx0 - 10 or wx > dx0 + dw + 10:
                        d.rectangle([wx, wy, wx + 13, wy + 11], fill=(255, 224, 128, 255), outline=(28, 22, 36, 255))
                        d.rectangle([wx + 2, wy + 2, wx + 6, wy + 5], fill=(255, 252, 224, 255))
                        d.line([(wx + 6, wy), (wx + 6, wy + 11)], fill=(72, 54, 48, 255), width=1)
        # Grand gym banner awning above door
        d.rectangle([dx0 - 6, h - 6 - dh - 8, dx0 + dw + 6, h - 4 - dh], fill=roof_c, outline=(24, 20, 32, 255))
        d.rectangle([dx0 - 4, h - 5 - dh - 6, dx0 + dw + 4, h - 6 - dh], fill=trim_c)
    d.rectangle([dx0, h - 4 - dh, dx0 + dw, h - 4], fill=(42, 30, 34, 255), outline=trim_c)
    d.rectangle([dx0 + 2, h - 2 - dh, dx0 + dw - 2, h - 4], fill=(74, 52, 44, 255))
    d.line([(w // 2, h - 2 - dh), (w // 2, h - 4)], fill=(28, 20, 26, 255), width=1)

    # Larger Gym / League / Poke crest on roof center
    if w >= 48 and roof_h >= 16:
        draw_pokeball_crest(d, w // 2, max(10, roof_h // 2 + 1), r=8 if w >= 90 else 5, top_col=accent_c)

    return crisp_outline(im)


# Unified Mesozoic Poké-World building specs (preserving exact original file dimensions!)
BUILDING_SPECS = {
    "city_house":     ((64, 118, 178, 255), (92, 152, 212, 255), (236, 226, 206, 255), (206, 194, 172, 255), (208, 166, 78, 255), (224, 68, 62, 255), "hall"),
    "outfitter":      ((46, 128, 198, 255), (78, 162, 232, 255), (238, 232, 220, 255), (204, 198, 186, 255), (230, 188, 72, 255), (62, 168, 236, 255), "hall"),
    "stilt_house":    ((146, 98, 56, 255),  (178, 126, 76, 255), (218, 192, 148, 255), (176, 148, 108, 255), (122, 82, 46, 255),  (228, 166, 56, 255), "hall"),
    "meadow_ring":    ((48, 138, 74, 255),  (78, 174, 98, 255),  (234, 224, 198, 255), (198, 186, 160, 255), (218, 176, 72, 255), (64, 188, 86, 255), "dome"),
    "ember_ring":     ((178, 56, 42, 255),  (220, 88, 56, 255),  (124, 108, 104, 255), (92, 78, 76, 255),    (238, 172, 62, 255), (242, 92, 48, 255), "dome"),
    "tide_hall":      ((38, 134, 166, 255), (68, 172, 204, 255), (222, 234, 240, 255), (182, 198, 210, 255), (214, 184, 92, 255), (56, 182, 224, 255), "dome"),
    "lantern_hall":   ((94, 62, 138, 255),  (132, 92, 178, 255), (168, 162, 186, 255), (128, 122, 148, 255), (236, 186, 78, 255), (164, 98, 232, 255), "hall"),
    "turbine_hall":   ((196, 152, 42, 255), (236, 192, 68, 255), (104, 114, 132, 255), (78, 86, 104, 255),   (86, 214, 224, 255), (248, 206, 54, 255), "hall"),
    "desert_palace":  ((196, 146, 76, 255), (228, 182, 104, 255),(232, 206, 156, 255), (196, 168, 118, 255), (218, 162, 54, 255), (224, 138, 48, 255), "dome"),
    "relic_hall":     ((118, 92, 64, 255),  (154, 124, 86, 255), (214, 198, 168, 255), (176, 158, 128, 255), (232, 178, 62, 255), (238, 168, 52, 255), "dome"),
    "fossil_museum":  ((156, 104, 48, 255), (198, 142, 68, 255), (236, 226, 202, 255), (198, 186, 160, 255), (228, 172, 58, 255), (224, 152, 46, 255), "dome"),
    "summit_hall":    ((86, 112, 164, 255), (124, 154, 208, 255),(228, 232, 242, 255), (188, 194, 210, 255), (238, 194, 78, 255), (108, 186, 242, 255), "hall"),
    "accord_tower":   ((54, 52, 78, 255),   (84, 78, 118, 255),  (92, 96, 118, 255),   (66, 68, 88, 255),    (238, 178, 62, 255), (228, 62, 92, 255), "tower"),
    "strata_tower":   ((174, 122, 44, 255), (222, 168, 66, 255), (214, 204, 184, 255), (174, 162, 142, 255), (242, 198, 74, 255), (238, 182, 52, 255), "tower"),
}

thumbs = []
for name, spec in BUILDING_SPECS.items():
    p = os.path.join(WORLD_DIR, f"{name}.png")
    if not os.path.exists(p):
        continue
    old = Image.open(p)
    w, h = old.size
    im = draw_building(w, h, *spec)
    im.save(p)
    thumbs.append((name, im))
    print(f"Unified {name}.png ({w}x{h})")

# Also polish remaining small outdoor/indoor props with crisp dark outlines & harmonious contrast
for prop in ["windmill", "drill_rig", "sign", "crate", "plant", "amber_egg", "bed", "bookshelf", "computer", "lab_table", "machine", "stove", "table", "tv"]:
    p = os.path.join(WORLD_DIR, f"{prop}.png")
    if not os.path.exists(p):
        continue
    im = Image.open(p).convert("RGBA")
    rgb = ImageEnhance.Contrast(im.convert("RGB")).enhance(1.12)
    rgb = ImageEnhance.Color(rgb).enhance(1.10)
    arr = np.dstack([np.array(rgb), np.array(im)[:, :, 3]])
    polished = crisp_outline(Image.fromarray(arr, "RGBA"), (24, 20, 32, 255))
    polished.save(p)
print("Polished 14 world/interior props.")

# Preview contact sheet of unified buildings
cols = 7
rows = 2
sheet = Image.new("RGBA", (cols * 120, rows * 120), (34, 54, 42, 255))
d = ImageDraw.Draw(sheet)
for i, (name, im) in enumerate(thumbs[:14]):
    x, y = (i % cols) * 120, (i // cols) * 120
    sc = min(100 / max(1, im.width), 92 / max(1, im.height))
    nw, nh = max(1, int(im.width * sc)), max(1, int(im.height * sc))
    sheet.alpha_composite(im.resize((nw, nh), Image.NEAREST), (x + (120 - nw) // 2, y + 96 - nh))
    d.text((x + 8, y + 102), name[:14], fill=(248, 232, 168, 255))
sheet.save(PREVIEW)
print("Saved preview:", PREVIEW)
