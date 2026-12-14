import json
import os

ROOT = r"F:\CritterClash\game"
CRIT_PATH = os.path.join(ROOT, "data", "critters.json")
COMBAT_PATH = os.path.join(ROOT, "data", "combat.json")

data = json.load(open(CRIT_PATH, encoding="utf-8"))
traits = json.load(open(COMBAT_PATH, encoding="utf-8"))["traits"]

ASSIGN_TRAIT = {
    "seedling": "wildgrowth",
    "sapling": "regrowth",
}

ASSIGN_HIDDEN = {
    "pyrrhosk": "ember_eater",
    "morrowisp": "eclipse",
    "fulgaron": "storm_crown",
    "sarcolith": "stonewill",
    "thalassyr": "undercurrent",
    "aurelith": "thick_scales",
    "elderbough": "living_grove",
    "echo": "night_owl",
    "nyxaurel": "fearless",
    "seedling": "sun_bather",
    "sapling": "sun_bather",
    "aeonyx": "tyrant_crown",
    "cryodon": "snow_coat",
    "voltaptera": "tailwind",
    "zenithar": "sky_sovereign",
    "zenithar_ascended": "sky_sovereign",
    "meteorath": "crushing_bite",
    "origenix": "primordial_soup",
    "nacrelle": "soak_skin",
}

t_added = 0
ht_added = 0
for c in data["critters"]:
    cid = c["id"]
    if not c.get("trait") and cid in ASSIGN_TRAIT:
        assert ASSIGN_TRAIT[cid] in traits, f"Unknown trait {ASSIGN_TRAIT[cid]}"
        c["trait"] = ASSIGN_TRAIT[cid]
        t_added += 1
    if not c.get("hidden_trait") and cid in ASSIGN_HIDDEN:
        assert ASSIGN_HIDDEN[cid] in traits, f"Unknown hidden_trait {ASSIGN_HIDDEN[cid]}"
        c["hidden_trait"] = ASSIGN_HIDDEN[cid]
        ht_added += 1

with open(CRIT_PATH, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=1)

still_no_t = [c["id"] for c in data["critters"] if not c.get("trait")]
still_no_ht = [c["id"] for c in data["critters"] if not c.get("hidden_trait")]
print(f"Added {t_added} traits and {ht_added} hidden_traits. Remaining missing: trait={still_no_t}, hidden_trait={still_no_ht}")
