"""One-time migration of critters.json/combat.json to the creature-catching RPG design:
18 types, starter evolution lines, evolution families, levels, catch rates, learnsets, new basic moves.
Re-running is safe (it overwrites the same fields)."""
import json
from pathlib import Path
G = Path(__file__).resolve().parents[2] / "game" / "data"
C = json.loads((G / "critters.json").read_text(encoding="utf-8"))
K = json.loads((G / "combat.json").read_text(encoding="utf-8"))
TY = json.loads((G / "types.json").read_text(encoding="utf-8"))

TYPES = {
 "sparkit": ["Electric"], "cinderkit": ["Fire"], "puddlefin": ["Water"], "sproutling": ["Grass"], "wisplet": ["Ghost", "Fairy"], "pebblit": ["Rock", "Ground"],
 "voltmouse": ["Electric", "Normal"], "cinderpup": ["Fire"], "shellguard": ["Water"], "mossback": ["Grass", "Ground"], "mindmote": ["Psychic"],
 "gloomoth": ["Bug", "Ghost"], "rockram": ["Rock", "Fighting"], "stormhawk": ["Electric", "Flying"], "blazeboar": ["Fire", "Fighting"], "tidecaller": ["Water"],
 "thornbeast": ["Grass", "Poison"], "phantomask": ["Ghost", "Dark"], "psypup": ["Psychic", "Normal"], "drakeling": ["Dragon", "Ground"],
 "thunderox": ["Electric", "Normal"], "magmaroo": ["Fighting", "Fire"], "coralord": ["Water", "Rock"], "bloomstag": ["Grass"], "gravelgolem": ["Rock", "Ground"],
 "hexowl": ["Psychic", "Flying"], "spectrail": ["Ghost", "Poison"], "voltwyrm": ["Dragon", "Electric"], "infernix": ["Fire"], "leviawave": ["Water"],
 "elderoak": ["Grass"], "shadewraith": ["Dark", "Flying"], "zapcoil": ["Electric", "Poison"], "seermoth": ["Bug", "Psychic"], "skyserpent": ["Dragon", "Flying"],
 "titanshell": ["Rock", "Steel"], "cosmind": ["Psychic"], "pyrophoenix": ["Fire", "Flying"], "voltaros": ["Electric"], "seedling": ["Grass"], "sapling": ["Grass"],
 "pyrrhosk": ["Fire", "Ground"], "morrowisp": ["Ghost", "Bug"], "fulgaron": ["Electric", "Steel"], "sarcolith": ["Rock", "Ground"], "thalassyr": ["Water", "Ice"],
 "aurelith": ["Dragon", "Fairy"], "elderbough": ["Grass", "Fairy"], "echo": ["Psychic"], "nyxaurel": ["Dragon", "Electric"],
 "pyrevix": ["Fire"], "vulpheron": ["Fire", "Electric"], "tidalisk": ["Water"], "maristelle": ["Water", "Ice"], "thornpup": ["Grass"], "verdalune": ["Grass", "Rock"],
 "lumiwisp": ["Fairy", "Ghost"],
}
CUTE = {
 "cinderkit": "a round chibi fox kit with oversized ears, huge shiny amber eyes and a fluffy tail whose tip glows like a coal, tiny sparks around it, soft warm orange fur with a cream chest, cute big head and small body",
 "puddlefin": "a chubby smiling chibi axolotl-like fish with frilly pink gills, stubby little fins, tiny legs and dot eyes, soft light blue skin, blowing a tiny bubble, cute big head and small body",
 "sproutling": "a round chibi seed-bud creature with a single bright green leaf sprouting from its head, tiny stubby feet, rosy pink cheeks and big shiny eyes, soft cream and green colours, cute big head and small body",
}
NEW = [
 dict(id="pyrevix", name="Pyrevix", tier=3, atk=4, hp=4, signature="flame_lash", text="",
      look="a lean long-legged young fox with a swept-back flame mane and a pointed smouldering tail, an ember streak across one eye, confident slightly cocky action pose, sharp angles, orange and charcoal fur"),
 dict(id="vulpheron", name="Vulpheron", tier=6, atk=8, hp=9, signature="solar_crown", text="",
      look="a tall regal fox with a golden halo of flame and crackling lightning behind its head like a sun in a storm, ribbons of fire trailing from its shoulders like a royal cape, glowing crystal-amber eyes, floating just above the ground, majestic"),
 dict(id="tidalisk", name="Tidalisk", tier=3, atk=4, hp=5, signature="riptide_slice", text="",
      look="a sleek shark-axolotl creature with blade-shaped fins, a dorsal fin like a surfboard and flared gills, riding a small wave, sharp angles, deep blue and teal colours, action pose"),
 dict(id="maristelle", name="Maristelle", tier=6, atk=7, hp=11, signature="pearl_tide", text="",
      look="a graceful sea dragon with long translucent frost-edged fins flowing like a gown, a pearl and ice crown on its brow, snowflake patterns in its pale blue scales, shimmering bioluminescent spots, floating on a ring of water in mid-air, beautiful"),
 dict(id="thornpup", name="Thornpup", tier=3, atk=5, hp=4, signature="thorn_rush", text="",
      look="a scrappy young wolf whose fur is layered green leaf blades, a thorn collar, a vine-wrapped tail, bold stance, glowing green eyes, sharp angles"),
 dict(id="verdalune", name="Verdalune", tier=6, atk=8, hp=10, signature="moonbloom", text="",
      look="a tall elegant wolf with a flowing mane of willow leaves and blossoms, shoulders of mossy moonstone armour, a crown of branching pale moonstone-crystal antlers, petals drifting off it, majestic"),
 dict(id="lumiwisp", name="Lumiwisp", tier=4, atk=4, hp=5, signature="spook", text="",
      look="a small floating fairy lantern spirit, a glowing paper-lantern body with a soft pink and gold flame inside, delicate translucent butterfly wings, a kind smiling face"),
 dict(id="nyxaurel", name="Nyxaurel", title="the Eclipse Wyrm", tier=7, primal=True, atk=11, hp=13, signature="crescent_coil", trait="eclipse",
      text="Mythical Primal. One per team, can't be tripled.",
      look="an enormously long wingless sky serpent with an obsidian black body with a faint violet sheen and segmented armour plates, a row of molten gold crescent-moon plates down its spine from thin sliver to full circle, a narrow owl-like face with three swept-back gold horns and crimson eyes, thin red glowing lines between the segments, two small taloned hands near the head, its tail ending in a gold eclipse ring crackling with lightning, long S-curve body"),
]
EVO = {  # id: list of evolutions
 "cinderkit": [{"to": "pyrevix", "method": "level", "value": 16}], "pyrevix": [{"to": "vulpheron", "method": "level", "value": 36}],
 "puddlefin": [{"to": "tidalisk", "method": "level", "value": 16}], "tidalisk": [{"to": "maristelle", "method": "level", "value": 36}],
 "sproutling": [{"to": "thornpup", "method": "level", "value": 16}], "thornpup": [{"to": "verdalune", "method": "level", "value": 36}],
 "sparkit": [{"to": "voltmouse", "method": "feat", "feat": "dodges", "value": 25, "hint": "Gets restless after dodging many attacks..."}],
 "voltmouse": [{"to": "thunderox", "method": "item", "value": "storm_shard", "hint": "Reacts to a Storm Shard."}],
 "pebblit": [{"to": "gravelgolem", "method": "level", "value": 24}],
 "wisplet": [{"to": "phantomask", "method": "level", "value": 20, "time": "night", "hint": "Changes when it grows stronger at night..."},
             {"to": "lumiwisp", "method": "item", "value": "moon_petal", "hint": "Glows near a Moon Petal."}],
 "drakeling": [{"to": "voltwyrm", "method": "level", "value": 30, "weather": "storm", "hint": "Grows restless during storms..."}],
 "voltwyrm": [{"to": "skyserpent", "method": "item", "value": "wyrm_scale", "hint": "Reacts to a Wyrm Scale."}],
 "gloomoth": [{"to": "seermoth", "method": "bond", "value": 80, "hint": "Changes when it trusts you deeply."}],
 "mindmote": [{"to": "cosmind", "method": "level", "value": 40}],
 "shellguard": [{"to": "titanshell", "method": "feat", "feat": "guards", "value": 30, "hint": "Hardens after blocking many hits with Guard..."}],
 "tidecaller": [{"to": "leviawave", "method": "level", "value": 34, "weather": "rain", "hint": "Sings to the rain..."}],
 "cinderpup": [{"to": "infernix", "method": "item", "value": "ember_core", "hint": "Reacts to an Ember Core."}],
 "rockram": [{"to": "gravelgolem", "method": "feat", "feat": "clashes", "value": 20, "hint": "Toughens after winning many clashes..."}],
 "sapling": [{"to": "elderoak", "method": "level", "value": 38}],
}
SIG_TYPE = {"solar_crown": "Electric", "pearl_tide": "Ice", "moonbloom": "Rock"}
NEW_MOVES = {
 # basic moves for the new types
 "headlong_bash": {"name": "Headlong Bash", "kind": "melee", "fx": "slam", "type": "Normal", "power": 1.0, "windup": 0.24, "recover": 0.22, "lunge": 0.24, "impact": 0.1},
 "frost_shard":   {"name": "Frost Shard", "kind": "projectile", "fx": "ice", "type": "Ice", "power": 1.0, "windup": 0.22, "recover": 0.2, "speed": 360},
 "rally_strike":  {"name": "Rally Strike", "kind": "melee", "fx": "claw", "type": "Fighting", "power": 1.0, "windup": 0.2, "recover": 0.22, "lunge": 0.22, "impact": 0.09},
 "venom_glob":    {"name": "Venom Glob", "kind": "projectile", "fx": "venom", "type": "Poison", "power": 1.0, "windup": 0.24, "recover": 0.2, "speed": 300, "status": {"id": "poison", "chance": 0.15}},
 "tremor_stomp":  {"name": "Tremor Stomp", "kind": "nova", "fx": "slam", "type": "Ground", "power": 1.0, "windup": 0.35, "recover": 0.3, "radius": 70},
 "gale_cutter":   {"name": "Gale Cutter", "kind": "projectile", "fx": "wind", "type": "Flying", "power": 1.0, "windup": 0.18, "recover": 0.18, "speed": 460},
 "swarm_sting":   {"name": "Swarm Sting", "kind": "spray", "fx": "sting", "type": "Bug", "power": 0.45, "windup": 0.2, "recover": 0.2, "speed": 420, "count": 3, "spread": 0.25},
 "night_fang":    {"name": "Night Fang", "kind": "melee", "fx": "claw", "type": "Dark", "power": 1.0, "windup": 0.18, "recover": 0.2, "lunge": 0.2, "impact": 0.08},
 "iron_bash":     {"name": "Iron Bash", "kind": "melee", "fx": "slam", "type": "Steel", "power": 1.1, "windup": 0.32, "recover": 0.26, "lunge": 0.24, "impact": 0.1},
 "glimmer_pulse": {"name": "Glimmer", "kind": "pulse", "fx": "glimmer", "type": "Fairy", "power": 1.0, "windup": 0.24, "recover": 0.2, "delay": 0.3, "radius": 28},
 # starter lines
 "ember_pounce":  {"name": "Ember Pounce", "kind": "dash", "fx": "fireball", "type": "Fire", "power": 1.2, "range": 160, "windup": 0.3, "recover": 0.3, "energy": 100, "dash_speed": 520, "status": {"id": "burn", "chance": 0.3}},
 "flame_lash":    {"name": "Flame Lash", "kind": "line", "fx": "fireball", "type": "Fire", "power": 1.1, "range": 220, "windup": 0.4, "recover": 0.35, "energy": 100, "width": 22, "trail_time": 1.5, "trail_status": "burn"},
 "solar_crown":   {"name": "Solar Crown", "kind": "nova", "fx": "bolt", "type": "Electric", "power": 1.2, "range": 120, "windup": 0.45, "recover": 0.35, "energy": 100, "radius": 125, "status": {"id": "shock", "chance": 0.6}},
 "bubble_bop":    {"name": "Bubble Bop", "kind": "spray", "fx": "jet", "type": "Water", "power": 0.5, "range": 200, "windup": 0.3, "recover": 0.3, "energy": 100, "speed": 330, "count": 3, "spread": 0.4},
 "riptide_slice": {"name": "Riptide Slice", "kind": "dash", "fx": "jet", "type": "Water", "power": 1.4, "range": 200, "windup": 0.3, "recover": 0.3, "energy": 100, "dash_speed": 600, "knockback": 30},
 "pearl_tide":    {"name": "Pearl Tide", "kind": "wave", "fx": "ice", "type": "Ice", "power": 1.0, "range": 999, "windup": 0.5, "recover": 0.4, "energy": 100, "push": 60, "heal_allies": 3},
 "leaf_nibble":   {"name": "Leaf Nibble", "kind": "melee", "fx": "leaf", "type": "Grass", "power": 1.2, "range": 50, "windup": 0.22, "recover": 0.25, "energy": 100, "lunge": 0.22, "impact": 0.09, "hits": 2},
 "thorn_rush":    {"name": "Thorn Rush", "kind": "dash", "fx": "leaf", "type": "Grass", "power": 1.4, "range": 200, "windup": 0.3, "recover": 0.3, "energy": 100, "dash_speed": 600, "status": {"id": "poison", "chance": 0.3}},
 "moonbloom":     {"name": "Moonbloom", "kind": "marks", "fx": "glimmer", "type": "Rock", "power": 1.1, "range": 400, "windup": 0.5, "recover": 0.4, "energy": 100, "count": 4, "delay": 0.8, "radius": 40, "status": {"id": "sleep", "chance": 0.35}},
 "crescent_coil": {"name": "Crescent Coil", "kind": "lanterns", "fx": "crescent", "type": "Electric", "power": 0.6, "range": 400, "windup": 0.5, "recover": 0.4, "energy": 100, "count": 6, "speed": 260},
}
DEF_TIER_SIG = {1: 8, 2: 14, 3: 20, 4: 26, 5: 32, 6: 38, 7: 1}
CATCH = {1: 0.45, 2: 0.35, 3: 0.25, 4: 0.18, 5: 0.12, 6: 0.08, 7: 0.03}

