import json
import os

ROOT = r"F:\CritterClash\game"
COMBAT_PATH = os.path.join(ROOT, "data", "combat.json")
FX_PATH = os.path.join(ROOT, "data", "effects.json")

combat = json.load(open(COMBAT_PATH, encoding="utf-8"))
fx = json.load(open(FX_PATH, encoding="utf-8"))

vfx_defs = fx["vfx"]

# Add bespoke VFX definitions for the 3 newly added move VFX tags
vfx_defs["fang_psy"] = {
    "c1": "#ff66cc",
    "c2": "#c44aff",
    "contact": "jaws",
    "shake": 5.5,
    "burst": "psychic",
}
vfx_defs["fang_poison"] = {
    "c1": "#b844e8",
    "c2": "#66d85a",
    "contact": "jaws",
    "shake": 5.0,
    "burst": "poison",
}
vfx_defs["poison"] = {
    "c1": "#a83ce0",
    "c2": "#5ad44e",
    "contact": "ring",
    "shake": 3.5,
    "burst": "poison",
}

# Assign explicit VFX tags to the 6 moves that didn't have one
MOVE_VFX_FIX = {
    "mystical_fire": "ember",
    "seed_bomb": "leaf",
    "icy_wind": "frost",
    "dig": "rock",
    "stealth_rock": "rock",
    "spikes": "metal",
}

moves = combat["moves"]
fixed = 0
for mid, vtag in MOVE_VFX_FIX.items():
    if mid in moves and isinstance(moves[mid], dict):
        moves[mid]["vfx"] = vtag
        fixed += 1

# Verify 100% of moves now have a valid vfx in effects.json!
missing = []
for mid, m in moves.items():
    if not isinstance(m, dict):
        continue
    v = m.get("vfx", "")
    if not v or v not in vfx_defs:
        missing.append((mid, v))

with open(COMBAT_PATH, "w", encoding="utf-8") as f:
    json.dump(combat, f, indent=1)
with open(FX_PATH, "w", encoding="utf-8") as f:
    json.dump(fx, f, indent=1)

print(f"Fixed {fixed} moves, added 3 VFX defs. Total moves verified: {sum(1 for m in moves.values() if isinstance(m, dict))}, missing/broken: {len(missing)}")
if missing:
    print("MISSING:", missing)
