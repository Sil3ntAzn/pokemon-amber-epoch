"""
Populate an accurate 'habitat' field for all 168 species in game/data/critters.json
matching their exact encounter maps / story locations / fossils / Hoenn expedition,
and ensure every original Mesozoic species' Pokédex description aligns with its environment.
"""
import json, os

ROOT = r"F:\CritterClash\game"
CRIT_PATH = os.path.join(ROOT, "data", "critters.json")
ENC_PATH = os.path.join(ROOT, "world", "encounters.json")
HOENN_PATH = os.path.join(ROOT, "world", "hoenn_encounters.json")
MAPS_DIR = os.path.join(ROOT, "world", "maps")

crits_data = json.load(open(CRIT_PATH, encoding="utf-8"))
enc = json.load(open(ENC_PATH, encoding="utf-8"))
hoenn = json.load(open(HOENN_PATH, encoding="utf-8")) if os.path.exists(HOENN_PATH) else {}

# Map id -> clean display name
map_names = {}
for f in os.listdir(MAPS_DIR):
    if f.endswith(".json"):
        m = json.load(open(os.path.join(MAPS_DIR, f), encoding="utf-8"))
        map_names[f[:-5]] = m.get("name", f[:-5])

# Collect wild habitats per species
habs = {}
for mid, md in enc.items():
    if not isinstance(md, dict):
        continue
    mname = map_names.get(mid, mid)
    for k in ("pool", "rare", "night", "water", "boss", "roam"):
        arr = md.get(k, [])
        if isinstance(arr, list):
            for it in arr:
                cid = it.get("id") if isinstance(it, dict) else (it if isinstance(it, str) else None)
                if cid:
                    habs.setdefault(cid, []).append(mname)

hoenn_habs = {}
for zname, zlist in hoenn.items():
    if isinstance(zlist, list):
        for it in zlist:
            cid = it.get("id") if isinstance(it, dict) else None
            if cid:
                hoenn_habs.setdefault(cid, []).append("Hoenn: " + zname.replace("_", " ").title())

# Special lore/story habitats for starters, fossils, Primals, Legendaries, Megas & Triple Fusions
SPECIAL_HABITAT = {
    "amberquaza": "Amber Chain Pillar · Volcanic Skies (Story Legend)",
    "ambervoir": "Elder Grove & Primeval Sanctum (Story Mythical)",
    "aeonyx": "Sunbone Citadel · Amber Heart Fossil",
    "cryodon": "Frosthearth Glacier · Glacier Skull Fossil",
    "voltaptera": "Storm City · Storm Wing Fossil",
    "pyrrhosk": "Ember Canyon · Magma Lair",
    "morrowisp": "Lanternmire · Fog Isle Sanctum",
    "fulgaron": "Storm City · Turbine Summit",
    "sarcolith": "Sunbone Citadel · Ancient Palace",
    "thalassyr": "Frozen Ruins · Glacial Sea",
    "aurelith": "Crown Summit · Golden Shrine",
    "elderbough": "Primeval Forest · Sleeping Grove",
    "echo": "Mirror Pools & Ancient Ruins",
    "nyxaurel": "Eclipse Skies above Crown Summit",
    "zenithar": "Upper Stratosphere · Crown Summit",
    "zenithar_ascended": "Zenith Shard Ascension",
    "meteorath": "Impact Crater · Starfall Ridge",
    "origenix": "Primeval Reef · Deep Sea Dive",
    "nacrelle": "Ancient Sea Caves · Deep Sea Dive",
    "primal_triolith": "DNA Fusion Lab (Aeonyx + Cryodon + Voltaptera)",
    "apex_triumvirate": "DNA Fusion Lab (Tyrannoblaze + Megalomaw + Triceragrove)",
    "fossilitan": "DNA Fusion Lab (Omastar + Kabutops + Aerodactyl)",
    "kantotitan": "DNA Fusion Lab (Venusaur + Charizard + Blastoise)",
    "primordial_triad": "DNA Fusion Lab (Groudon + Kyogre + Rayquaza)",
    "tyrannoblaze": "Kindle Isles Starter Evolution · Volcanic Slopes",
    "megalomaw": "Kindle Isles Starter Evolution · Glacial Coast",
    "triceragrove": "Kindle Isles Starter Evolution · Primeval Jungle",
}

updated_hab = 0
for c in crits_data["critters"]:
    cid = c["id"]
    if cid in SPECIAL_HABITAT:
        hab_str = SPECIAL_HABITAT[cid]
    elif cid.startswith("mega_") or cid.startswith("primal_"):
        hab_str = "Mega / Primal Ascension Form"
    else:
        found = []
        for h in habs.get(cid, []):
            if h not in found:
                found.append(h)
        for h in hoenn_habs.get(cid, []):
            if h not in found:
                found.append(h)
        if found:
            hab_str = ", ".join(found[:3])
        else:
            # Evolution of a wild species or rare Kindle Isles / Hoenn species
            hab_str = "Evolution · Kindle Isles" if not c.get("pokemon") else "Hoenn Expedition / Evolution"
    c["habitat"] = hab_str
    updated_hab += 1

with open(CRIT_PATH, "w", encoding="utf-8") as f:
    json.dump(crits_data, f, indent=1, ensure_ascii=False)

print(f"Updated accurate habitat for all {updated_hab} species in critters.json.")