crit = [c for c in C["critters"] if c["id"] not in {n["id"] for n in NEW}]
anchor = next(i for i, c in enumerate(crit) if c["id"] == "seedling")
for n in NEW:
    crit.insert(anchor, n)
    anchor += 1
for c in crit:
    cid = c["id"]
    c["types"] = TYPES[cid]
    c["type"] = TYPES[cid][0]
    if cid in CUTE:
        c["look"] = CUTE[cid]
    if cid in ("pyrevix", "vulpheron", "tidalisk", "maristelle", "thornpup", "verdalune"):
        c["evolved"] = True
    c["catch_rate"] = CATCH[c["tier"]]
    c["xp_yield"] = 20 + c["tier"] * 15
    sig = c.get("signature")
    learn = []
    if sig:
        learn.append([DEF_TIER_SIG[c["tier"]] if not c.get("evolved") else 1, sig])
    if len(c["types"]) > 1:
        learn.append([DEF_TIER_SIG[min(6, c["tier"])] + 6, TY["types"][c["types"][1]]["basic"]])
    c["learnset"] = learn
    if cid in EVO:
        c["evolutions"] = EVO[cid]
# starters: signature early
for sid, sig in (("cinderkit", "ember_pounce"), ("puddlefin", "bubble_bop"), ("sproutling", "leaf_nibble")):
    c = next(x for x in crit if x["id"] == sid)
    c["signature"] = sig
    c["learnset"] = [[7, sig]]
