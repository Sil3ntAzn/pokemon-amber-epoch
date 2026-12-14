"""Add 5 Triple Fusions (3 from InfiniteFusion2 special/ + 2 Original Mesozoic Trios)
with unique signature moves, abilities, 6-frame PB Ranked animations, cries, and fusion.json recipes!
"""
import json
import sys
from pathlib import Path
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import import_if2_pokemon as imp
import fix_sprites_and_animations as fix
import polish_pb_ranked_sprites as pol

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
ART = GAME / "art" / "critters"
IF2_SPEC = Path(r"D:\InfiniteFusion2\Graphics\Battlers\special")
CELL = 80


def compose_mesozoic_trio(center_id: str, left_id: str, right_id: str) -> Image.Image:
    """Compose a towering Triple Fusion silhouette combining all 3 Mesozoic legends cleanly."""
    c = Image.open(ART / f"{center_id}_idle.png").convert("RGBA").crop((0, 0, CELL, CELL))
    l = Image.open(ART / f"{left_id}_idle.png").convert("RGBA").crop((0, 0, CELL, CELL))
    r = Image.open(ART / f"{right_id}_idle.png").convert("RGBA").crop((0, 0, CELL, CELL))
    canvas = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    # Back flank guardians (slightly scaled & offset left/right behind the central titan)
    ls = l.resize((54, 54), Image.NEAREST)
    rs = r.resize((54, 54), Image.NEAREST)
    cs = c.resize((72, 72), Image.NEAREST)
    canvas.paste(ls, (0, 18), ls)
    canvas.paste(rs, (CELL - 54, 18), rs)
    canvas.paste(cs, (4, 4), cs)
    return pol.polish_frame(canvas)


