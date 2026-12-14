import glob
import json
import os
import re

ROOT = r"F:\CritterClash\game"
SCRIPTS = json.load(open(os.path.join(ROOT, "world", "scripts.json"), encoding="utf-8"))
ITEMS = json.load(open(os.path.join(ROOT, "data", "items.json"), encoding="utf-8"))
TRAINERS = json.load(open(os.path.join(ROOT, "world", "trainers.json"), encoding="utf-8"))
CRITTERS = {c["id"]: c for c in json.load(open(os.path.join(ROOT, "data", "critters.json"), encoding="utf-8"))["critters"]}
TILES = json.load(open(os.path.join(ROOT, "world", "tiles.json"), encoding="utf-8"))
LEGEND = TILES["legend"]
MAPS = {m["id"]: m for m in [json.load(open(p, encoding="utf-8")) for p in glob.glob(os.path.join(ROOT, "world", "maps", "*.json"))]}
ADV_GD = open(os.path.join(ROOT, "scripts", "view", "adventure.gd"), encoding="utf-8").read()

# Collect all dialogue scenes
SCENES = set()
for p in glob.glob(os.path.join(ROOT, "story", "dialogue", "*.json")):
    d = json.load(open(p, encoding="utf-8"))
    for k in d:
        if not k.startswith("_"):
            SCENES.add(k)

flags_set = set(re.findall(r'gs\.flags\["([a-zA-Z0-9_]+)"\]\s*=\s*true', ADV_GD))
flags_set |= set(re.findall(r'gs\.flags\.([a-zA-Z0-9_]+)\s*=\s*true', ADV_GD))
# Built-in dynamic flags set by engine
flags_set |= {"last_battle_won", "last_battle_caught", "has_fossil", "woke", "one_life"}

flags_checked = set()
bad_items = []
bad_trainers = []
bad_wilds = []
bad_scenes = []
bad_warps = []


def scan_script(obj, ctx=""):
    if isinstance(obj, dict):
        cmd = obj.get("cmd", "")
        if cmd == "flag" and obj.get("set"):
            flags_set.add(obj["set"])
        if cmd == "if" and obj.get("flag"):
            flags_checked.add((obj["flag"], ctx))
        if cmd in ("give", "take") and obj.get("item"):
            if obj["item"] not in ITEMS:
                bad_items.append((ctx, cmd, obj["item"]))
        if cmd == "battle":
            if obj.get("trainer") and obj["trainer"] not in TRAINERS:
                bad_trainers.append((ctx, obj["trainer"]))
            if obj.get("wild") and obj["wild"] not in CRITTERS:
                bad_wilds.append((ctx, obj["wild"]))
        if cmd == "scene" and obj.get("id"):
            if obj["id"] not in SCENES:
                bad_scenes.append((ctx, obj["id"]))
        if cmd == "warp" and obj.get("map"):
            tm_id = obj["map"]
            pos = obj.get("pos", [0, 0])
            if tm_id not in MAPS:
                bad_warps.append((ctx, "missing_map", tm_id))
            else:
                tm = MAPS[tm_id]
                tx, ty = int(pos[0]), int(pos[1])
                if tx < 0 or ty < 0 or tx >= tm["w"] or ty >= tm["h"]:
                    bad_warps.append((ctx, "oob", tm_id, pos))
                else:
                    ch = tm["tiles"][ty][tx]
                    if ch in LEGEND and LEGEND[ch][1]:
                        bad_warps.append((ctx, "solid_tile", tm_id, pos, ch))
        for k, v in obj.items():
            scan_script(v, ctx)
    elif isinstance(obj, list):
        for x in obj:
            scan_script(x, ctx)


for sid, body in SCRIPTS.items():
    scan_script(body, f"script:{sid}")

# Check all 56 maps
map_issues = []
for mid, m in MAPS.items():
    W, H = m["w"], m["h"]
    if len(m.get("tiles", [])) != H or any(len(r) != W for r in m.get("tiles", [])):
        map_issues.append((mid, "bad_tile_dims"))
    for r in m.get("tiles", []):
        for ch in r:
            if ch not in LEGEND:
                map_issues.append((mid, "unknown_tile", ch))
    for w in m.get("warps", []):
        to = w.get("to", "")
        if not to:
            continue
        if to not in MAPS:
            bad_warps.append((f"map:{mid}", "missing_map", to))
            continue
        tm = MAPS[to]
        tx, ty = int(w["pos"][0]), int(w["pos"][1])
        if tx < 0 or ty < 0 or tx >= tm["w"] or ty >= tm["h"]:
            bad_warps.append((f"map:{mid}", "oob", to, (tx, ty)))
        else:
            ch = tm["tiles"][ty][tx]
            if ch in LEGEND and LEGEND[ch][1]:
                bad_warps.append((f"map:{mid}", "solid_tile", to, (tx, ty), ch))
    for section in ("npcs", "objects", "triggers", "auto"):
        for it in m.get(section, []):
            for fk in ("if", "unless", "hide_flag"):
                if it.get(fk):
                    flags_checked.add((it[fk], f"map:{mid}:{section}"))

# Check flags checked but NEVER set anywhere
never_set = sorted(set(f for f, _ in flags_checked if f not in flags_set and not f.startswith("beat_") and not f.startswith("badge_")))

print(f"Maps audited: {len(MAPS)} | Scripts: {len(SCRIPTS)} | Scenes: {len(SCENES)}")
print(f"Map dimension/tile issues ({len(map_issues)}): {map_issues[:10]}")
print(f"Warp issues ({len(bad_warps)}): {bad_warps[:10]}")
print(f"Bad item refs ({len(bad_items)}): {bad_items[:10]}")
print(f"Bad trainer refs ({len(bad_trainers)}): {bad_trainers[:10]}")
print(f"Bad wild species refs ({len(bad_wilds)}): {bad_wilds[:10]}")
print(f"Bad scene refs ({len(bad_scenes)}): {bad_scenes[:10]}")
print(f"Flags checked but never explicitly set ({len(never_set)}): {never_set}")
