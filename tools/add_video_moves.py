"""
1. Register the 6 new PB Ranked environmental arenas in game/data/combat.json.
2. Add the 11 missing iconic moves observed in PB Ranked Season 1 Championship (__A593CQgQg):
   psychic_fangs, poison_fang, mystical_fire, seed_bomb, crabhammer, icy_wind,
   ingrain, dig, toxic_spikes, stealth_rock, spikes
3. Ensure every new move's fx key exists in game/data/effects.json and assign moves to
   matching Pokemon & Mesozoic species learnsets in game/data/critters.json.
"""
import json, os

ROOT = r"F:\CritterClash\game\data"
COMBAT_PATH = os.path.join(ROOT, "combat.json")
FX_PATH = os.path.join(ROOT, "effects.json")
CRIT_PATH = os.path.join(ROOT, "critters.json")

with open(COMBAT_PATH, "r", encoding="utf-8") as f:
    combat = json.load(f)
with open(FX_PATH, "r", encoding="utf-8") as f:
    fx = json.load(f)
with open(CRIT_PATH, "r", encoding="utf-8") as f:
    crit = json.load(f)

# 1. Register new arenas in combat.json["arenas"]
existing_keys = {a["key"] for a in combat["arenas"]}
new_arenas = [
    {"key": "island_beach", "name": "Mesozoic Atoll", "weather": "clear", "tint": "#e0cc9e", "line": "#ffffff", "ambient": "petals"},
    {"key": "stadium_dirt", "name": "League Dirt Pitch", "weather": "clear", "tint": "#b08e64", "line": "#ece2cc", "ambient": "dust"},
    {"key": "turf_stadium", "name": "Emerald League Turf", "weather": "clear", "tint": "#3e984e", "line": "#ffffff", "ambient": "petals"},
    {"key": "tech_gym", "name": "Amber-Tech Arena", "weather": "storm", "tint": "#3a404e", "line": "#6ef0e6", "ambient": "sparks"},
    {"key": "amber_pillar", "name": "Amber Chain Pillar", "weather": "fog", "tint": "#5c566c", "line": "#ffb84d", "ambient": "embers"},
    {"key": "ice_rink", "name": "Glacial Ice Rink", "weather": "snow", "tint": "#c6daea", "line": "#ffffff", "ambient": "snow"},
]
added_arenas = 0
for a in new_arenas:
    if a["key"] not in existing_keys:
        combat["arenas"].append(a)
        added_arenas += 1

# 2. Add 11 video moves
new_moves = {
    "psychic_fangs": {
        "name": "Psychic Fangs",
        "type": "Psychic",
        "kind": "melee",
        "power": 1.15,
        "range": 95,
        "windup": 0.24,
        "recover": 0.30,
        "breaks_guard": True,
        "fx": "fang_psy",
        "sfx": "hit",
        "desc": "Giant psychic jaws clamp down and shatter barriers and guard stances.",
    },
    "poison_fang": {
        "name": "Poison Fang",
        "type": "Poison",
        "kind": "melee",
        "power": 0.95,
        "range": 90,
        "windup": 0.22,
        "recover": 0.28,
        "status": "poison",
        "status_chance": 0.55,
        "fx": "fang_poison",
        "sfx": "hit",
        "desc": "Toxic fanged bite that badly poisons the target.",
    },
    "mystical_fire": {
        "name": "Mystical Fire",
        "type": "Fire",
        "kind": "projectile",
        "power": 1.05,
        "range": 330,
        "speed": 390,
        "windup": 0.26,
        "recover": 0.30,
        "debuff": {"stat": "atk", "stages": -1, "chance": 0.75},
        "fx": "fireball",
        "sfx": "fire",
        "desc": "A spiraling mystical flame that weakens the target's attack.",
    },
    "seed_bomb": {
        "name": "Seed Bomb",
        "type": "Grass",
        "kind": "projectile",
        "power": 1.10,
        "range": 310,
        "speed": 370,
        "windup": 0.25,
        "recover": 0.30,
        "aoe": 65,
        "fx": "leaf",
        "sfx": "hit",
        "desc": "Hurls an explosive barrage of hard-shelled seeds.",
    },
    "crabhammer": {
        "name": "Crabhammer",
        "type": "Water",
        "kind": "melee",
        "power": 1.32,
        "range": 98,
        "windup": 0.30,
        "recover": 0.36,
        "crit_bonus": 0.25,
        "fx": "wave",
        "sfx": "heavy",
        "desc": "A crushing hydro-pincer smash with a high critical-hit ratio.",
    },
    "icy_wind": {
        "name": "Icy Wind",
        "type": "Ice",
        "kind": "wave",
        "power": 0.85,
        "range": 290,
        "windup": 0.24,
        "recover": 0.28,
        "debuff": {"stat": "spd", "stages": -1, "chance": 1.0},
        "fx": "ice",
        "sfx": "ice",
        "desc": "A sweeping gust of freezing wind that lowers enemy speed.",
    },
    "ingrain": {
        "name": "Ingrain",
        "type": "Grass",
        "kind": "self",
        "power": 0.0,
        "range": 0,
        "windup": 0.28,
        "recover": 0.28,
        "heal": 0.24,
        "buff": {"stat": "def", "stages": 1},
        "fx": "heal",
        "sfx": "buff",
        "desc": "Lays roots into the arena floor to restore HP and boost Defense.",
    },
    "dig": {
        "name": "Dig",
        "type": "Ground",
        "kind": "dash",
        "power": 1.15,
        "range": 270,
        "speed": 470,
        "windup": 0.28,
        "recover": 0.34,
        "fx": "slam",
        "sfx": "heavy",
        "desc": "Burrows rapidly beneath the arena floor and erupts under the foe.",
    },
    "toxic_spikes": {
        "name": "Toxic Spikes",
        "type": "Poison",
        "kind": "self",
        "power": 0.0,
        "range": 0,
        "windup": 0.26,
        "recover": 0.26,
        "hazard": "toxic_spikes",
        "fx": "poison",
        "sfx": "buff",
        "desc": "Scatters venomous spikes across the enemy side to poison switch-ins.",
    },
    "stealth_rock": {
        "name": "Stealth Rock",
        "type": "Rock",
        "kind": "self",
        "power": 0.0,
        "range": 0,
        "windup": 0.26,
        "recover": 0.26,
        "hazard": "stealth_rock",
        "fx": "rock",
        "sfx": "heavy",
        "desc": "Lays jagged floating stones on the enemy side that damage switch-ins.",
    },
    "spikes": {
        "name": "Spikes",
        "type": "Ground",
        "kind": "self",
        "power": 0.0,
        "range": 0,
        "windup": 0.26,
        "recover": 0.26,
        "hazard": "spikes",
        "fx": "slam",
        "sfx": "hit",
        "desc": "Scatters sharp caltrops across the enemy field to injure switch-ins.",
    },
}

