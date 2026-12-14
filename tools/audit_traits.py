import json
import os

ROOT = r"F:\CritterClash\game"
crit = json.load(open(os.path.join(ROOT, "data", "critters.json"), encoding="utf-8"))["critters"]
combat = json.load(open(os.path.join(ROOT, "data", "combat.json"), encoding="utf-8"))
traits = combat.get("traits", {})
sim_gd = open(os.path.join(ROOT, "scripts", "core", "battle_sim.gd"), encoding="utf-8").read()
unit_gd = open(os.path.join(ROOT, "scripts", "core", "battle_unit.gd"), encoding="utf-8").read()
crit_gd = open(os.path.join(ROOT, "scripts", "core", "critter.gd"), encoding="utf-8").read()
all_code = sim_gd + "\n" + unit_gd + "\n" + crit_gd

no_t = [c["id"] for c in crit if not c.get("trait")]
no_ht = [c["id"] for c in crit if not c.get("hidden_trait")]
used_t = set(c.get("trait", "") for c in crit if c.get("trait"))
used_ht = set(c.get("hidden_trait", "") for c in crit if c.get("hidden_trait"))
missing_t = sorted([t for t in (used_t | used_ht) if t not in traits])
not_in_sim = sorted([t for t in traits if t != "_comment" and f'"{t}"' not in all_code])

print(f"Species: {len(crit)} | missing trait: {len(no_t)} | missing hidden_trait: {len(no_ht)}")
print(f"combat.json traits: {len(traits)} | used traits: {len(used_t)} | used hidden_traits: {len(used_ht)}")
print("Used trait/hidden_trait missing from combat.json:", missing_t)
print("Traits in combat.json NOT referenced in core battle code:", not_in_sim)

# Print moves using the 4 unwired keys: debuff, breaks_guard, heal_allies, crit_bonus
moves = combat["moves"]
for key in ("debuff", "breaks_guard", "heal_allies", "crit_bonus"):
    ms = [(mid, m[key]) for mid, m in moves.items() if isinstance(m, dict) and key in m]
    print(f"Moves with '{key}': {ms}")
