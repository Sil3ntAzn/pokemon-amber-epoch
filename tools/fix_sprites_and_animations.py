"""Fix all sprite color bugs and upgrade all 161 species (48 Pokemon + 113 originals)
to lively multi-frame PB Ranked animations:
  - Authentic official Pokemon colors (no garish HSV hue mangling, no floating crystal/dot bugs)
  - Clean Mega/Primal form color palettes (e.g. true black + blue-flame Mega Charizard X)
  - 6-frame active battle-stance idle, 6-frame energetic walk/fly/stomp cycle,
    6-frame punchy PB Ranked attack, 3-frame hit, 3-frame dodge, 2-frame guard, 4-frame faint!
"""
import json
import math
from pathlib import Path
import numpy as np
from PIL import Image
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import import_if2_pokemon as imp

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
ART = GAME / "art" / "critters"
BACKUP = ROOT / "tools" / "raw" / "originals_pre_mesozoic_overhaul"
FOLLOWERS = Path(r"D:\InfiniteFusion2\Graphics\Characters\Followers")
CELL = 80


def find_follower_sheet(name: str):
    key = name.upper().replace("MEGA ", "").replace("PRIMAL ", "").replace(" X", "").replace(" ", "")
    for cand in [f"{key}.png", f"{key}_fly.png", f"{key}_1.png"]:
        p = FOLLOWERS / cand
        if p.exists():
            return p
    return None