added_moves = 0
for mid, md in new_moves.items():
    if mid not in combat["moves"]:
        combat["moves"][mid] = md
        added_moves += 1

# Ensure drain_punch has drain flag
if "drain_punch" in combat["moves"]:
    combat["moves"]["drain_punch"]["drain"] = 0.5
if "giga_drain" in combat["moves"]:
    combat["moves"]["giga_drain"]["drain"] = 0.5

# 3. Ensure custom move_fx entries exist in effects.json
mfx = fx.setdefault("move_fx", {})
if "fang_psy" not in mfx:
    mfx["fang_psy"] = {"shape": "ring", "c1": "#f2559a", "c2": "#ffd6ec", "contact": "jaws", "impact": "burst", "n": 10, "grav": 40, "sheet": "bite"}
if "fang_poison" not in mfx:
    mfx["fang_poison"] = {"shape": "smoke", "c1": "#9d4edd", "c2": "#e0aaff", "contact": "jaws", "impact": "burst", "n": 10, "grav": 80, "sheet": "bite"}

# 4. Assign new moves to fitting Pokemon & Mesozoic species learnsets
LEARN_MAP = {
    "ambervoir": ["mystical_fire", "psychic_fangs"],
    "gardevoir": ["mystical_fire"],
    "mega_gardevoir": ["mystical_fire"],
    "tyrantrum": ["psychic_fangs", "stealth_rock"],
    "tyrannoblaze": ["psychic_fangs", "dig"],
    "tyranitar": ["stealth_rock", "dig"],
    "mega_tyranitar": ["stealth_rock", "dig"],
    "garchomp": ["dig", "stealth_rock"],
    "mega_garchomp": ["dig", "stealth_rock"],
    "aerodactyl": ["stealth_rock"],
    "omastar": ["spikes", "toxic_spikes"],
    "kabutops": ["crabhammer", "dig"],
    "aurorus": ["icy_wind", "stealth_rock"],
    "cryodon": ["icy_wind"],
    "aeonyx": ["stealth_rock", "dig"],
    "venusaur": ["seed_bomb", "ingrain"],
    "triceragrove": ["seed_bomb", "ingrain"],
    "megalomaw": ["crabhammer", "psychic_fangs"],
    "gengar": ["toxic_spikes", "poison_fang"],
    "blastoise": ["icy_wind", "crabhammer"],
    "charizard": ["mystical_fire", "dig"],
    "kyogre": ["icy_wind"],
    "groudon": ["stealth_rock", "dig"],
}
assigned = 0
for c in crit["critters"]:
    cid = c["id"]
    if cid in LEARN_MAP:
        ls = c.setdefault("learnset", [])
        existing_m = {e[1] for e in ls if isinstance(e, list) and len(e) >= 2}
        for i, mv in enumerate(LEARN_MAP[cid]):
            if mv not in existing_m:
                ls.append([22 + i * 10, mv])
                assigned += 1

with open(COMBAT_PATH, "w", encoding="utf-8") as f:
    json.dump(combat, f, indent=1, ensure_ascii=False)
with open(FX_PATH, "w", encoding="utf-8") as f:
    json.dump(fx, f, indent=1, ensure_ascii=False)
with open(CRIT_PATH, "w", encoding="utf-8") as f:
    json.dump(crit, f, indent=1, ensure_ascii=False)

print(f"Added {added_arenas} arenas, {added_moves} moves, {assigned} learnset entries. Total moves: {len(combat['moves'])}.")
