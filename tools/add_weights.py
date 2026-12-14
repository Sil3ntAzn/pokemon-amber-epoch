"""
Add canonical/Mesozoic weight (kg) to all 168 species in game/data/critters.json
for PB Ranked weight-based knockback resistance and Heavy Slam ("270 KG VS 6 KG").
"""
import json, os

CRIT_PATH = r"F:\CritterClash\game\data\critters.json"

CANON_WEIGHT = {
    "pikachu": 6.0, "raichu": 30.0, "eevee": 6.5,
    "bulbasaur": 6.9, "ivysaur": 13.0, "venusaur": 100.0, "mega_venusaur": 155.5,
    "charmander": 8.5, "charmeleon": 19.0, "charizard": 90.5, "mega_charizard_x": 110.5, "mega_charizard_y": 100.5,
    "squirtle": 9.0, "wartortle": 22.5, "blastoise": 85.5, "mega_blastoise": 101.1,
    "omanyte": 7.5, "omastar": 35.0, "kabuto": 11.5, "kabutops": 40.5,
    "aerodactyl": 59.0, "mega_aerodactyl": 79.0,
    "lileep": 23.8, "cradily": 60.4, "anorith": 12.5, "armaldo": 68.2,
    "cranidos": 31.5, "rampardos": 102.5, "shieldon": 57.0, "bastiodon": 149.5,
    "tirtouga": 16.5, "carracosta": 81.0, "archen": 9.5, "archeops": 32.0,
    "tyrunt": 26.0, "tyrantrum": 270.0, "amaura": 25.2, "aurorus": 225.0,
    "dratini": 3.3, "dragonair": 16.5, "dragonite": 210.0,
    "larvitar": 72.0, "pupitar": 152.0, "tyranitar": 202.0, "mega_tyranitar": 255.0,
    "gible": 20.5, "gabite": 56.0, "garchomp": 95.0, "mega_garchomp": 95.0,
    "bagon": 42.1, "salamence": 102.6, "mega_salamence": 112.6,
    "beldum": 95.2, "metagross": 550.0, "mega_metagross": 942.9,
    "riolu": 20.2, "lucario": 54.0, "mega_lucario": 57.5,
    "ralts": 6.6, "gardevoir": 48.4, "mega_gardevoir": 48.4,
    "gastly": 0.1, "gengar": 40.5, "mega_gengar": 40.5,
    "scizor": 118.0, "snorlax": 460.0, "lapras": 220.0, "gyarados": 235.0,
    "torchic": 2.5, "blaziken": 52.0, "treecko": 5.0, "sceptile": 52.2, "mudkip": 7.6, "swampert": 81.9,
    "mewtwo": 122.0, "lugia": 216.0, "ho_oh": 199.0,
    "groudon": 950.0, "primal_groudon": 999.7,
    "kyogre": 352.0, "primal_kyogre": 430.0,
    "rayquaza": 206.5, "mega_rayquaza": 392.0,
    # Epoch Legends & 3 Legendary Fossils & Triple Fusions
    "amberquaza": 248.0, "ambervoir": 54.0,
    "aeonyx": 740.0, "cryodon": 680.0, "voltaptera": 245.0,
    "tyrannoblaze": 285.0, "megalomaw": 340.0, "triceragrove": 310.0,
    "zenithar": 520.0, "zenithar_ascended": 820.0,
    "aurelith": 440.0, "nyxaurel": 410.0,
    "primal_triolith": 960.0, "apex_triumvirate": 780.0,
    "fossilitan": 520.0, "kantotitan": 420.0, "primordial_triad": 999.9,
}

with open(CRIT_PATH, "r", encoding="utf-8") as f:
    data = json.load(f)

for c in data["critters"]:
    cid = c["id"]
    if cid in CANON_WEIGHT:
        w = CANON_WEIGHT[cid]
    else:
        # Derive realistic Mesozoic weight from size^3 and type density
        sz = float(c.get("size", 1.0))
        t0 = c.get("type", "Normal")
        density = 1.45 if t0 in ("Rock", "Steel", "Ground") else (0.55 if t0 in ("Ghost", "Fairy", "Flying") else 1.0)
        w = round(max(1.5, min(950.0, (sz ** 3) * 58.0 * density)), 1)
    c["weight"] = w

with open(CRIT_PATH, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=1, ensure_ascii=False)

print(f"Assigned weight (kg) to {len(data['critters'])} species.")
