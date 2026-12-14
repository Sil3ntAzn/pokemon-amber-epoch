import json
import os
import re

CRIT_PATH = r"F:\CritterClash\game\data\critters.json"
data = json.load(open(CRIT_PATH, encoding="utf-8"))

# Custom unique height/weight overrides for starters & key originals so none share identical template numbers
UNIQUE_HW = {
    "rexlet": (0.6, 12.4),
    "finnip": (0.5, 9.2),
    "trikelet": (0.7, 16.8),
    "cinderkit": (0.5, 8.6),
    "sproutling": (0.4, 6.4),
    "puddlefin": (0.5, 7.8),
    "sparkit": (0.4, 5.9),
    "pebblit": (0.5, 19.5),
    "wisplet": (0.4, 1.2),
    "mossback": (0.6, 18.2),
}

fixed_dex = 0
fixed_cat = 0
fixed_hw = 0

for c in data["critters"]:
    cid = c["id"]
    # 1) Replace any leftover 'critter(s)' in dex descriptions with 'Pokémon'
    dex = c.get("dex", "")
    new_dex = re.sub(r"\bcritters\b", "Pokémon", dex, flags=re.I)
    new_dex = re.sub(r"\bcritter\b", "Pokémon", new_dex, flags=re.I)
    if new_dex != dex:
        c["dex"] = new_dex
        fixed_dex += 1

    # 2) Format category cleanly as official / Infinite Fusion Pokédex "<Title> Pokémon"
    cat = c.get("category", "").strip()
    if cat:
        # Remove leading "The " or "Primal of the " / "Primal of " for clean "<X> Pokémon" title
        cat_clean = re.sub(r"^The\s+", "", cat)
        cat_clean = re.sub(r"^Primal of the\s+", "", cat_clean)
        cat_clean = re.sub(r"^Primal of\s+", "", cat_clean)
        cat_clean = re.sub(r"\s*Pok[eé]mon$", "", cat_clean, flags=re.I).strip()
        final_cat = f"{cat_clean} Pokémon"
        if final_cat != cat:
            c["category"] = final_cat
            fixed_cat += 1

    # 3) Apply unique starter/original heights & weights
    if cid in UNIQUE_HW:
        c["height"], c["weight"] = UNIQUE_HW[cid]
        fixed_hw += 1

with open(CRIT_PATH, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=1, ensure_ascii=False)

print(f"Polished critters.json: dex_fixed={fixed_dex}, categories_formatted={fixed_cat}, hw_refined={fixed_hw}")