C["critters"] = crit
# keyword text: types now come from types.json
C["types"] = {"_moved": "see data/types.json"}
C["rpg"] = {"_comment": "Adventure stats: stat = base x (1 + (level - 5) x growth). HP is multiplied by hp_scale so battles last long enough to catch.",
            "growth_atk": 0.08, "growth_hp": 0.09, "hp_scale": 3, "start_level": 5, "level_cap_per_badge": [12, 20, 28, 36, 44, 52, 60],
            "xp_curve": {"base": 20, "exp": 1.6}, "bond_per_battle": 3, "bond_max": 100}
(G / "critters.json").write_text(json.dumps(C, indent=1, ensure_ascii=False), encoding="utf-8")

# combat.json: moves get explicit types; basic moves from types.json
for mid, m in K["moves"].items():
    if mid.startswith("_"):
        continue
    if mid in SIG_TYPE:
        m["type"] = SIG_TYPE[mid]
K["moves"].update(NEW_MOVES)
owner = {}
for c in crit:
    if c.get("signature"):
        owner.setdefault(c["signature"], c["type"])
for mid, m in K["moves"].items():
    if not mid.startswith("_") and "type" not in m:
        m["type"] = owner.get(mid, "Normal")
K["basic"] = {t: TY["types"][t]["basic"] for t in TY["order"]}
K["damage"] = {"minimum": 1, "scale": 0.75, "_comment": "Final damage x scale. Type multipliers come from types.json; stab from types.json."}
K["weather"] = {
 "clear": {"name": "Clear skies", "power": {}},
 "sun": {"name": "Harsh sun", "power": {"Fire": 1.5, "Water": 0.5}},
 "rain": {"name": "Rain", "power": {"Water": 1.5, "Fire": 0.5}},
 "storm": {"name": "Thunderstorm", "power": {"Electric": 1.3}},
 "sandstorm": {"name": "Sandstorm", "power": {}, "chip": {"every": 3.0, "damage": 1, "immune": ["Rock", "Ground", "Steel"]}},
 "snow": {"name": "Snow", "power": {"Ice": 1.2}, "chip": {"every": 3.0, "damage": 1, "immune": ["Ice"]}},
 "fog": {"name": "Fog", "power": {}, "dodge": {"Ghost": 0.15, "Dark": 0.15}},
}
for a in K["arenas"]:
    if a["key"] == "frozen":
        a["weather"] = "snow"
K["traits"]["eclipse"] = {"name": "Eclipse", "kind": "primal", "weather": "", "dodge_bonus": 0.2, "text": "The arena darkens; its side gets +20% dodge and enemy shots lose their homing."}
K["traits"]["undertow"]["weather"] = "rain"
K["guard"]["chance"] = {t: g for t, g in zip(TY["order"], [0.2, 0.18, 0.32, 0.12, 0.22, 0.25, 0.3, 0.18, 0.35, 0.12, 0.18, 0.14, 0.42, 0.12, 0.28, 0.16, 0.45, 0.2])}
(G / "combat.json").write_text(json.dumps(K, indent=1, ensure_ascii=False), encoding="utf-8")
print("critters:", len(crit), "moves:", len(K["moves"]))
