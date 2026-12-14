"""Upgrade all imported Pokemon with PB Ranked-style 4-frame walk cycles (from InfiniteFusion2 Followers),
4-frame punchy attack animations, and hand-drawn custom Infinite Fusion sprites from Full Sprite pack 1-131.
"""
import io
import json
import zipfile
from pathlib import Path
from PIL import Image, ImageDraw
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
import import_if2_pokemon as imp

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
CRITTERS_ART = GAME / "art" / "critters"
FUSIONS_ART = GAME / "art" / "fusions"
FOLLOWERS = Path(r"D:\InfiniteFusion2\Graphics\Characters\Followers")
ZIP_PATH = Path(r"C:\Users\hermb\Downloads\Full Sprite pack 1-131 (October 2026).zip")
CELL = 80


def find_follower_sheet(name: str) -> Path | None:
    key = name.upper().replace("MEGA ", "").replace("PRIMAL ", "").replace(" X", "").replace(" ", "")
    for cand in [f"{key}.png", f"{key}_fly.png", f"{key}_1.png"]:
        p = FOLLOWERS / cand
        if p.exists():
            return p
    return None


def extract_walk_frames(spec: dict) -> bool:
    p = find_follower_sheet(spec["name"])
    if not p:
        return False
    im = Image.open(p).convert("RGBA")
    fw = im.width // 4
    fh = im.height // 4
    # RPG Maker XP follower sheet rows: 0=down, 1=left, 2=right, 3=up
    row = 2
    strip = Image.new("RGBA", (CELL * 4, CELL), (0, 0, 0, 0))
    for i in range(4):
        frame = im.crop((i * fw, row * fh, (i + 1) * fw, (row + 1) * fh))
        f80 = imp.fit_to_80(frame)
        twisted = imp.apply_mesozoic_twist(f80, spec["twist_style"], spec["if2_id"])
        strip.paste(twisted, (i * CELL, 0))
    strip.save(CRITTERS_ART / f"{spec['id']}_walk.png")
    return True


def upgrade_attack_4frame(spec: dict) -> None:
    """PB Ranked 4-frame attack: anticipation crouch -> rapid strike -> held impact flash -> recovery."""
    idle_path = CRITTERS_ART / f"{spec['id']}_idle.png"
    if not idle_path.exists():
        return
    base80 = Image.open(idle_path).convert("RGBA").crop((0, 0, CELL, CELL))
    f0 = imp.make_squash_frame(base80, 0.90, 1.08, -5, 0, 8.0)     # anticipation lean back
    f1 = imp.make_squash_frame(base80, 1.18, 0.88, 7, -2, -10.0)   # snap strike forward
    f2 = imp.make_squash_frame(base80, 1.14, 0.92, 9, -1, -6.0)    # held impact frame
    f3 = imp.make_squash_frame(base80, 1.02, 0.98, 2, 0, -1.0)     # follow-through
    atk = Image.new("RGBA", (CELL * 4, CELL), (0, 0, 0, 0))
    for i, fr in enumerate([f0, f1, f2, f3]):
        atk.paste(fr, (i * CELL, 0))
    atk.save(CRITTERS_ART / f"{spec['id']}_attack.png")


