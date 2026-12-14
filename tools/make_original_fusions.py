"""
Generate 24 original custom Fusion sprites (12 iconic Mesozoic x Pokemon / Legendary pairs,
each with a cohesive Main custom fusion sprite + an Infinite Fusion 2-style themed/reference Alt1!)
saved in game/art/fusions/<head>.<body>.png and <head>.<body>_alt1.png.
"""
import os
import numpy as np
from PIL import Image, ImageDraw

CRIT_DIR = r"F:\CritterClash\game\art\critters"
OUT_DIR = r"F:\CritterClash\game\art\fusions"
PREVIEW = r"F:\CritterClash\docs\art_tests\original_fusions_sheet.png"


def load0(cid):
    im = Image.open(os.path.join(CRIT_DIR, f"{cid}_idle.png")).convert("RGBA")
    return im.crop((0, 0, im.height, im.height)).resize((80, 80), Image.NEAREST)


def outline(im, col=(18, 16, 26, 255)):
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


def recolor_hsv(im, hue_shift=0.0, sat_mult=1.0, val_mult=1.0, tint_rgb=None, tint_k=0.0):
    arr = np.array(im)
    a = arr[:, :, 3]
    hsv = np.array(im.convert("RGB").convert("HSV")).astype(np.float32)
    hsv[:, :, 0] = (hsv[:, :, 0] + hue_shift * 255.0) % 256.0
    hsv[:, :, 1] = np.clip(hsv[:, :, 1] * sat_mult, 0, 255)
    hsv[:, :, 2] = np.clip(hsv[:, :, 2] * val_mult, 0, 255)
    rgb = np.array(Image.fromarray(hsv.astype(np.uint8), "HSV").convert("RGB")).astype(np.float32)
    if tint_rgb is not None and tint_k > 0.0:
        m = (a > 20) & ((rgb[:, :, 0] + rgb[:, :, 1] + rgb[:, :, 2]) > 90)
        for ch in range(3):
            rgb[m, ch] = np.clip(rgb[m, ch] * (1.0 - tint_k) + tint_rgb[ch] * tint_k, 0, 255)
    return Image.fromarray(np.dstack([rgb.astype(np.uint8), a]), "RGBA")


def splice_clean(head_id, body_id, hue_shift=0.0, tint_rgb=None, tint_k=0.38):
    """Cohesive single-silhouette custom fusion: transfers Head's signature palette, highlights & crest accents onto Body cleanly (zero double-heads)."""
    h_im = load0(head_id)
    b_im = load0(body_id)
    # Extract Head's dominant vibrant color to infuse into Body's armor/scales!
    harr = np.array(h_im)
    hm = (harr[:, :, 3] > 20) & ((harr[:, :, 0].astype(int) + harr[:, :, 1].astype(int) + harr[:, :, 2].astype(int)) > 110)
    if np.any(hm):
        h_rgb = np.median(harr[hm, :3], axis=0)
        blend_rgb = (
            int(0.55 * h_rgb[0] + 0.45 * tint_rgb[0]),
            int(0.55 * h_rgb[1] + 0.45 * tint_rgb[1]),
            int(0.55 * h_rgb[2] + 0.45 * tint_rgb[2]),
        ) if tint_rgb else (int(h_rgb[0]), int(h_rgb[1]), int(h_rgb[2]))
    else:
        blend_rgb = tint_rgb
    b_harm = recolor_hsv(b_im, hue_shift=hue_shift, sat_mult=1.14, tint_rgb=blend_rgb, tint_k=tint_k)
    return outline(b_harm)


