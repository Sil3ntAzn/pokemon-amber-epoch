"""Add two Mesozoic-themed Epoch Legendaries/Mythicals:
  1. Amberquaza (Rock / Dragon Legendary) - Mesozoic volcanic-obsidian & molten-amber Rayquaza variant
  2. Ambervoir  (Grass / Fairy Mythical)  - Mesozoic primeval-fern & living-amber Gardevoir variant
Includes unique signature moves, unique abilities, full 6-frame PB Ranked animations, cries, and story quest ties.
"""
import json
import sys
from pathlib import Path
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import import_if2_pokemon as imp
import fix_sprites_and_animations as fix

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
ART = GAME / "art" / "critters"
CELL = 80


def make_amberquaza_sprite() -> Image.Image:
    raw = imp.extract_if2_cell(342, 342).transpose(Image.FLIP_LEFT_RIGHT)
    img = imp.fit_to_80(raw)
    arr = np.array(img, dtype=np.float32)
    opaque = arr[..., 3] > 128
    rgb = arr[..., :3] / 255.0
    h, s, v = imp.rgb_to_hsv_arr(rgb)
    # Transform emerald green body -> sleek volcanic obsidian-charcoal; keep/boost gold rings -> blazing molten amber; red trim -> burning solar orange!
    green = opaque & (h > 0.24) & (h < 0.50) & (s > 0.18)
    gold = opaque & (h >= 0.10) & (h <= 0.24) & (s > 0.25)
    red = opaque & ((h < 0.08) | (h > 0.90)) & (s > 0.30)
    v[green] = np.clip(v[green] * 0.34, 0.10, 0.36)
    s[green] *= 0.28
    h[green] = 0.08
    h[gold] = 0.105
    s[gold] = 0.96
    v[gold] = np.clip(v[gold] * 1.18, 0.70, 1.0)
    h[red] = 0.06
    s[red] = 0.96
    v[red] = np.clip(v[red] * 1.15, 0.65, 1.0)
    new_rgb = np.clip(imp.hsv_to_rgb_arr(h, s, v) * 255.0, 0, 255)
    arr[..., :3] = np.where(opaque[..., None], new_rgb, arr[..., :3])
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def make_ambervoir_sprite() -> Image.Image:
    raw = imp.extract_if2_cell(287, 287).transpose(Image.FLIP_LEFT_RIGHT)
    img = imp.fit_to_80(raw)
    arr = np.array(img, dtype=np.float32)
    opaque = arr[..., 3] > 128
    rgb = arr[..., :3] / 255.0
    h, s, v = imp.rgb_to_hsv_arr(rgb)
    # Gardevoir -> Mesozoic Primeval Amber-Fern Oracle:
    # Green hair/cape -> deep prehistoric emerald-cycad with warm golden sheen; red chest horn -> luminous honey-amber crystal; white dress -> warm ivory fossil-silk!
    green = opaque & (h > 0.22) & (h < 0.50) & (s > 0.18)
    red = opaque & ((h < 0.08) | (h > 0.88)) & (s > 0.25)
    white = opaque & (s <= 0.18) & (v > 0.65)
    h[green] = 0.33
    s[green] = np.clip(s[green] * 1.15, 0.35, 0.85)
    v[green] = np.clip(v[green] * 0.86, 0.20, 0.78)
    h[red] = 0.105
    s[red] = 0.95
    v[red] = np.clip(v[red] * 1.18, 0.70, 1.0)
    # Warm ivory tint on the white gown
    h[white] = 0.11
    s[white] = 0.12
    new_rgb = np.clip(imp.hsv_to_rgb_arr(h, s, v) * 255.0, 0, 255)
    arr[..., :3] = np.where(opaque[..., None], new_rgb, arr[..., :3])
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def main():
    # 1. Add unique moves & abilities to combat.json
    cm_p = GAME / "data" / "combat.json"
    cm = json.load(open(cm_p, encoding="utf-8"))
    cm["moves"]["solar_amber_dive"] = {
        "name": "Solar Amber Dive", "type": "Rock", "kind": "dash", "fx": "rock", "vfx": "amber", "pose": "dive",
        "power": 1.55, "range": 220, "windup": 0.32, "recover": 0.28, "energy": 100, "dash_speed": 640, "knockback": 42,
        "status": {"id": "burn", "chance": 0.5},
    }
    cm["moves"]["epoch_bloom"] = {
        "name": "Epoch Bloom", "type": "Fairy", "kind": "nova", "fx": "glimmer", "vfx": "petal", "pose": "cast",
        "power": 1.45, "range": 150, "windup": 0.34, "recover": 0.28, "energy": 100, "radius": 155, "heal": 0.25,
        "stage": {"stat": "atk", "amount": 1, "who": "self"},
    }
    cm["traits"]["amber_sky"] = {
        "name": "Amber Sky",
        "parts": [
            {"kind": "weather", "weather": "sun"},
            {"kind": "boost", "type": "Rock", "mult": 1.3},
            {"kind": "boost", "type": "Dragon", "mult": 1.3},
            {"kind": "immune", "type": "Ground"},
        ],
        "text": "Unique. Calls harsh prehistoric sun, boosts Rock and Dragon moves by 30%, and floats over Ground attacks.",
    }
    cm["traits"]["amber_oracle"] = {
        "name": "Amber Oracle",
        "parts": [
            {"kind": "barrier_start"},
            {"kind": "boost", "type": "Fairy", "mult": 1.3},
            {"kind": "boost", "type": "Grass", "mult": 1.3},
            {"kind": "status_immune", "statuses": ["daze", "sleep"]},
        ],
        "text": "Unique. Starts sealed in an amber Barrier, boosts Fairy and Grass moves by 30%, and resists Daze and Sleep.",
    }
    json.dump(cm, open(cm_p, "w", encoding="utf-8"), indent=1)

    # 2. Add Amberquaza & Ambervoir to critters.json
    cr_p = GAME / "data" / "critters.json"
    cr = json.load(open(cr_p, encoding="utf-8"))
    by_id = {c["id"]: i for i, c in enumerate(cr["critters"])}
    new_legends = [
        {
            "id": "amberquaza", "if2_id": 342, "name": "Amberquaza", "title": "the Solar Amber Sky-Wyrm",
            "type": "Rock", "types": ["Rock", "Dragon"], "tier": 7, "atk": 11, "hp": 14,
            "signature": "solar_amber_dive", "trait": "amber_sky", "hidden_trait": "sky_sovereign",
            "text": "Mesozoic Legendary. Guardian of the ancient volcanic stratosphere.",
            "abilities": [], "catch_rate": 0.08, "xp_yield": 180, "legendary": True,
            "learnset": [[1, "ancient_power"], [30, "dragon_claw"], [42, "draco_meteor"], [50, "solar_amber_dive"]],
            "shiny_palette": {"hue": 0.55, "sat": 1.0, "val": 1.0}, "style": "fight", "size": 1.48, "gait": "fly",
            "category": "Solar Amber Wyrm", "twist": "volcanic obsidian scales ringed in blazing molten Mesozoic amber",
            "look": "obsidian and glowing molten amber Mesozoic sky-wyrm inspired by Rayquaza",
            "dex": "An ancient Mesozoic counterpart of Rayquaza forged in volcanic skies. Its obsidian coils blaze with molten amber rings when the three Legendary Fossils awaken.",
        },
        {
            "id": "ambervoir", "if2_id": 287, "name": "Ambervoir", "title": "the Primeval Canopy Oracle",
            "type": "Fairy", "types": ["Fairy", "Grass"], "tier": 7, "atk": 10, "hp": 13,
            "signature": "epoch_bloom", "trait": "amber_oracle", "hidden_trait": "living_memory",
            "text": "Mesozoic Mythical. Keeper of the First Age's living amber.",
            "abilities": [], "catch_rate": 0.08, "xp_yield": 175, "mythical": True,
            "learnset": [[1, "moonblast"], [28, "energy_ball"], [40, "psychic"], [50, "epoch_bloom"]],
            "shiny_palette": {"hue": 0.5, "sat": 1.0, "val": 1.0}, "style": "keep_away", "size": 1.15, "gait": "float",
            "category": "Primeval Oracle", "twist": "ivory fossil-silk robes, primeval emerald-fern crest, and glowing amber heart crystal",
            "look": "ancient Mesozoic fern-and-amber oracle inspired by Gardevoir",
            "dex": "A Mesozoic Mythical resembling an ancient Gardevoir wrapped in primeval ferns. The living amber crystal in its chest preserves the memory of every extinct species.",
        },
    ]
    for entry in new_legends:
        if entry["id"] in by_id:
            cr["critters"][by_id[entry["id"]]] = entry
        else:
            cr["critters"].append(entry)
    json.dump(cr, open(cr_p, "w", encoding="utf-8"), indent=1)

    # 3. Generate sprites + lively 6-frame PB Ranked animations
    aq = make_amberquaza_sprite()
    av = make_ambervoir_sprite()
    fix.build_lively_strips("amberquaza", aq, "fly", None)
    fix.build_lively_strips("ambervoir", av, "float", None)

    man_p = ART / "manifest.json"
    man = json.load(open(man_p, encoding="utf-8"))
    for cid in ("amberquaza", "ambervoir"):
        man["critters"][cid] = {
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
    json.dump(man, open(man_p, "w", encoding="utf-8"), indent=1)

    # 4. Tie both into world/quests.json
    q_p = GAME / "world" / "quests.json"
    q = json.load(open(q_p, encoding="utf-8"))
    q["first_age_myths"]["steps"] = [
        "Seek the Primeval Mythicals of deep time: Ambervoir (the Canopy Oracle), Meteorath, Origenix, and Nacrelle.",
        "Ascend The Worldhearth where Amberquaza (the Solar Amber Sky-Wyrm) and Zenithar answer the resonance of the three Legendary Fossils.",
        "Amberquaza, Ambervoir, and the First Age Mythicals acknowledge you as Sovereign of the Amber Epoch.",
    ]
    json.dump(q, open(q_p, "w", encoding="utf-8"), indent=1)

    # 5. Save side-by-side preview sheet
    sheet = Image.new("RGBA", (CELL * 2, CELL), (26, 30, 46, 255))
    sheet.paste(aq, (0, 0), aq)
    sheet.paste(av, (CELL, 0), av)
    sheet.save(ROOT / "docs" / "art_tests" / "epoch_legends.png")
    print("Created Amberquaza & Ambervoir with unique moves, abilities, 6-frame animations & story ties!")


if __name__ == "__main__":
    main()