def extract_custom_fusions_from_zip(specs: list, max_fusions: int = 350) -> list:
    if not ZIP_PATH.exists():
        print("Custom sprite zip not found:", ZIP_PATH)
        return []
    # Map base IF2 id -> CritterClash species id (skip Mega/Primal duplicates sharing the same if2_id)
    if2_to_cid = {}
    for s in specs:
        if not s.get("form_of") and s["if2_id"] not in if2_to_cid:
            if2_to_cid[s["if2_id"]] = s["id"]
    FUSIONS_ART.mkdir(parents=True, exist_ok=True)
    extracted = []
    seen_pairs = set()
    with zipfile.ZipFile(ZIP_PATH) as z:
        # Collect exact main custom sprites CustomBattlers/<h>.<b>.png (prefer non-lettered primary custom sprite)
        candidates = {}
        for name in z.namelist():
            if not name.startswith("CustomBattlers/") or not name.endswith(".png"):
                continue
            stem = name[len("CustomBattlers/"):-4]
            if "." not in stem:
                continue
            parts = stem.split(".")
            if len(parts) != 2:
                continue
            h_s, b_s = parts
            # Allow primary "142.6" (priority 0) or alt "142.6a" (priority 1)
            alt = False
            while b_s and b_s[-1].isalpha():
                b_s = b_s[:-1]
                alt = True
            if not h_s.isdigit() or not b_s.isdigit():
                continue
            hi, bi = int(h_s), int(b_s)
            if hi in if2_to_cid and bi in if2_to_cid and hi != bi:
                key = (if2_to_cid[hi], if2_to_cid[bi])
                if key not in candidates or (not alt and candidates[key][1]):
                    candidates[key] = (name, alt)

        print(f"Found {len(candidates)} hand-drawn custom fusion pairs in zip for our Pokemon roster!")
        # Prioritize Mesozoic / Fossil / Starter / Titan pairs first, up to max_fusions
        priority = {"tyrantrum", "tyrunt", "aurorus", "amaura", "aerodactyl", "tyranitar", "garchomp",
                    "charizard", "venusaur", "blastoise", "pikachu", "rayquaza", "groudon", "kyogre",
                    "kabutops", "omastar", "rampardos", "bastiodon", "armaldo", "cradily", "tropius", "lapras", "salamence"}
        ordered = sorted(candidates.items(), key=lambda kv: (0 if (kv[0][0] in priority and kv[0][1] in priority) else 1, kv[0]))
        for (hid, bid), (zname, _alt) in ordered[:max_fusions]:
            try:
                raw = Image.open(io.BytesIO(z.read(zname))).convert("RGBA")
                raw = raw.transpose(Image.FLIP_LEFT_RIGHT)
                b80 = imp.fit_to_80(raw)
                idle = Image.new("RGBA", (CELL * 2, CELL), (0, 0, 0, 0))
                idle.paste(b80, (0, 0))
                idle.paste(imp.make_squash_frame(b80, 1.04, 0.96), (CELL, 0))
                idle.save(FUSIONS_ART / f"{hid}.{bid}_idle.png")
                extracted.append(f"{hid}.{bid}")
            except Exception as ex:
                print("skip", zname, ex)
    print(f"Extracted {len(extracted)} hand-drawn custom fusion sprites into game/art/fusions/!")
    return extracted


def main():
    walk_ok = 0
    for spec in imp.POKEMON_SPECS:
        if extract_walk_frames(spec):
            walk_ok += 1
        upgrade_attack_4frame(spec)
    print(f"Generated {walk_ok}/{len(imp.POKEMON_SPECS)} true 4-frame walk cycles + 4-frame PB Ranked attack strips.")

    # Update manifest.json so idle/walk/attack fps are tuned for snappy PB Ranked animation
    man_path = CRITTERS_ART / "manifest.json"
    if man_path.exists():
        man = json.load(open(man_path, encoding="utf-8"))
        crits = man.setdefault("critters", {})
        for spec in imp.POKEMON_SPECS:
            crits[spec["id"]] = {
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
        print("Updated art/critters/manifest.json with PB Ranked animation timings.")

    extracted = extract_custom_fusions_from_zip(imp.POKEMON_SPECS, max_fusions=320)
    # Render a showcase sheet of 24 hand-drawn custom fusions
    show = extracted[:24]
    if show:
        cols = 6
        rows = (len(show) + cols - 1) // cols
        sheet = Image.new("RGBA", (cols * CELL, rows * CELL), (28, 34, 52, 255))
        for i, pair in enumerate(show):
            im = Image.open(FUSIONS_ART / f"{pair}_idle.png").crop((0, 0, CELL, CELL))
            sheet.paste(im, ((i % cols) * CELL, (i // cols) * CELL), im)
        out_p = ROOT / "docs" / "art_tests" / "custom_fusions_sheet.png"
        sheet.save(out_p)
        print("Saved custom fusion showcase sheet:", out_p, sheet.size)


if __name__ == "__main__":
    main()