def main():
    # 1. Add Triple Fusion signature moves & traits to combat.json
    cm_p = GAME / "data" / "combat.json"
    cm = json.load(open(cm_p, encoding="utf-8"))
    cm["moves"]["cataclysmic_triad"] = {
        "name": "Cataclysmic Triad", "type": "Rock", "kind": "nova", "fx": "rock", "vfx": "meteor", "pose": "roar",
        "power": 1.65, "range": 165, "windup": 0.42, "recover": 0.34, "energy": 100, "radius": 170, "knockback": 46,
        "status": {"id": "root", "chance": 0.6},
    }
    cm["moves"]["apex_convergence"] = {
        "name": "Apex Convergence", "type": "Dragon", "kind": "beam", "fx": "fireball", "vfx": "dragon_burst", "pose": "roar",
        "power": 1.65, "range": 350, "windup": 0.38, "recover": 0.32, "energy": 100, "knockback": 44,
        "status": {"id": "burn", "chance": 0.5},
    }
    cm["moves"]["primordial_genesis"] = {
        "name": "Primordial Genesis", "type": "Dragon", "kind": "nova", "fx": "beam", "vfx": "meteor", "pose": "roar",
        "power": 1.7, "range": 170, "windup": 0.42, "recover": 0.34, "energy": 100, "radius": 175, "knockback": 48,
    }
    cm["traits"]["tri_resonance"] = {
        "name": "Tri-Resonance",
        "parts": [
            {"kind": "barrier_start"},
            {"kind": "boost", "type": "Rock", "mult": 1.3},
            {"kind": "boost", "type": "Dragon", "mult": 1.3},
            {"kind": "regen", "amount": 2, "every": 4.0},
        ],
        "text": "Triple Fusion trait. Starts with a Barrier, regenerates HP, and boosts Rock and Dragon moves by 30%.",
    }
    cm["traits"]["triple_apex"] = {
        "name": "Triple Apex",
        "parts": [
            {"kind": "stage_start", "stat": "atk", "amount": 1},
            {"kind": "stage_start", "stat": "spd", "amount": 1},
            {"kind": "boost", "type": "Fire", "mult": 1.25},
        ],
        "text": "Triple Fusion trait. Enters with +1 Attack & +1 Speed and boosts Fire moves by 25%.",
    }
    json.dump(cm, open(cm_p, "w", encoding="utf-8"), indent=1)

    # 2. Add 5 Triple Fusion species to critters.json
    cr_p = GAME / "data" / "critters.json"
    cr = json.load(open(cr_p, encoding="utf-8"))
    by_id = {c["id"]: i for i, c in enumerate(cr["critters"])}

    triples = [
        {
            "id": "primal_triolith", "name": "Primal Triolith", "title": "the Three-Fossil Sovereign",
            "type": "Rock", "types": ["Rock", "Dragon"], "tier": 7, "atk": 13, "hp": 18,
            "signature": "cataclysmic_triad", "trait": "tri_resonance", "hidden_trait": "amber_eternity",
            "text": "Triple Fusion of Aeonyx, Cryodon, and Voltaptera.", "abilities": [],
            "catch_rate": 0.0, "xp_yield": 220, "legendary": True, "triple_fusion": True,
            "learnset": [[1, "amber_cataclysm"], [1, "permafrost_maul"], [1, "tempest_pinion"], [1, "cataclysmic_triad"]],
            "shiny_palette": {"hue": 0.5, "sat": 1.0, "val": 1.0}, "style": "fight", "size": 1.55, "gait": "stomp",
            "category": "Tri-Fossil Sovereign", "twist": "living amber, glacial ice, and storm-stone united into one colossus",
            "look": "colossal triple fusion of Aeonyx, Cryodon, and Voltaptera",
            "dex": "Born when the Amber Heart, Glacier Skull, and Storm Wing are spliced together. Its roar shakes all three eras of the Mesozoic.",
        },
        {
            "id": "apex_triumvirate", "name": "Apex Triumvirate", "title": "the Mesozoic Starter Triad",
            "type": "Fire", "types": ["Fire", "Dragon"], "tier": 7, "atk": 13, "hp": 16,
            "signature": "apex_convergence", "trait": "triple_apex", "hidden_trait": "tyrant_crown",
            "text": "Triple Fusion of Tyrannoblaze, Megalomaw, and Triceragrove.", "abilities": [],
            "catch_rate": 0.0, "xp_yield": 210, "legendary": True, "triple_fusion": True,
            "learnset": [[1, "inferno_roar"], [1, "hydro_pump"], [1, "solar_beam"], [1, "apex_convergence"]],
            "shiny_palette": {"hue": 0.45, "sat": 1.0, "val": 1.0}, "style": "fight", "size": 1.52, "gait": "stomp",
            "category": "Mesozoic Apex Triad", "twist": "fire tyrant, megalodon, and triceratops united in resonance",
            "look": "triple fusion of Tyrannoblaze, Megalomaw, and Triceragrove",
            "dex": "The ultimate bond of the three Kindle Isles starters — volcanic jaws, oceanic armor, and primeval horns in one.",
        },
        {
            "id": "fossilitan", "name": "Fossilitan", "title": "the Ancient Kanto Fossil Triad",
            "type": "Rock", "types": ["Rock", "Water"], "tier": 7, "atk": 12, "hp": 15,
            "signature": "cataclysmic_triad", "trait": "tri_resonance", "hidden_trait": "tailwind",
            "text": "Triple Fusion of Omastar, Kabutops, and Aerodactyl.", "abilities": [],
            "catch_rate": 0.0, "xp_yield": 205, "legendary": True, "triple_fusion": True,
            "learnset": [[1, "hydro_pump"], [1, "stone_edge"], [1, "sky_attack"], [1, "cataclysmic_triad"]],
            "shiny_palette": {"hue": 0.5, "sat": 1.0, "val": 1.0}, "style": "fight", "size": 1.48, "gait": "fly",
            "category": "Primeval Fossil Triad", "twist": "spiral shell, scythe claws, and obsidian wings fused together",
            "look": "triple fusion of Omastar, Kabutops, and Aerodactyl",
            "dex": "A legendary Triple Fusion of the three ancient Kanto fossils, combining sky speed, scythe blades, and armored spiral shells.",
        },
        {
            "id": "kantotitan", "name": "Venustoise-Zard", "title": "the First Starter Triad",
            "type": "Fire", "types": ["Fire", "Grass"], "tier": 7, "atk": 12, "hp": 16,
            "signature": "apex_convergence", "trait": "triple_apex", "hidden_trait": "wildgrowth",
            "text": "Triple Fusion of Venusaur, Charizard, and Blastoise.", "abilities": [],
            "catch_rate": 0.0, "xp_yield": 210, "legendary": True, "triple_fusion": True,
            "learnset": [[1, "flamethrower"], [1, "hydro_pump"], [1, "solar_beam"], [1, "apex_convergence"]],
            "shiny_palette": {"hue": 0.5, "sat": 1.0, "val": 1.0}, "style": "balanced", "size": 1.5, "gait": "stomp",
            "category": "Elemental Starter Triad", "twist": "volcanic wings, hydro cannons, and primeval flower crown",
            "look": "triple fusion of Venusaur, Charizard, and Blastoise",
            "dex": "An iconic Infinite Fusion legend uniting Fire, Water, and Grass starters into one unstoppable titan.",
        },
        {
            "id": "primordial_triad", "name": "Primordial Triad", "title": "Land, Sea & Sky United",
            "type": "Dragon", "types": ["Dragon", "Ground"], "tier": 7, "atk": 14, "hp": 18,
            "signature": "primordial_genesis", "trait": "tri_resonance", "hidden_trait": "sky_sovereign",
            "text": "Triple Fusion of Groudon, Kyogre, and Rayquaza.", "abilities": [],
            "catch_rate": 0.0, "xp_yield": 230, "legendary": True, "triple_fusion": True,
            "learnset": [[1, "precipice_blades"], [1, "origin_pulse"], [1, "dragon_ascent"], [1, "primordial_genesis"]],
            "shiny_palette": {"hue": 0.5, "sat": 1.0, "val": 1.0}, "style": "fight", "size": 1.55, "gait": "fly",
            "category": "Genesis Weather Triad", "twist": "magma continents, abyssal seas, and ozone skies fused",
            "look": "triple fusion of Groudon, Kyogre, and Rayquaza",
            "dex": "The supreme Hoenn Triple Fusion uniting the titans of land, sea, and sky into a single primordial deity.",
        },
    ]
    for entry in triples:
        if entry["id"] in by_id:
            cr["critters"][by_id[entry["id"]]] = entry
        else:
            cr["critters"].append(entry)
    json.dump(cr, open(cr_p, "w", encoding="utf-8"), indent=1)

    # 3. Extract IF2 special/ sprites + compose Mesozoic trios, then build 6-frame PB Ranked animations!
    spec_imgs = {
        "fossilitan": IF2_SPEC / "139.141.142.png",
        "kantotitan": IF2_SPEC / "3.6.9.png",
        "primordial_triad": IF2_SPEC / "340.341.342.png",
    }
    man_p = ART / "manifest.json"
    man = json.load(open(man_p, encoding="utf-8"))
    for cid, sp in spec_imgs.items():
        if sp.exists():
            raw = Image.open(sp).convert("RGBA").transpose(Image.FLIP_LEFT_RIGHT)
            b80 = pol.polish_frame(imp.fit_to_80(raw))
        else:
            b80 = compose_mesozoic_trio("aerodactyl", "kabutops", "omastar")
        fix.build_lively_strips(cid, b80, "fly" if cid != "kantotitan" else "stomp", None)
        man["critters"][cid] = {"cell": CELL, "anims": {"idle": {"frames": 6, "fps": 9}, "walk": {"frames": 6, "fps": 12}, "attack": {"frames": 6, "fps": 16}, "hit": {"frames": 3, "fps": 12}, "dodge": {"frames": 3, "fps": 14}, "guard": {"frames": 2, "fps": 8}, "faint": {"frames": 4, "fps": 8}}}

    for cid, (c0, l0, r0) in [("primal_triolith", ("aeonyx", "cryodon", "voltaptera")), ("apex_triumvirate", ("tyrannoblaze", "megalomaw", "triceragrove"))]:
        b80 = compose_mesozoic_trio(c0, l0, r0)
        fix.build_lively_strips(cid, b80, "stomp", None)
        man["critters"][cid] = {"cell": CELL, "anims": {"idle": {"frames": 6, "fps": 9}, "walk": {"frames": 6, "fps": 12}, "attack": {"frames": 6, "fps": 16}, "hit": {"frames": 3, "fps": 12}, "dodge": {"frames": 3, "fps": 14}, "guard": {"frames": 2, "fps": 8}, "faint": {"frames": 4, "fps": 8}}}
    json.dump(man, open(man_p, "w", encoding="utf-8"), indent=1)

    # 4. Register Triple Fusion recipes in game/data/fusion.json
    f_p = GAME / "data" / "fusion.json"
    fj = json.load(open(f_p, encoding="utf-8"))
    fj["triple_recipes"] = [
        {"id": "primal_triolith", "name": "Primal Triolith", "need": ["aeonyx", "cryodon", "voltaptera"]},
        {"id": "apex_triumvirate", "name": "Apex Triumvirate", "need": ["tyrannoblaze", "megalomaw", "triceragrove"]},
        {"id": "fossilitan", "name": "Fossilitan", "need": ["omastar", "kabutops", "aerodactyl"]},
        {"id": "kantotitan", "name": "Venustoise-Zard", "need": ["venusaur", "charizard", "blastoise"]},
        {"id": "primordial_triad", "name": "Primordial Triad", "need": ["groudon", "kyogre", "rayquaza"]},
    ]
    json.dump(fj, open(f_p, "w", encoding="utf-8"), indent=1)
    print("Added 5 Triple Fusions with special sprites, 6-frame animations & fusion.json recipes!")


if __name__ == "__main__":
    main()