def style_palette_clean(img: Image.Image, cid: str) -> Image.Image:
    """Keep 100% authentic official Pokemon colors! Only recolor true Mega/Primal variants cleanly."""
    arr = np.array(img, dtype=np.float32)
    alpha = arr[..., 3]
    opaque = alpha > 128
    if not opaque.any():
        return img
    rgb = arr[..., :3] / 255.0
    h, s, v = imp.rgb_to_hsv_arr(rgb)
    ys, xs = np.where(opaque)
    x0, x1 = int(xs.min()), int(xs.max())
    y0, y1 = int(ys.min()), int(ys.max())
    xs_grid = np.arange(CELL)[None, :]
    ys_grid = np.arange(CELL)[:, None]

    if cid == "mega_charizard_x":
        # Official Mega Charizard X: charcoal-black body, pale sky-blue belly, vivid azure wings & blue tail flame!
        # Tail flame is strictly the upper-left corner of the flipped Charizard sprite
        flame_box = (xs_grid < x0 + int((x1 - x0) * 0.42)) & (ys_grid < y0 + int((y1 - y0) * 0.48))
        orange = opaque & ((h < 0.13) | (h > 0.94)) & (s > 0.30) & (v > 0.18)
        yellow_belly = opaque & (h >= 0.11) & (h <= 0.22) & (s > 0.18) & (v > 0.45) & (~flame_box)
        tail_flame = opaque & flame_box & (h < 0.20) & (s > 0.35) & (v > 0.40)
        body_orange = orange & (~tail_flame) & (~yellow_belly)
        # Sleek obsidian charcoal scales
        v[body_orange] = np.clip(v[body_orange] * 0.34, 0.10, 0.32)
        s[body_orange] *= 0.22
        h[body_orange] = 0.61
        # Pale sky-blue belly
        h[yellow_belly] = 0.56
        s[yellow_belly] = 0.38
        v[yellow_belly] = np.clip(v[yellow_belly] * 0.98, 0.55, 0.95)
        # Vivid electric-blue tail flame
        h[tail_flame] = 0.56
        s[tail_flame] = 0.92
        v[tail_flame] = np.clip(v[tail_flame] * 1.15, 0.65, 1.0)
        # Vivid azure wing membranes
        wings = opaque & (h > 0.40) & (h < 0.62) & (s > 0.22)
        h[wings] = 0.57
        s[wings] = 0.92
        v[wings] = np.clip(v[wings] * 1.10, 0, 1)

    elif cid == "mega_tyranitar":
        # Authentic Mega Tyranitar: slightly deeper armored green + glowing crimson chest plates
        belly = opaque & (h > 0.48) & (h < 0.72) & (s > 0.20)
        h[belly] = 0.98
        s[belly] = 0.90
        v[belly] = np.clip(v[belly] * 1.15, 0, 1)

    elif cid == "mega_garchomp":
        # Authentic Mega Garchomp: deeper navy body + bright crimson belly & scythe highlights
        red_belly = opaque & ((h < 0.08) | (h > 0.90)) & (s > 0.30)
        s[red_belly] = np.clip(s[red_belly] * 1.20, 0, 1)
        v[red_belly] = np.clip(v[red_belly] * 1.10, 0, 1)
        blue_body = opaque & (h > 0.52) & (h < 0.72) & (s > 0.22)
        v[blue_body] *= 0.84

    elif cid == "primal_groudon":
        # Authentic Primal Groudon: deeper crimson plates + blazing golden-yellow magma lines
        dark_lines = opaque & (v < 0.24) & (v > 0.06) & (s < 0.5)
        h[dark_lines] = 0.11
        s[dark_lines] = 0.96
        v[dark_lines] = 0.95
        red_plates = opaque & ((h < 0.08) | (h > 0.92)) & (s > 0.35)
        v[red_plates] *= 0.85

    elif cid == "primal_kyogre":
        # Authentic Primal Kyogre: glowing luminous sapphire + bright cyan-white alpha runes
        red_lines = opaque & ((h < 0.08) | (h > 0.90)) & (s > 0.30)
        h[red_lines] = 0.53
        s[red_lines] = 0.65
        v[red_lines] = 1.0

    elif cid == "mega_rayquaza":
        # Authentic Mega Rayquaza: vibrant emerald + radiant gold delta rings
        gold = opaque & (h > 0.10) & (h < 0.22) & (s > 0.35)
        s[gold] = 0.98
        v[gold] = np.clip(v[gold] * 1.18, 0, 1)

    elif cid == "mega_aerodactyl":
        # Authentic Mega Aerodactyl: jagged slate-stone contrast + deeper violet wings
        wings = opaque & (h > 0.68) & (h < 0.88) & (s > 0.20)
        s[wings] = np.clip(s[wings] * 1.25, 0, 1)

    elif cid == "mega_venusaur":
        # Richer emerald leaves + vivid mega flower
        flower = opaque & ((h < 0.08) | (h > 0.88)) & (s > 0.28)
        s[flower] = np.clip(s[flower] * 1.25, 0, 1)
        v[flower] = np.clip(v[flower] * 1.08, 0, 1)

    elif cid == "mega_blastoise":
        # Deeper sapphire shell + brighter steel cannons
        blue = opaque & (h > 0.52) & (h < 0.68) & (s > 0.25)
        s[blue] = np.clip(s[blue] * 1.20, 0, 1)

    else:
        # Authentic official colors — clean micro-contrast only, ZERO hue mangling or floating artifacts!
        return img

    new_rgb = np.clip(imp.hsv_to_rgb_arr(h, s, v) * 255.0, 0, 255)
    arr[..., :3] = np.where(opaque[..., None], new_rgb, arr[..., :3])
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def build_lively_strips(cid: str, base80: Image.Image, gait: str, follower_frames=None) -> None:
    """Build visibly energetic PB Ranked multi-frame strips for every battle state."""
    # 1. IDLE (6 frames): lively fighting-game stance bounce, breathing, forward/back weight shift
    if gait in ("fly", "float"):
        idle_specs = [
            (1.00, 1.00,  0, -2,  0.0),
            (1.04, 0.95,  1, -5, -3.0),
            (1.02, 0.98,  2, -7, -4.0),
            (0.98, 1.03,  1, -5, -1.0),
            (0.96, 1.05,  0, -2,  2.0),
            (0.99, 1.02, -1, -1,  1.0),
        ]
    else:
        idle_specs = [
            (1.00, 1.00,  0,  0,  0.0),
            (1.06, 0.93,  1,  1, -3.0),
            (1.09, 0.90,  2,  1, -4.0),
            (1.03, 0.97,  1,  0, -1.0),
            (0.96, 1.05, -1, -2,  3.0),
            (0.98, 1.02,  0, -1,  1.5),
        ]
    idle = Image.new("RGBA", (CELL * 6, CELL), (0, 0, 0, 0))
    for i, (sx, sy, dx, dy, rot) in enumerate(idle_specs):
        idle.paste(imp.make_squash_frame(base80, sx, sy, dx, dy, rot), (i * CELL, 0))
    idle.save(ART / f"{cid}_idle.png")

    # 2. WALK (6 frames): energetic stride/hop/wing-beat (blending real Follower walk frames if available!)
    walk = Image.new("RGBA", (CELL * 6, CELL), (0, 0, 0, 0))
    walk_specs = [
        (1.00, 1.00,  0,  0,  0.0),
        (0.93, 1.08,  3, -5, -6.0),
        (0.96, 1.04,  4, -3, -4.0),
        (1.08, 0.91,  1,  1,  0.0),
        (0.93, 1.08, -2, -5,  6.0),
        (1.06, 0.93,  0,  1,  2.0),
    ]
    for i, (sx, sy, dx, dy, rot) in enumerate(walk_specs):
        src_fr = follower_frames[i % len(follower_frames)] if follower_frames else base80
        walk.paste(imp.make_squash_frame(src_fr, sx, sy, dx, dy, rot), (i * CELL, 0))
    walk.save(ART / f"{cid}_walk.png")

    # 3. ATTACK (6 frames): windup crouch -> coiled tension -> explosive lunge -> held strike -> follow-through -> recovery
    atk_specs = [
        (0.90, 1.10, -6,  0,  10.0),
        (0.86, 1.14, -8,  1,  14.0),
        (1.22, 0.85,  9, -3, -12.0),
        (1.16, 0.90, 11, -2,  -8.0),
        (1.08, 0.95,  6,  0,  -4.0),
        (1.02, 0.99,  2,  0,  -1.0),
    ]
    atk = Image.new("RGBA", (CELL * 6, CELL), (0, 0, 0, 0))
    for i, (sx, sy, dx, dy, rot) in enumerate(atk_specs):
        atk.paste(imp.make_squash_frame(base80, sx, sy, dx, dy, rot), (i * CELL, 0))
    atk.save(ART / f"{cid}_attack.png")

    # 4. HIT (3 frames): sharp recoil -> deep stagger -> stumble back
    hit_specs = [
        (1.14, 0.84, -7,  0, 16.0),
        (1.08, 0.90, -9,  1, 20.0),
        (0.98, 1.02, -4,  0,  8.0),
    ]
    hit = Image.new("RGBA", (CELL * 3, CELL), (0, 0, 0, 0))
    for i, (sx, sy, dx, dy, rot) in enumerate(hit_specs):
        hit.paste(imp.make_squash_frame(base80, sx, sy, dx, dy, rot), (i * CELL, 0))
    hit.save(ART / f"{cid}_hit.png")

    # 5. DODGE (3 frames): low duck -> evasive dash blur -> spring up
    dodge_specs = [
        (1.12, 0.82, -4,  3,  8.0),
        (0.88, 0.86, -9,  2, 16.0),
        (0.96, 1.04, -3, -2,  4.0),
    ]
    dodge = Image.new("RGBA", (CELL * 3, CELL), (0, 0, 0, 0))
    for i, (sx, sy, dx, dy, rot) in enumerate(dodge_specs):
        dodge.paste(imp.make_squash_frame(base80, sx, sy, dx, dy, rot), (i * CELL, 0))
    dodge.save(ART / f"{cid}_dodge.png")

    # 6. GUARD (2 frames): braced defensive pulse
    guard_specs = [
        (1.10, 0.88, -2, 2,  2.0),
        (1.14, 0.85, -3, 2,  4.0),
    ]
    guard = Image.new("RGBA", (CELL * 2, CELL), (0, 0, 0, 0))
    for i, (sx, sy, dx, dy, rot) in enumerate(guard_specs):
        guard.paste(imp.make_squash_frame(base80, sx, sy, dx, dy, rot), (i * CELL, 0))
    guard.save(ART / f"{cid}_guard.png")

    # 7. FAINT (4 frames): stagger -> heavy tilt -> tumble -> flat KO
    faint_specs = [
        (1.05, 0.94, -3, 1, 14.0),
        (1.10, 0.85, -5, 3, 30.0),
        (1.14, 0.76, -4, 5, 55.0),
        (1.16, 0.68, -2, 7, 78.0),
    ]
    faint = Image.new("RGBA", (CELL * 4, CELL), (0, 0, 0, 0))
    for i, (sx, sy, dx, dy, rot) in enumerate(faint_specs):
        faint.paste(imp.make_squash_frame(base80, sx, sy, dx, dy, rot), (i * CELL, 0))
    faint.save(ART / f"{cid}_faint.png")


