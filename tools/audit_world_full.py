import glob
import json
import os

ROOT = r"F:\CritterClash\game"
MAPS_DIR = os.path.join(ROOT, "world", "maps")
TILES_JSON = os.path.join(ROOT, "world", "tiles.json")
OBJ_DIR = os.path.join(ROOT, "art", "world")
SCRIPTS = json.load(open(os.path.join(ROOT, "world", "scripts.json"), encoding="utf-8"))
TRAINERS = json.load(open(os.path.join(ROOT, "world", "trainers.json"), encoding="utf-8"))

tj = json.load(open(TILES_JSON, encoding="utf-8"))
legend = tj["legend"]

maps = {}
for p in sorted(glob.glob(os.path.join(MAPS_DIR, "*.json"))):
    m = json.load(open(p, encoding="utf-8"))
    maps[m["id"]] = m

print(f"Loaded {len(maps)} maps.")

warp_issues = []
obj_issues = []
script_issues = []
trainer_issues = []

for mid, m in maps.items():
    W, H = m["w"], m["h"]
    tiles = m.get("tiles", [])
    # Check objects exist
    for o in m.get("objects", []):
        sp = os.path.join(OBJ_DIR, o["sprite"] + ".png")
        if not os.path.exists(sp):
            obj_issues.append((mid, "missing_sprite", o["sprite"]))
        inter = o.get("interact", {})
        if isinstance(inter, dict) and inter.get("script") and inter["script"] not in SCRIPTS:
            script_issues.append((mid, "obj_script", inter["script"]))
    # Check NPCs
    for npc in m.get("npcs", []):
        if npc.get("script") and npc["script"] not in SCRIPTS:
            script_issues.append((mid, "npc_script", npc["script"]))
    # Check trainers
    for tr in m.get("trainers", []):
        tid = tr.get("id", tr.get("trainer", ""))
        if tid and tid not in TRAINERS:
            trainer_issues.append((mid, tid))
    # Check warps
    for w in m.get("warps", []):
        to = w.get("to", "")
        pos = w.get("pos", [0, 0])
        if to not in maps:
            warp_issues.append((mid, "missing_map", to))
            continue
        tm = maps[to]
        tx, ty = int(pos[0]), int(pos[1])
        if tx < 0 or ty < 0 or tx >= tm["w"] or ty >= tm["h"]:
            warp_issues.append((mid, "oob", to, pos))
            continue
        ch = tm["tiles"][ty][tx]
        if ch in legend and legend[ch][1]:  # solid tile!
            warp_issues.append((mid, "solid_tile", to, pos, ch))
        # Check if an object occupies the warp landing tile
        for o in tm.get("objects", []):
            ox, oy = o["at"]
            ow, oh = o.get("w", 1), o.get("h", 1)
            if ox <= tx < ox + ow and oy <= ty < oy + oh:
                warp_issues.append((mid, "blocked_by_obj", to, pos, o["sprite"]))

print(f"Warp issues ({len(warp_issues)}):", warp_issues[:20])
print(f"Object sprite issues ({len(obj_issues)}):", obj_issues[:20])
print(f"Missing script refs ({len(script_issues)}):", script_issues[:20])
print(f"Missing trainer refs ({len(trainer_issues)}):", trainer_issues[:20])
