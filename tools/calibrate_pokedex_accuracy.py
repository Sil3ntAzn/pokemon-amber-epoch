"""
Audit and calibrate accurate Pokedex height (m) and weight (kg) across all 168 species
in game/data/critters.json:
- Exact official Pokedex heights & weights for all ported Pokemon & Mega/Primal forms.
- Anatomically consistent heights & weights for all original Mesozoic critters, Primals,
  Legendary Fossils, Epoch Legends, and Triple Fusions.
"""
import json

CRIT_PATH = r"F:\CritterClash\game\data\critters.json"

# (height_m, weight_kg) — exact official Pokedex values for Pokemon + lore-accurate values for originals
EXACT_HW = {
    # Ported Pokemon (official Pokedex height in m, weight in kg)
    "pikachu": (0.4, 6.0), "raichu": (0.8, 30.0), "eevee": (0.3, 6.5),
    "bulbasaur": (0.7, 6.9), "ivysaur": (1.0, 13.0), "venusaur": (2.0, 100.0), "mega_venusaur": (2.4, 155.5),
    "charmander": (0.6, 8.5), "charmeleon": (1.1, 19.0), "charizard": (1.7, 90.5),
    "mega_charizard_x": (1.7, 110.5), "mega_charizard_y": (1.7, 100.5),
    "squirtle": (0.5, 9.0), "wartortle": (1.0, 22.5), "blastoise": (1.6, 85.5), "mega_blastoise": (1.6, 101.1),
    "omanyte": (0.4, 7.5), "omastar": (1.0, 35.0),
    "kabuto": (0.5, 11.5), "kabutops": (1.3, 40.5),
    "aerodactyl": (1.8, 59.0), "mega_aerodactyl": (2.1, 79.0),
    "lileep": (1.0, 23.8), "cradily": (1.5, 60.4),
    "anorith": (0.7, 12.5), "armaldo": (1.5, 68.2),
    "cranidos": (0.9, 31.5), "rampardos": (1.6, 102.5),
    "shieldon": (0.5, 57.0), "bastiodon": (1.3, 149.5),
    "tirtouga": (0.7, 16.5), "carracosta": (1.2, 81.0),
    "archen": (0.5, 9.5), "archeops": (1.4, 32.0),
    "tyrunt": (0.8, 26.0), "tyrantrum": (2.5, 270.0),
    "amaura": (1.3, 25.2), "aurorus": (2.7, 225.0),
    "tropius": (2.0, 100.0), "lapras": (2.5, 220.0),
    "dratini": (1.8, 3.3), "dragonair": (4.0, 16.5), "dragonite": (2.2, 210.0),
    "larvitar": (0.6, 72.0), "pupitar": (1.2, 152.0), "tyranitar": (2.0, 202.0), "mega_tyranitar": (2.5, 255.0),
    "gible": (0.7, 20.5), "gabite": (1.4, 56.0), "garchomp": (1.9, 95.0), "mega_garchomp": (1.9, 95.0),
    "bagon": (0.6, 42.1), "salamence": (1.5, 102.6), "mega_salamence": (1.8, 112.6),
    "beldum": (0.6, 95.2), "metagross": (1.6, 550.0), "mega_metagross": (2.5, 942.9),
    "riolu": (0.7, 20.2), "lucario": (1.2, 54.0), "mega_lucario": (1.3, 57.5),
    "ralts": (0.4, 6.6), "gardevoir": (1.6, 48.4), "mega_gardevoir": (1.6, 48.4),
    "gastly": (1.3, 0.1), "gengar": (1.5, 40.5), "mega_gengar": (1.4, 40.5),
    "scizor": (1.8, 118.0), "snorlax": (2.1, 460.0), "gyarados": (6.5, 235.0),
    "torchic": (0.4, 2.5), "blaziken": (1.9, 52.0), "treecko": (0.5, 5.0), "sceptile": (1.7, 52.2),
    "mudkip": (0.4, 7.6), "swampert": (1.5, 81.9),
    "mewtwo": (2.0, 122.0), "lugia": (5.2, 216.0), "ho_oh": (3.8, 199.0),
    "groudon": (3.5, 950.0), "primal_groudon": (5.0, 999.7),
    "kyogre": (4.5, 352.0), "primal_kyogre": (9.8, 430.0),
    "rayquaza": (7.0, 206.5), "mega_rayquaza": (10.8, 392.0),
    # Epoch Legends, 3 Legendary Fossils, Primals & Original Dinosaurs/Titans
    "amberquaza": (7.4, 248.0),
    "ambervoir": (1.7, 54.0),
    "aeonyx": (3.4, 740.0),
    "cryodon": (3.2, 680.0),
    "voltaptera": (3.0, 245.0),
    "tyrannoblaze": (2.6, 285.0),
    "megalomaw": (3.1, 340.0),
    "triceragrove": (2.5, 310.0),
    "pyrrhosk": (3.2, 420.0),
    "morrowisp": (2.4, 48.0),
    "fulgaron": (2.9, 380.0),
    "sarcolith": (3.0, 490.0),
    "thalassyr": (4.2, 340.0),
    "aurelith": (3.6, 440.0),
    "elderbough": (3.8, 480.0),
    "echo": (1.5, 12.0),
    "nyxaurel": (5.4, 410.0),
    "zenithar": (6.2, 520.0),
    "zenithar_ascended": (8.5, 820.0),
    "meteorath": (2.6, 360.0),
    "origenix": (1.8, 42.0),
    "nacrelle": (1.4, 28.0),
    "primal_triolith": (5.8, 960.0),
    "apex_triumvirate": (4.6, 780.0),
    "fossilitan": (3.8, 520.0),
    "kantotitan": (3.4, 420.0),
    "primordial_triad": (9.2, 999.9),
    # Key originals tuned for anatomy (raptors light, golems/shells heavy, wisps/ghosts very light)
    "raptoryx": (1.5, 48.0),
    "gravelgolem": (1.7, 300.0),
    "titanshell": (2.4, 385.0),
    "abyssmaw": (2.2, 215.0),
    "elderoak": (2.8, 320.0),
    "wisplet": (0.4, 0.8),
    "lumiwisp": (0.5, 1.4),
    "glimmite": (0.3, 1.2),
    "pteryl": (0.6, 4.5),
    "sparkit": (0.4, 6.2),
    "pebblit": (0.4, 22.0),
}

