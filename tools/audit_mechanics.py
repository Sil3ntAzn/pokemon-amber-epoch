import json
import os
import re

ROOT = r"F:\CritterClash\game"
critters = json.load(open(os.path.join(ROOT, "data", "critters.json"), encoding="utf-8"))["critters"]
combat = json.load(open(os.path.join(ROOT, "data", "combat.json"), encoding="utf-8"))
abilities_gd = open(os.path.join(ROOT, "scripts", "core", "abilities.gd"), encoding="utf-8").read()
sim_gd = open(os.path.join(ROOT, "scripts", "core", "battle_sim.gd"), encoding="utf-8").read()

# 1) Audit abilities & hidden abilities
ab_counts = {}
ha_counts = {}
no_ab = []
no_ha = []
for c in critters:
    ab = c.get("ability", "")
    ha = c.get("hidden_ability", "")
    if ab:
        ab_counts[ab] = ab_counts.get(ab, 0) + 1
    else:
        no_ab.append(c["id"])
    if ha:
        ha_counts[ha] = ha_counts.get(ha, 0) + 1
    else:
        no_ha.append(c["id"])

# Find all ability keys referenced in abilities.gd
ab_in_gd = set(re.findall(r'"([a-z0-9_]+)"', abilities_gd))
unimpl_ab = sorted([a for a in ab_counts if a not in ab_in_gd])
unimpl_ha = sorted([a for a in ha_counts if a not in ab_in_gd])

print(f"=== ABILITIES AUDIT ({len(critters)} species) ===")
print(f"Unique normal abilities: {len(ab_counts)}, species missing ability: {len(no_ab)}")
print(f"Unique hidden abilities: {len(ha_counts)}, species missing hidden_ability: {len(no_ha)}")
print(f"Unimplemented normal abilities in abilities.gd ({len(unimpl_ab)}): {unimpl_ab[:30]}")
print(f"Unimplemented hidden abilities in abilities.gd ({len(unimpl_ha)}): {unimpl_ha[:30]}")

# Check combat.json abilities table if any
if "abilities" in combat:
    print(f"combat.json abilities dict entries: {len(combat['abilities'])}")

# 2) Audit move kinds & mechanic keys against battle_sim.gd
moves = combat["moves"]
all_kinds = sorted(set(m.get("kind", "") for m in moves.values() if isinstance(m, dict)))
unhandled_kinds = [k for k in all_kinds if f'"{k}"' not in sim_gd]
print(f"\n=== MOVE MECHANICS AUDIT ({len(moves)} entries) ===")
print("Move kinds:", all_kinds)
print("Kinds not in battle_sim.gd:", unhandled_kinds)

# Check special mechanic keys in moves
mech_keys = ["drain", "hazard", "buff", "debuff", "status", "breaks_guard", "chain", "homing", "heal", "heal_allies", "refill_guard", "wall_time", "trail_status", "stage", "crit_bonus"]
for mk in mech_keys:
    cnt = sum(1 for m in moves.values() if isinstance(m, dict) and mk in m)
    in_sim = (mk in sim_gd)
    print(f"  key '{mk:14s}': used by {cnt:3d} moves | in battle_sim.gd: {in_sim}")