def apply_reference_alt(im, style):
    """Create a distinct, awesome Infinite Fusion 2-style themed / Easter-egg Alt1 variant!"""
    if style == "mecha":
        # Mechagodzilla / Mecha-Tyrant: chrome steel armor + glowing crimson visor!
        arr = np.array(im).astype(np.float32)
        a = arr[:, :, 3]
        gray = 0.30 * arr[:, :, 0] + 0.59 * arr[:, :, 1] + 0.11 * arr[:, :, 2]
        m = a > 20
        arr[m, 0] = np.clip(gray[m] * 0.92 + 18, 0, 255)
        arr[m, 1] = np.clip(gray[m] * 0.98 + 22, 0, 255)
        arr[m, 2] = np.clip(gray[m] * 1.12 + 34, 0, 255)
        out = Image.fromarray(arr.astype(np.uint8), "RGBA")
        d = ImageDraw.Draw(out)
        bb = out.getbbox()
        if bb:
            vx, vy = (bb[0] + bb[2]) // 2 + 4, bb[1] + (bb[3] - bb[1]) // 4
            d.rectangle([vx - 5, vy - 2, vx + 7, vy + 1], fill=(255, 42, 62, 255))
            d.rectangle([vx - 3, vy - 1, vx + 5, vy], fill=(255, 220, 220, 255))
        return outline(out, (16, 20, 32, 255))
    elif style == "shenron":
        # Golden Shenron / Eternal Wish Dragon tribute (emerald scales + blazing gold + glowing orange orb!)
        out = recolor_hsv(im, hue_shift=0.22, sat_mult=1.25, tint_rgb=(60, 205, 95), tint_k=0.35)
        d = ImageDraw.Draw(out)
        # Floating 4-star amber Dragon Ball orb
        d.ellipse([54, 14, 68, 28], fill=(255, 168, 32, 255), outline=(92, 34, 8, 255))
        d.ellipse([57, 17, 61, 21], fill=(255, 244, 176, 255))
        for sx, sy in [(61, 21), (63, 23), (59, 23), (61, 19)]:
            d.point((sx, sy), fill=(210, 32, 24, 255))
        return outline(out, (14, 28, 18, 255))
    elif style == "blue_flame":
        # Obsidian Blue-Flame Sovereign (Mega Charizard X tribute!)
        out = recolor_hsv(im, hue_shift=0.55, sat_mult=1.18, val_mult=0.88, tint_rgb=(46, 178, 255), tint_k=0.32)
        return outline(out, (12, 18, 36, 255))
    elif style == "valkyrie":
        # Silver-Gold First-Age Valkyrie
        out = recolor_hsv(im, hue_shift=-0.12, sat_mult=0.75, val_mult=1.10, tint_rgb=(245, 215, 128), tint_k=0.32)
        return outline(out, (24, 20, 34, 255))
    elif style == "pharaoh":
        # Royal Lapis & Gold Pharaoh Colossus
        out = recolor_hsv(im, hue_shift=0.45, sat_mult=1.20, tint_rgb=(58, 118, 224), tint_k=0.34)
        return outline(out, (16, 18, 38, 255))
    elif style == "prism":
        # Diamond Prism Glacial Crystal
        out = recolor_hsv(im, hue_shift=0.06, sat_mult=1.15, val_mult=1.14, tint_rgb=(135, 242, 255), tint_k=0.36)
        return outline(out, (14, 28, 48, 255))
    elif style == "cyber":
        # Neon Electric-Cyan Cyber Wyvern
        out = recolor_hsv(im, hue_shift=0.38, sat_mult=1.30, tint_rgb=(64, 238, 255), tint_k=0.35)
        return outline(out, (12, 20, 38, 255))
    elif style == "crimson_primal":
        # Crimson-Gold Primal Leviathan
        out = recolor_hsv(im, hue_shift=0.42, sat_mult=1.22, tint_rgb=(235, 68, 72), tint_k=0.36)
        return outline(out, (32, 12, 18, 255))
    elif style == "sakura":
        # Cherry-Blossom Sakura World-Tree
        out = recolor_hsv(im, hue_shift=0.68, sat_mult=1.12, val_mult=1.08, tint_rgb=(255, 168, 206), tint_k=0.36)
        return outline(out, (36, 16, 28, 255))
    elif style == "obsidian_magma":
        # Obsidian Volcanic Crust & Incandescent Gold Veins
        out = recolor_hsv(im, hue_shift=-0.04, sat_mult=1.25, val_mult=0.82, tint_rgb=(255, 138, 34), tint_k=0.30)
        return outline(out, (24, 10, 10, 255))
    elif style == "super_gold":
        # Super-Saiyan / Voltaic Golden Aura Rex
        out = recolor_hsv(im, hue_shift=0.10, sat_mult=1.35, val_mult=1.14, tint_rgb=(255, 224, 68), tint_k=0.38)
        return outline(out, (36, 22, 8, 255))
    else:
        # Eclipse Astral Cosmos
        out = recolor_hsv(im, hue_shift=0.72, sat_mult=1.18, val_mult=0.92, tint_rgb=(142, 92, 242), tint_k=0.35)
        return outline(out, (18, 12, 36, 255))


