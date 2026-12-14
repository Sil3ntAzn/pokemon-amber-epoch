"""Overhaul all 113 original CritterClash/Kindlewild creatures to fit the Mesozoic era
and PB Ranked 4-frame animation standard.

- Applies a type-matched Mesozoic visual twist (amber crystals, magma fissures, obsidian-gold horns,
  primeval cycad fronds, glacial frost-amber, abyssal sea-runes) to each original creature's sprite.
- Generates 4-frame PB Ranked attack strips and 4-frame walk cycles for every original creature.
- Updates critters.json twist/dex tags with prehistoric Mesozoic flavor while preserving all IDs & stats.
"""
import json
import shutil
from pathlib import Path
from PIL import Image
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import import_if2_pokemon as imp

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
ART = GAME / "art" / "critters"
BACKUP = ROOT / "tools" / "raw" / "originals_pre_mesozoic_overhaul"
CELL = 80

TYPE_TO_TWIST = {
    "Fire": ("magma", "glowing volcanic magma fissures and amber ember-crest"),
    "Water": ("coral", "luminous prehistoric sea-runes and reef-amber fin trim"),
    "Grass": ("moss", "primeval cycad fronds and golden Mesozoic amber pollen"),
    "Electric": ("amber", "crackling fossil-amber storm crystals along its crest"),
    "Ice": ("frost", "glacial permafrost crystals studded with ancient amber flecks"),
    "Rock": ("obsidian", "jagged volcanic obsidian plates and gilded fossil ridges"),
    "Ground": ("magma", "baked red-earth fossil armor with glowing tectonic seams"),
    "Dragon": ("obsidian", "ancient obsidian-gold primeval horns and amber scales"),
    "Flying": ("amber", "swept prehistoric amber-plumed crest and fossil wing-spurs"),
    "Dark": ("obsidian", "obsidian shadow-bone crest with glowing amber markings"),
    "Ghost": ("coral", "spectral ancient amber-wisp runes hovering along its form"),
    "Psychic": ("frost", "luminous star-amber fossil crystals pulsing with ancient energy"),
    "Steel": ("obsidian", "forged meteoric iron-obsidian plates with gold fossil trim"),
    "Poison": ("moss", "glowing primeval tar-amber venom sacs and jungle moss"),
    "Bug": ("amber", "crystallized golden Mesozoic amber carapace"),
    "Fighting": ("magma", "volcanic battle-scarred fossil plates and amber knuckle studs"),
    "Fairy": ("frost", "ancient moon-amber flower crystals from the primeval canopy"),
    "Normal": ("amber", "prehistoric amber-tufted mane and ancient bone markings"),
}


def make_walk_4frame(base80: Image.Image, gait: str) -> Image.Image:
    """Crisp PB Ranked 4-frame walk/hop/fly cycle from a creature's base 80x80 frame."""
    if gait in ("fly", "float"):
        frames = [
            imp.make_squash_frame(base80, 1.00, 1.00, 0, -2, 0.0),
            imp.make_squash_frame(base80, 1.04, 0.96, 1, -5, -3.0),
            imp.make_squash_frame(base80, 1.00, 1.00, 0, -3, 0.0),
            imp.make_squash_frame(base80, 0.97, 1.04, -1, 0, 3.0),
        ]
    elif gait == "stomp":
        frames = [
            imp.make_squash_frame(base80, 1.00, 1.00, 0, 0, 0.0),
            imp.make_squash_frame(base80, 0.96, 1.04, 2, -2, -4.0),
            imp.make_squash_frame(base80, 1.06, 0.94, 0, 1, 0.0),
            imp.make_squash_frame(base80, 0.96, 1.04, -2, -2, 4.0),
        ]
    else:
        frames = [
            imp.make_squash_frame(base80, 1.00, 1.00, 0, 0, 0.0),
            imp.make_squash_frame(base80, 0.94, 1.06, 2, -4, -5.0),
            imp.make_squash_frame(base80, 1.05, 0.95, 0, 0, 0.0),
            imp.make_squash_frame(base80, 0.94, 1.06, -2, -4, 5.0),
        ]
    strip = Image.new("RGBA", (CELL * 4, CELL), (0, 0, 0, 0))
    for i, fr in enumerate(frames):
        strip.paste(fr, (i * CELL, 0))
    return strip


