"""
Generate 3 distinct sprites (Main Custom, Reference Alt #1, Reference Alt #2) for all 12
iconic Mesozoic x Pokemon / Legendary fusion pairs (36 sprites total!) in game/art/fusions/.
"""
import os
import numpy as np
from PIL import Image, ImageDraw
import sys
sys.path.insert(0, r"F:\CritterClash\tools")
from make_original_fusions import load0, outline, recolor_hsv, splice_clean, apply_reference_alt, PAIRS, OUT_DIR

PREVIEW3 = r"F:\CritterClash\docs\art_tests\original_fusions_3variants.png"


def apply_alt2(im, style2):
    """Third distinct custom fusion style per pair."""
    if style2 == "bone_fossil":
        # Ivory-Bone Ancient Fossil Skeleton with glowing amber eyes
        arr = np.array(im).astype(np.float32)
        a = arr[:, :, 3]
        gray = 0.30 * arr[:, :, 0] + 0.59 * arr[:, :, 1] + 0.11 * arr[:, :, 2]
        m = a > 20
        arr[m, 0] = np.clip(gray[m] * 1.12 + 34, 0, 255)
        arr[m, 1] = np.clip(gray[m] * 1.04 + 24, 0, 255)
        arr[m, 2] = np.clip(gray[m] * 0.82 + 8, 0, 255)
        return outline(Image.fromarray(arr.astype(np.uint8), "RGBA"), (34, 22, 16, 255))
    elif style2 == "astral_cosmos":
        # Deep indigo starlight cosmos with golden starlight shimmer
        out = recolor_hsv(im, hue_shift=0.62, sat_mult=1.22, val_mult=0.86, tint_rgb=(88, 72, 230), tint_k=0.38)
        return outline(out, (14, 12, 38, 255))
    elif style2 == "blood_moon":
        # Crimson & Obsidian Blood-Moon Scythe
        out = recolor_hsv(im, hue_shift=0.48, sat_mult=1.32, val_mult=0.86, tint_rgb=(220, 42, 68), tint_k=0.38)
        return outline(out, (32, 10, 16, 255))
    elif style2 == "amber_crystal":
        # Translucent glowing golden-honey fossil amber
        out = recolor_hsv(im, hue_shift=0.08, sat_mult=1.35, val_mult=1.12, tint_rgb=(255, 196, 48), tint_k=0.44)
        return outline(out, (42, 22, 8, 255))
    elif style2 == "magma_obsidian":
        # Jet-obsidian crust with blazing crimson-orange magma core
        out = recolor_hsv(im, hue_shift=-0.16, sat_mult=1.30, val_mult=0.78, tint_rgb=(245, 92, 32), tint_k=0.34)
        return outline(out, (24, 10, 10, 255))
    elif style2 == "aurora":
        # Northern Lights Emerald-Violet Borealis
        out = recolor_hsv(im, hue_shift=0.28, sat_mult=1.28, val_mult=1.08, tint_rgb=(92, 245, 188), tint_k=0.38)
        return outline(out, (14, 30, 32, 255))
    elif style2 == "solar_phoenix":
        # Radiant Sun-Gold & Crimson Phoenix Wyvern
        out = recolor_hsv(im, hue_shift=-0.12, sat_mult=1.35, val_mult=1.10, tint_rgb=(255, 148, 42), tint_k=0.40)
        return outline(out, (38, 16, 10, 255))
    elif style2 == "neon_abyss":
        # Deep-Sea Midnight & Bioluminescent Cyan-Magenta
        out = recolor_hsv(im, hue_shift=0.18, sat_mult=1.38, val_mult=0.84, tint_rgb=(56, 238, 242), tint_k=0.36)
        return outline(out, (10, 18, 34, 255))
    elif style2 == "autumn_maple":
        # Autumn Amber-Crimson Maple Canopy
        out = recolor_hsv(im, hue_shift=-0.22, sat_mult=1.26, val_mult=1.02, tint_rgb=(235, 118, 44), tint_k=0.40)
        return outline(out, (36, 18, 12, 255))
    elif style2 == "molten_gold":
        # Sovereign Molten Gold Armor
        out = recolor_hsv(im, hue_shift=0.12, sat_mult=1.30, val_mult=1.16, tint_rgb=(255, 212, 72), tint_k=0.42)
        return outline(out, (38, 24, 8, 255))
    elif style2 == "shadow_volt":
        # Midnight Shadow-Volt with neon electric highlights
        out = recolor_hsv(im, hue_shift=0.66, sat_mult=1.22, val_mult=0.78, tint_rgb=(112, 82, 238), tint_k=0.38)
        return outline(out, (14, 10, 30, 255))
    else:
        # Solar Dawn Seraph (radiant rose-gold & sunlit ivory)
        out = recolor_hsv(im, hue_shift=-0.26, sat_mult=1.18, val_mult=1.12, tint_rgb=(255, 184, 112), tint_k=0.38)
        return outline(out, (36, 20, 18, 255))


ALT2_SPECS = [
    ("bone_fossil", "Bone Fossil"),
    ("astral_cosmos", "Astral Wyrm"),
    ("blood_moon", "Blood Moon"),
    ("amber_crystal", "Amber Crystal"),
    ("magma_obsidian", "Obsidian Magma"),
    ("aurora", "Aurora Borealis"),
    ("solar_phoenix", "Solar Phoenix"),
    ("neon_abyss", "Neon Abyss"),
    ("autumn_maple", "Autumn Maple"),
    ("molten_gold", "Molten Gold"),
    ("shadow_volt", "Shadow Volt"),
    ("solar_dawn", "Solar Dawn"),
]

# Build 6x6 contact sheet showing all 12 pairs x 3 variants (Main, Alt1, Alt2)
sheet = Image.new("RGBA", (6 * 124, 6 * 128), (18, 20, 30, 255))
dr = ImageDraw.Draw(sheet)

for idx, ((h_id, b_id, hsh, tint, alt_style, alt1_lbl), (alt2_style, alt2_lbl)) in enumerate(zip(PAIRS, ALT2_SPECS)):
    main_p = os.path.join(OUT_DIR, f"{h_id}.{b_id}.png")
    alt1_p = os.path.join(OUT_DIR, f"{h_id}.{b_id}_alt1.png")
    main_im = Image.open(main_p).convert("RGBA")
    alt1_im = Image.open(alt1_p).convert("RGBA")
    alt2_im = apply_alt2(main_im, alt2_style)
    alt2_im.save(os.path.join(OUT_DIR, f"{h_id}.{b_id}_alt2.png"))

    for j, (im, lbl, bcol) in enumerate([
        (main_im, f"{h_id[:5]}.{b_id[:5]}", (90, 98, 138, 255)),
        (alt1_im, alt1_lbl[:14], (212, 168, 72, 255)),
        (alt2_im, alt2_lbl[:14], (108, 212, 224, 255)),
    ]):
        slot = idx * 3 + j
        cx = (slot % 6) * 124
        cy = (slot // 6) * 128
        dr.rectangle([cx + 2, cy + 2, cx + 122, cy + 126], fill=(28, 32, 48, 255), outline=bcol)
        sheet.alpha_composite(im.resize((96, 96), Image.NEAREST), (cx + 14, cy + 6))
        dr.text((cx + 8, cy + 106), lbl, fill=(244, 236, 200, 255))

sheet.save(PREVIEW3)
print(f"Generated 12 new _alt2 sprites (36 total across 12 pairs). Preview: {PREVIEW3}")