PAIRS = [
    ("tyrantrum", "charizard", 0.02, (235, 128, 52), "blue_flame", "Obsidian Blue-Flame"),
    ("amberquaza", "rayquaza", -0.05, (248, 176, 54), "shenron", "Eternal Wish Dragon"),
    ("ambervoir", "garchomp", 0.04, (98, 214, 132), "valkyrie", "First-Age Valkyrie"),
    ("tyrantrum", "tyrannoblaze", 0.00, (235, 92, 48), "mecha", "Mecha-Tyrant"),
    ("aeonyx", "tyranitar", 0.08, (238, 178, 62), "pharaoh", "Pharaoh Colossus"),
    ("cryodon", "aurorus", 0.02, (112, 218, 255), "prism", "Glacial Prism"),
    ("voltaptera", "aerodactyl", 0.06, (252, 206, 68), "cyber", "Cyber-Volt Wyvern"),
    ("megalomaw", "kyogre", -0.04, (54, 152, 232), "crimson_primal", "Crimson Leviathan"),
    ("triceragrove", "venusaur", 0.03, (88, 198, 92), "sakura", "Sakura World-Tree"),
    ("tyrannoblaze", "groudon", 0.00, (242, 84, 42), "obsidian_magma", "Obsidian Magma"),
    ("pikachu", "tyrantrum", 0.08, (255, 216, 62), "super_gold", "Voltaic Super-Rex"),
    ("amberquaza", "ambervoir", -0.02, (244, 184, 72), "eclipse", "Eclipse Oracle"),
]

os.makedirs(OUT_DIR, exist_ok=True)
sheet = Image.new("RGBA", (6 * 136, 4 * 140), (18, 20, 30, 255))
dr = ImageDraw.Draw(sheet)

for idx, (h_id, b_id, hsh, tint, alt_style, alt_label) in enumerate(PAIRS):
    main_im = splice_clean(h_id, b_id, hue_shift=hsh, tint_rgb=tint, tint_k=0.22)
    alt_im = apply_reference_alt(main_im, alt_style)
    main_im.save(os.path.join(OUT_DIR, f"{h_id}.{b_id}.png"))
    alt_im.save(os.path.join(OUT_DIR, f"{h_id}.{b_id}_alt1.png"))
    # Place Main + Alt1 side-by-side on the contact sheet
    for j, (im, tag) in enumerate([(main_im, f"{h_id[:6]}.{b_id[:6]}"), (alt_im, alt_label[:16])]):
        slot = idx * 2 + j
        cx = (slot % 6) * 136
        cy = (slot // 6) * 140
        dr.rectangle([cx + 3, cy + 3, cx + 133, cy + 137], fill=(28, 32, 48, 255), outline=(188, 148, 68, 255) if j == 1 else (86, 94, 132, 255))
        sheet.alpha_composite(im.resize((104, 104), Image.NEAREST), (cx + 16, cy + 8))
        dr.text((cx + 8, cy + 116), tag, fill=(255, 224, 132, 255) if j == 1 else (216, 224, 248, 255))

sheet.save(PREVIEW)
print(f"Generated {len(PAIRS) * 2} original custom & reference fusion sprites. Preview: {PREVIEW}")