def main():
    cr = json.load(open(GAME / "data" / "critters.json", encoding="utf-8"))
    man_path = ART / "manifest.json"
    man = json.load(open(man_path, encoding="utf-8")) if man_path.exists() else {"critters": {}}
    crits_man = man.setdefault("critters", {})

    pk_count = 0
    og_count = 0
    for c in cr["critters"]:
        cid = c["id"]
        gait = c.get("gait", "walk")
        if c.get("pokemon", False):
            # Re-extract clean official sprite from InfiniteFusion2 with authentic colors!
            if2_id = int(c["if2_id"])
            raw = imp.extract_if2_cell(if2_id, if2_id).transpose(Image.FLIP_LEFT_RIGHT)
            base80 = style_palette_clean(imp.fit_to_80(raw), cid)
            # Also extract authentic-color Follower walk frames if available
            foll_frames = None
            fp = find_follower_sheet(c["name"])
            if fp:
                fim = Image.open(fp).convert("RGBA")
                fw, fh = fim.width // 4, fim.height // 4
                foll_frames = [style_palette_clean(imp.fit_to_80(fim.crop((i * fw, 2 * fh, (i + 1) * fw, 3 * fh))), cid) for i in range(4)]
            build_lively_strips(cid, base80, gait, foll_frames)
            pk_count += 1
        else:
            # Restore clean original art from backup (fixing any earlier hue-shift/dot artifacts)
            bak = BACKUP / f"{cid}_idle.png"
            src_p = bak if bak.exists() else (ART / f"{cid}_idle.png")
            if not src_p.exists():
                continue
            sim = Image.open(src_p).convert("RGBA")
            scell = sim.height
            base80 = imp.fit_to_80(sim.crop((0, 0, scell, scell)))
            build_lively_strips(cid, base80, gait, None)
            og_count += 1

        crits_man[cid] = {
            "cell": CELL,
            "anims": {
                "idle": {"frames": 6, "fps": 9},
                "walk": {"frames": 6, "fps": 12},
                "attack": {"frames": 6, "fps": 16},
                "hit": {"frames": 3, "fps": 12},
                "dodge": {"frames": 3, "fps": 14},
                "guard": {"frames": 2, "fps": 8},
                "faint": {"frames": 4, "fps": 8},
            },
        }

    json.dump(man, open(man_path, "w", encoding="utf-8"), indent=1)
    print(f"Fixed colors & built lively multi-frame PB Ranked animations for {pk_count} Pokemon + {og_count} originals!")

    # Render clean verification contact sheet of the fixed Pokemon!
    ids = ['tyrunt','tyrantrum','amaura','aurorus','cranidos','rampardos','shieldon','bastiodon',
           'aerodactyl','mega_aerodactyl','kabutops','omastar','armaldo','cradily','tropius','lapras',
           'tyranitar','mega_tyranitar','garchomp','mega_garchomp','charizard','mega_charizard_x',
           'groudon','primal_groudon','kyogre','primal_kyogre','rayquaza','mega_rayquaza',
           'pikachu','venusaur','mega_venusaur','blastoise']
    cols = 8
    rows = (len(ids) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * CELL, rows * CELL), (30, 38, 56, 255))
    for i, cid in enumerate(ids):
        im = Image.open(ART / f"{cid}_idle.png").crop((0, 0, CELL, CELL))
        sheet.paste(im, ((i % cols) * CELL, (i // cols) * CELL), im)
    out_p = ROOT / "docs" / "art_tests" / "fixed_pokemon_sheet.png"
    sheet.save(out_p)
    print("Saved fixed Pokemon verification sheet:", out_p)


if __name__ == "__main__":
    main()
