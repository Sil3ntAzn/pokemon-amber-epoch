import json
import re

crit = json.load(open(r"F:\CritterClash\game\data\critters.json", encoding="utf-8"))["critters"]

crit_word = [c["id"] for c in crit if re.search(r"\bcritter", c.get("dex", ""), re.I)]
no_poke_cat = [c["id"] for c in crit if not re.search(r"pok[eé]mon$", c.get("category", ""), re.I)]
print(f"Total: {len(crit)} | dex with 'critter': {len(crit_word)} | category without 'Pokémon': {len(no_poke_cat)}")
if crit_word:
    print("  critter dex sample:", crit_word[:15])

key_ids = [
    "rexlet", "pyroraptor", "tyrannoblaze",
    "finnip", "sharkjaw", "megalomaw",
    "trikelet", "hornshield", "triceragrove",
    "aeonyx", "cryodon", "voltaptera", "primal_triolith",
    "amberquaza", "ambervoir",
    "pyrrhosk", "morrowisp", "fulgaron", "sarcolith", "thalassyr", "aurelith", "zenithar",
]
by_id = {c["id"]: c for c in crit}
print("\n=== KEY ORIGINAL MESOZOIC SPECIES ===")
for cid in key_ids:
    c = by_id.get(cid)
    if c:
        print(f"{cid:16s} | {c['name']:15s} | {c.get('category',''):24s} | {c.get('height'):5.2f}m | {c.get('weight'):6.1f}kg | {c.get('dex','')[:85]}")
