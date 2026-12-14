import json
import os
import re

ROOT = r"F:\CritterClash\game"

# 1. Audit Moves vs arena_vfx.gd & battle_sim.gd
combat_raw = json.load(open(os.path.join(ROOT, "data", "combat.json"), encoding="utf-8"))
moves = combat_raw.get("moves", {})

vfx_gd = open(os.path.join(ROOT, "scripts", "view", "arena_vfx.gd"), encoding="utf-8").read()
view_gd = open(os.path.join(ROOT, "scripts", "view", "arena_view.gd"), encoding="utf-8").read()

print(f"=== MOVES AUDIT ({len(moves)} total) ===")
kinds = {}
vfx_tags = {}
missing_anim = []
sample_fields = set()
for mid, m in moves.items():
    if not isinstance(m, dict):
        continue
    sample_fields.update(m.keys())
    k = m.get("kind", "NONE")
    kinds[k] = kinds.get(k, 0) + 1
    v = m.get("vfx", m.get("anim", ""))
    if v:
        vfx_tags[v] = vfx_tags.get(v, 0) + 1
    else:
        missing_anim.append((mid, m.get("name", mid), m.get("type", ""), k))

print("Move schema keys:", sorted(sample_fields))
print("Move kinds:", kinds)
print(f"Distinct explicit vfx/anim tags: {len(vfx_tags)}")
print(f"Moves without explicit vfx/anim tag: {len(missing_anim)}")
if missing_anim:
    print("  Sample without explicit vfx:", missing_anim[:15])

# Check which vfx tags in moves.json are actually handled in arena_vfx.gd / arena_view.gd
unhandled_vfx = [v for v in vfx_tags if f'"{v}"' not in vfx_gd and f'"{v}"' not in view_gd]
print(f"Explicit vfx tags NOT referenced in arena_vfx.gd/arena_view.gd: {unhandled_vfx}")

# 2. Audit Key Story Characters & Portraits
showdown_dir = os.path.join(ROOT, "art", "showdown")
portraits_dir = os.path.join(ROOT, "art", "portraits")
trainers = json.load(open(os.path.join(ROOT, "world", "trainers.json"), encoding="utf-8"))
print(f"\n=== KEY TRAINERS / VILLAINS / CHAMPION ({len(trainers)} total) ===")
for tid, tr in trainers.items():
    if isinstance(tr, dict):
        kind = tr.get("kind", "")
        if kind in ("talon", "champion", "elite", "warden", "rival") or any(
            w in tid.lower() for w in ("vesper", "hale", "flint", "marla", "rowan", "champ", "council", "talon")
        ):
            sp = tr.get("sprite", "")
            has_sd = os.path.exists(os.path.join(showdown_dir, sp + ".png"))
            has_pt = os.path.exists(os.path.join(portraits_dir, sp + ".png"))
            print(f"  {tid:22s} | kind={kind:10s} | name={tr.get('name',''):26s} | sprite={sp:16s} | sd={has_sd} pt={has_pt}")

# 3. Audit Dialogue & Story Terminology Consistency
story_dir = os.path.join(ROOT, "world", "story")
print("\n=== STORY & DIALOGUE AUDIT ===")
files_to_check = [os.path.join(ROOT, "world", "scripts.json")]
if os.path.isdir(story_dir):
    for fn in sorted(os.listdir(story_dir)):
        if fn.endswith(".json"):
            files_to_check.append(os.path.join(story_dir, fn))

for fp in files_to_check:
    txt = open(fp, encoding="utf-8").read()
    crit_cnt = len(re.findall(r'\bcritter(s)?\b', txt, re.I))
    barn_cnt = len(re.findall(r'fossilwright barn|barn lab', txt, re.I))
    charm_cnt = len(re.findall(r'\btether charm|capture charm|\bcharms?\b', txt, re.I))
    print(f"  {os.path.basename(fp):20s}: 'critter(s)'={crit_cnt}, 'barn'={barn_cnt}, 'charm(s)'={charm_cnt}")