def main():
    cr_path = GAME / "data" / "critters.json"
    cr = json.load(open(cr_path, encoding="utf-8"))
    BACKUP.mkdir(parents=True, exist_ok=True)

    processed = 0
    showcase = []
    for idx, c in enumerate(cr["critters"]):
        if c.get("pokemon", False):
            continue
        cid = c["id"]
        idle_p = ART / f"{cid}_idle.png"
        if not idle_p.exists():
            continue
        # Backup original idle once (so re-running is always idempotent!)
        bak_p = BACKUP / f"{cid}_idle.png"
        if not bak_p.exists():
            shutil.copy2(idle_p, bak_p)

        src = Image.open(bak_p).convert("RGBA")
        src_cell = src.height
        raw0 = src.crop((0, 0, src_cell, src_cell))
        base80 = imp.fit_to_80(raw0)

        t_style, t_desc = TYPE_TO_TWIST.get(c.get("type", "Normal"), ("amber", "prehistoric amber markings"))
        twisted = imp.apply_mesozoic_twist(base80, t_style, idx + 1000)

        # Write unified PB Ranked strips (2-frame idle, 4-frame walk, 4-frame attack, hit/dodge/guard/faint)
        imp.write_sprite_strips(cid, twisted)
        # Upgrade attack to 4-frame PB Ranked timing
        f0 = imp.make_squash_frame(twisted, 0.90, 1.08, -5, 0, 8.0)
        f1 = imp.make_squash_frame(twisted, 1.18, 0.88, 7, -2, -10.0)
        f2 = imp.make_squash_frame(twisted, 1.14, 0.92, 9, -1, -6.0)
        f3 = imp.make_squash_frame(twisted, 1.02, 0.98, 2, 0, -1.0)
        atk = Image.new("RGBA", (CELL * 4, CELL), (0, 0, 0, 0))
        for i, fr in enumerate([f0, f1, f2, f3]):
            atk.paste(fr, (i * CELL, 0))
        atk.save(ART / f"{cid}_attack.png")

        # Write 4-frame PB Ranked walk cycle
        walk = make_walk_4frame(twisted, c.get("gait", "walk"))
        walk.save(ART / f"{cid}_walk.png")

        # Update Mesozoic twist metadata if missing prehistoric flavor
        tw_old = c.get("twist", "")
        if "amber" not in tw_old.lower() and "fossil" not in tw_old.lower() and "obsidian" not in tw_old.lower() and "prehistoric" not in tw_old.lower() and "mesozoic" not in tw_old.lower():
            c["twist"] = f"{tw_old}; {t_desc}" if tw_old else t_desc
        processed += 1
        if len(showcase) < 24:
            showcase.append(cid)

    json.dump(cr, open(cr_path, "w", encoding="utf-8"), indent=1)
    print(f"Overhauled {processed} original creatures with Mesozoic twists + 4-frame PB Ranked animations!")

    # Update manifest.json timings for all overhauled originals
    man_path = ART / "manifest.json"
    if man_path.exists():
        man = json.load(open(man_path, encoding="utf-8"))
        crits = man.setdefault("critters", {})
        for c in cr["critters"]:
            if not c.get("pokemon", False):
                crits[c["id"]] = {
                    "cell": CELL,
                    "anims": {
                        "idle": {"frames": 2, "fps": 4},
                        "walk": {"frames": 4, "fps": 9},
                        "attack": {"frames": 4, "fps": 12},
                        "hit": {"frames": 1, "fps": 8},
                        "dodge": {"frames": 1, "fps": 8},
                        "guard": {"frames": 1, "fps": 8},
                        "faint": {"frames": 1, "fps": 6},
                    },
                }
        json.dump(man, open(man_path, "w", encoding="utf-8"), indent=1)

    # Render showcase sheet
    if showcase:
        cols = 6
        rows = (len(showcase) + cols - 1) // cols
        sheet = Image.new("RGBA", (cols * CELL, rows * CELL), (30, 38, 56, 255))
        for i, cid in enumerate(showcase):
            im = Image.open(ART / f"{cid}_idle.png").crop((0, 0, CELL, CELL))
            sheet.paste(im, ((i % cols) * CELL, (i // cols) * CELL), im)
        out_p = ROOT / "docs" / "art_tests" / "mesozoic_originals_sheet.png"
        sheet.save(out_p)
        print("Saved Mesozoic originals showcase sheet:", out_p, sheet.size)


if __name__ == "__main__":
    main()