with open(CRIT_PATH, "r", encoding="utf-8") as f:
    data = json.load(f)

for c in data["critters"]:
    cid = c["id"]
    if cid in EXACT_HW:
        h, w = EXACT_HW[cid]
    else:
        sz = float(c.get("size", 1.0))
        types = c.get("types", [c.get("type", "Normal")])
        cat = str(c.get("category", "")).lower()
        # Height from battle size (1.0 ~= 1.35m)
        h = round(max(0.3, min(8.5, (sz ** 1.35) * 1.35)), 1)
        # Anatomy-aware weight density
        if "ghost" in [t.lower() for t in types] or any(k in cat for k in ("wisp", "mist", "spirit", "shade", "phantom", "moth")):
            density = 0.25
        elif any(k in cat for k in ("golem", "boulder", "shell", "ankylo", "tortoise", "fortress", "iron", "steel", "titan", "basalt")):
            density = 1.95
        elif "rock" in [t.lower() for t in types] or "steel" in [t.lower() for t in types] or "ground" in [t.lower() for t in types]:
            density = 1.50
        elif "flying" in [t.lower() for t in types] or any(k in cat for k in ("bird", "owl", "kite", "chick", "phoenix", "wing", "raptor")):
            density = 0.55
        elif "fairy" in [t.lower() for t in types] or "bug" in [t.lower() for t in types]:
            density = 0.50
        else:
            density = 0.95
        w = round(max(0.4, min(950.0, (h ** 2.35) * 26.0 * density)), 1)
    c["height"] = h
    c["weight"] = w

with open(CRIT_PATH, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=1, ensure_ascii=False)

print(f"Calibrated accurate height (m) and weight (kg) for all {len(data['critters'])} species.")
