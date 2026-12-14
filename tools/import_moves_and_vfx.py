"""Import 115+ iconic Pokemon & Mesozoic moves into game/data/combat.json,
enrich learnsets for all 48 imported Pokemon, ensure every move VFX & projectile
is defined in game/data/effects.json, and extract 24 crisp 64x64 multi-frame
animated move VFX strips from D:\\InfiniteFusion2\\Graphics\\Animations into game/art/vfx/.
"""
import json
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
IF2_ANIM = Path(r"D:\InfiniteFusion2\Graphics\Animations")
VFX_OUT = GAME / "art" / "vfx"


# ------------------------------------------------------------------ 1. Comprehensive Pokemon + Mesozoic Move Library
def mv(name, mtype, kind, power, fx, vfx, pose, **kw):
    d = {"name": name, "type": mtype, "kind": kind, "fx": fx, "vfx": vfx, "pose": pose, "power": power}
    if kind == "melee":
        d.setdefault("range", 74)
        d.setdefault("windup", 0.22)
        d.setdefault("recover", 0.22)
        d.setdefault("lunge", 0.24)
        d.setdefault("impact", 0.1)
    elif kind == "dash":
        d.setdefault("range", 170)
        d.setdefault("windup", 0.24)
        d.setdefault("recover", 0.24)
        d.setdefault("dash_speed", 520)
    elif kind == "projectile":
        d.setdefault("range", 280)
        d.setdefault("windup", 0.24)
        d.setdefault("recover", 0.24)
        d.setdefault("speed", 420)
    elif kind == "beam":
        d.setdefault("range", 330)
        d.setdefault("windup", 0.34)
        d.setdefault("recover", 0.30)
    elif kind == "bolt":
        d.setdefault("range", 300)
        d.setdefault("windup", 0.26)
        d.setdefault("recover", 0.24)
    elif kind == "nova":
        d.setdefault("range", 130)
        d.setdefault("windup", 0.36)
        d.setdefault("recover", 0.30)
        d.setdefault("radius", 130)
    elif kind == "spray":
        d.setdefault("range", 210)
        d.setdefault("windup", 0.26)
        d.setdefault("recover", 0.24)
        d.setdefault("shots", 3)
        d.setdefault("spread", 0.32)
        d.setdefault("speed", 400)
    elif kind == "self":
        d.setdefault("range", 999)
        d.setdefault("windup", 0.26)
        d.setdefault("recover", 0.22)
    d.update(kw)
    return d


FULL_MOVES = {
    # --- FIRE
    "fire_blast": mv("Fire Blast", "Fire", "nova", 1.45, "fireball", "flame", "roar", energy=100, radius=145, knockback=32, status={"id": "burn", "chance": 0.4}),
    "flare_blitz": mv("Flare Blitz", "Fire", "dash", 1.45, "fireball", "flame", "charge", energy=100, dash_speed=580, knockback=36, status={"id": "burn", "chance": 0.35}),
    "fire_fang": mv("Fire Fang", "Fire", "melee", 1.0, "claw", "fang_fire", "bite", status={"id": "burn", "chance": 0.25}),
    "fire_punch": mv("Fire Punch", "Fire", "melee", 1.05, "claw", "fist_fire", "punch", status={"id": "burn", "chance": 0.25}),
    "heat_wave": mv("Heat Wave", "Fire", "spray", 1.15, "fireball", "flame", "roar", shots=4, spread=0.45, status={"id": "burn", "chance": 0.25}),
    "overheat": mv("Overheat", "Fire", "beam", 1.5, "fireball", "magma", "roar", energy=100, knockback=38),
    "eruption": mv("Eruption", "Fire", "nova", 1.55, "fireball", "magma", "stomp", energy=100, radius=160, knockback=40, status={"id": "burn", "chance": 0.5}),
    "blast_burn": mv("Blast Burn", "Fire", "nova", 1.6, "fireball", "magma", "roar", energy=100, radius=165, knockback=44),
    "will_o_wisp": mv("Will-O-Wisp", "Fire", "projectile", 0.4, "fireball", "ember", "cast", status={"id": "burn", "chance": 0.9}),
    "flame_charge": mv("Flame Charge", "Fire", "dash", 0.9, "fireball", "ember", "charge", stage={"stat": "spd", "amount": 1, "who": "self"}),

    # --- WATER
    "surf": mv("Surf", "Water", "nova", 1.2, "jet", "wave", "stomp", radius=145, knockback=28),
    "waterfall": mv("Waterfall", "Water", "dash", 1.15, "jet", "water_slam", "charge", dash_speed=540, knockback=24),
    "scald": mv("Scald", "Water", "projectile", 1.1, "jet", "geyser", "spit", status={"id": "burn", "chance": 0.35}),
    "liquidation": mv("Liquidation", "Water", "melee", 1.15, "jet", "water_blade", "swipe", stage={"stat": "def", "amount": -1, "who": "target", "chance": 0.25}),
    "aqua_tail": mv("Aqua Tail", "Water", "melee", 1.15, "jet", "tail", "spin", knockback=24),
    "hydro_cannon": mv("Hydro Cannon", "Water", "beam", 1.6, "jet", "geyser", "roar", energy=100, knockback=44),
    "muddy_water": mv("Muddy Water", "Water", "spray", 1.1, "jet", "mud", "spit", shots=4, spread=0.4),
    "razor_shell": mv("Razor Shell", "Water", "melee", 1.05, "claw", "water_blade", "swipe"),

    # --- GRASS
    "energy_ball": mv("Energy Ball", "Grass", "projectile", 1.15, "leaf", "leaf", "cast", speed=420),
    "giga_drain": mv("Giga Drain", "Grass", "projectile", 1.05, "leaf", "vine", "cast", heal=0.25),
    "frenzy_plant": mv("Frenzy Plant", "Grass", "nova", 1.6, "leaf", "thorn", "stomp", energy=100, radius=160, status={"id": "root", "chance": 0.5}),
    "wood_hammer": mv("Wood Hammer", "Grass", "dash", 1.4, "slam", "impact", "charge", energy=100, knockback=36),
    "power_whip": mv("Power Whip", "Grass", "melee", 1.3, "leaf", "vine", "swipe", range=110, energy=100),
    "petal_blizzard": mv("Petal Blizzard", "Grass", "nova", 1.25, "leaf", "petal", "spin", radius=140),
    "razor_leaf": mv("Razor Leaf", "Grass", "spray", 0.9, "leaf", "leaf", "flick", shots=3, spread=0.3),
    "synthesis": mv("Synthesis", "Grass", "self", 0.0, "buff", "heal", "puff", heal=0.35, energy=100),
    "leech_seed": mv("Leech Seed", "Grass", "projectile", 0.45, "leaf", "seed", "spit", status={"id": "root", "chance": 0.65}),
    "spore": mv("Spore", "Grass", "nova", 0.2, "dust", "spore", "puff", radius=120, status={"id": "sleep", "chance": 0.85}),

    # --- ELECTRIC
    "thunder": mv("Thunder", "Electric", "bolt", 1.45, "bolt", "lightning", "roar", energy=100, status={"id": "shock", "chance": 0.45}),
    "volt_tackle": mv("Volt Tackle", "Electric", "dash", 1.45, "spark", "lightning", "charge", energy=100, dash_speed=600, status={"id": "shock", "chance": 0.35}),
    "wild_charge": mv("Wild Charge", "Electric", "dash", 1.2, "spark", "spark", "charge", dash_speed=540),
    "discharge": mv("Discharge", "Electric", "nova", 1.15, "spark", "lightning", "puff", radius=135, status={"id": "shock", "chance": 0.35}),
    "thunder_punch": mv("Thunder Punch", "Electric", "melee", 1.05, "spark", "fist", "punch", status={"id": "shock", "chance": 0.25}),
    "thunder_fang": mv("Thunder Fang", "Electric", "melee", 1.0, "spark", "fang_fire", "bite", status={"id": "shock", "chance": 0.25}),
    "thunder_wave": mv("Thunder Wave", "Electric", "bolt", 0.3, "bolt", "spark", "cast", status={"id": "shock", "chance": 0.9}),
    "electro_ball": mv("Electro Ball", "Electric", "projectile", 1.05, "spark", "spark", "spit", speed=470),

    # --- ICE
    "blizzard": mv("Blizzard", "Ice", "nova", 1.45, "ice", "frost", "roar", energy=100, radius=155, knockback=28),
    "ice_punch": mv("Ice Punch", "Ice", "melee", 1.05, "ice", "fist", "punch"),
    "ice_fang": mv("Ice Fang", "Ice", "melee", 1.0, "ice", "fang_ice", "bite"),
    "ice_shard": mv("Ice Shard", "Ice", "projectile", 0.85, "ice", "ice", "flick", speed=540, windup=0.14),
    "icicle_crash": mv("Icicle Crash", "Ice", "nova", 1.2, "ice", "ice", "stomp", radius=115, knockback=24),
    "freeze_dry": mv("Freeze-Dry", "Ice", "beam", 1.1, "ice", "frost", "cast"),
    "avalanche": mv("Avalanche", "Ice", "dash", 1.15, "ice", "frost", "charge", knockback=30),

    # --- ROCK
    "stone_edge": mv("Stone Edge", "Rock", "bolt", 1.35, "rock", "rock", "stomp", energy=100, knockback=28),
    "rock_wrecker": mv("Rock Wrecker", "Rock", "projectile", 1.55, "rock", "meteor", "roar", energy=100, speed=460, knockback=44),
    "rock_blast": mv("Rock Blast", "Rock", "spray", 0.95, "rock", "rock", "spit", shots=4, spread=0.25),
    "power_gem": mv("Power Gem", "Rock", "beam", 1.15, "beam", "crystal", "cast"),
    "meteor_beam": mv("Meteor Beam", "Rock", "beam", 1.5, "beam", "meteor", "roar", energy=100, stage={"stat": "atk", "amount": 1, "who": "self"}),
    "accelerock": mv("Accelerock", "Rock", "dash", 0.9, "rock", "rock", "charge", windup=0.14, dash_speed=580),

    # --- GROUND
    "earth_power": mv("Earth Power", "Ground", "bolt", 1.2, "slam", "quake", "stomp"),
    "fissure": mv("Fissure", "Ground", "nova", 1.55, "slam", "quake", "stomp", energy=100, radius=140, knockback=40),
    "bulldoze": mv("Bulldoze", "Ground", "nova", 0.95, "slam", "quake", "stomp", radius=120, stage={"stat": "spd", "amount": -1, "who": "target"}),
    "high_horsepower": mv("High Horsepower", "Ground", "dash", 1.25, "slam", "impact", "charge", knockback=32),
    "sand_tomb": mv("Sand Tomb", "Ground", "nova", 0.85, "dust", "sand", "spin", radius=115, status={"id": "root", "chance": 0.5}),
    "bone_rush": mv("Bone Rush", "Ground", "melee", 1.05, "slam", "bone", "swipe"),

    # --- DRAGON
    "outrage": mv("Outrage", "Dragon", "dash", 1.45, "claw", "fang_dragon", "charge", energy=100, dash_speed=560, knockback=34),
    "dragon_claw": mv("Dragon Claw", "Dragon", "melee", 1.15, "claw", "claw", "swipe"),
    "dragon_pulse": mv("Dragon Pulse", "Dragon", "beam", 1.2, "pulse", "dragon_burst", "roar"),
    "dragon_rush": mv("Dragon Rush", "Dragon", "dash", 1.3, "slam", "fang_dragon", "charge", energy=100, knockback=36),
    "dragon_dance": mv("Dragon Dance", "Dragon", "self", 0.0, "buff", "buff", "spin", stage={"stat": "atk", "amount": 1, "who": "self"}),
    "dragon_tail": mv("Dragon Tail", "Dragon", "melee", 1.0, "slam", "tail", "spin", knockback=44),
    "roar_of_time": mv("Roar of Time", "Dragon", "beam", 1.6, "beam", "dragon_burst", "roar", energy=100, knockback=42),
    "spacial_rend": mv("Spacial Rend", "Dragon", "beam", 1.5, "crescent", "dragon_burst", "swipe", energy=100),

    # --- FLYING
    "brave_bird": mv("Brave Bird", "Flying", "dash", 1.45, "gust", "wind", "dive", energy=100, dash_speed=620, knockback=36),
    "hurricane": mv("Hurricane", "Flying", "nova", 1.4, "wind", "wind", "flap", energy=100, radius=150, status={"id": "daze", "chance": 0.35}),
    "air_slash": mv("Air Slash", "Flying", "projectile", 1.1, "crescent", "wind", "flap", speed=470),
    "aerial_ace": mv("Aerial Ace", "Flying", "dash", 0.95, "gust", "feather", "dive", windup=0.16, dash_speed=580),
    "sky_attack": mv("Sky Attack", "Flying", "dash", 1.5, "gust", "feather", "dive", energy=100, windup=0.42, dash_speed=640, knockback=40),
    "roost": mv("Roost", "Flying", "self", 0.0, "buff", "heal", "puff", heal=0.35, energy=100),

    # --- FIGHTING
    "close_combat": mv("Close Combat", "Fighting", "melee", 1.45, "slam", "fist", "punch", energy=100, knockback=36),
    "aura_sphere": mv("Aura Sphere", "Fighting", "projectile", 1.2, "pulse", "aura", "cast", speed=480),
    "focus_blast": mv("Focus Blast", "Fighting", "projectile", 1.45, "pulse", "aura", "roar", energy=100, speed=430, knockback=38),
    "brick_break": mv("Brick Break", "Fighting", "melee", 1.05, "slam", "fist", "punch"),
    "mach_punch": mv("Mach Punch", "Fighting", "dash", 0.85, "slam", "fist", "punch", windup=0.12, dash_speed=600),
    "drain_punch": mv("Drain Punch", "Fighting", "melee", 1.05, "slam", "fist", "punch", heal=0.25),
    "sky_uppercut": mv("Sky Uppercut", "Fighting", "dash", 1.15, "slam", "fist", "punch", knockback=34),
    "bulk_up": mv("Bulk Up", "Fighting", "self", 0.0, "buff", "buff", "puff", stage={"stat": "def", "amount": 1, "who": "self"}),

    # --- DARK
    "dark_pulse": mv("Dark Pulse", "Dark", "nova", 1.2, "shade", "dark_pulse", "roar", radius=135),
    "night_slash": mv("Night Slash", "Dark", "melee", 1.1, "claw", "shadow_claw", "swipe"),
    "sucker_punch": mv("Sucker Punch", "Dark", "dash", 1.05, "shade", "shadow_claw", "charge", windup=0.14, dash_speed=600),
    "foul_play": mv("Foul Play", "Dark", "melee", 1.2, "shade", "fang_dark", "swipe"),
    "snarl": mv("Snarl", "Dark", "spray", 0.9, "shade", "dark_pulse", "roar", shots=3, stage={"stat": "atk", "amount": -1, "who": "target", "chance": 0.5}),
    "nasty_plot": mv("Nasty Plot", "Dark", "self", 0.0, "buff", "buff", "cast", stage={"stat": "atk", "amount": 2, "who": "self"}, energy=100),

    # --- GHOST
    "shadow_ball": mv("Shadow Ball", "Ghost", "projectile", 1.2, "shade", "shadow", "cast", speed=430),
    "shadow_claw": mv("Shadow Claw", "Ghost", "melee", 1.1, "claw", "shadow_claw", "swipe"),
    "shadow_sneak": mv("Shadow Sneak", "Ghost", "dash", 0.85, "shade", "shadow", "charge", windup=0.14, dash_speed=620),
    "phantom_force": mv("Phantom Force", "Ghost", "dash", 1.35, "shade", "ghostface", "charge", energy=100, dash_speed=600),
    "hex": mv("Hex", "Ghost", "bolt", 1.1, "shade", "ghostface", "cast"),
    "poltergeist": mv("Poltergeist", "Ghost", "nova", 1.35, "shade", "ghostface", "roar", energy=100, radius=135),

    # --- PSYCHIC
    "psychic": mv("Psychic", "Psychic", "bolt", 1.25, "pulse", "psy", "cast", knockback=26),
    "psyshock": mv("Psyshock", "Psychic", "bolt", 1.15, "pulse", "psy", "cast"),
    "psybeam": mv("Psybeam", "Psychic", "beam", 1.0, "beam", "psy", "cast"),
    "zen_headbutt": mv("Zen Headbutt", "Psychic", "dash", 1.1, "pulse", "psy", "charge"),
    "calm_mind": mv("Calm Mind", "Psychic", "self", 0.0, "buff", "buff", "cast", stage={"stat": "atk", "amount": 1, "who": "self"}),
    "psystrike": mv("Psystrike", "Psychic", "nova", 1.5, "pulse", "psy", "roar", energy=100, radius=145, knockback=36),

    # --- STEEL
    "flash_cannon": mv("Flash Cannon", "Steel", "beam", 1.25, "beam", "metal", "spit"),
    "iron_head": mv("Iron Head", "Steel", "dash", 1.15, "slam", "metal", "charge", knockback=28),
    "iron_tail": mv("Iron Tail", "Steel", "melee", 1.2, "slam", "metal", "spin", knockback=30),
    "meteor_mash": mv("Meteor Mash", "Steel", "melee", 1.3, "slam", "metal", "punch", energy=100, stage={"stat": "atk", "amount": 1, "who": "self", "chance": 0.3}),
    "bullet_punch": mv("Bullet Punch", "Steel", "dash", 0.85, "slam", "metal", "punch", windup=0.12, dash_speed=600),
    "heavy_slam": mv("Heavy Slam", "Steel", "nova", 1.35, "slam", "quake", "stomp", energy=100, radius=130, knockback=36),
    "iron_defense": mv("Iron Defense", "Steel", "self", 0.0, "buff", "shell", "puff", stage={"stat": "def", "amount": 2, "who": "self"}, energy=100),

    # --- POISON
    "sludge_bomb": mv("Sludge Bomb", "Poison", "projectile", 1.2, "venom", "venom", "spit", status={"id": "poison", "chance": 0.35}),
    "sludge_wave": mv("Sludge Wave", "Poison", "nova", 1.3, "venom", "venom", "stomp", energy=100, radius=140, status={"id": "poison", "chance": 0.35}),
    "poison_jab": mv("Poison Jab", "Poison", "melee", 1.1, "sting", "sting", "swipe", status={"id": "poison", "chance": 0.3}),
    "gunk_shot": mv("Gunk Shot", "Poison", "projectile", 1.4, "venom", "tar", "spit", energy=100, status={"id": "poison", "chance": 0.4}),
    "cross_poison": mv("Cross Poison", "Poison", "melee", 1.05, "claw", "venom", "swipe", status={"id": "poison", "chance": 0.3}),
    "toxic": mv("Toxic", "Poison", "projectile", 0.35, "venom", "venom", "spit", status={"id": "poison", "chance": 0.95}),

    # --- BUG
    "x_scissor": mv("X-Scissor", "Bug", "melee", 1.15, "claw", "claw", "swipe"),
    "bug_buzz": mv("Bug Buzz", "Bug", "nova", 1.2, "pulse", "roar_wave", "roar", radius=130),
    "megahorn": mv("Megahorn", "Bug", "dash", 1.4, "slam", "horn", "charge", energy=100, knockback=34),
    "leech_life": mv("Leech Life", "Bug", "melee", 1.1, "sting", "fang_bug", "bite", heal=0.25),
    "sticky_web": mv("Sticky Web", "Bug", "spray", 0.65, "dust", "web", "spit", shots=3, status={"id": "root", "chance": 0.5}),

    # --- FAIRY
    "moonblast": mv("Moonblast", "Fairy", "projectile", 1.25, "glimmer", "moon", "cast", speed=430),
    "dazzling_gleam": mv("Dazzling Gleam", "Fairy", "nova", 1.15, "glimmer", "sparkle", "puff", radius=140),
    "play_rough": mv("Play Rough", "Fairy", "dash", 1.2, "glimmer", "star", "charge"),
    "draining_kiss": mv("Draining Kiss", "Fairy", "melee", 0.95, "glimmer", "heart", "bite", heal=0.3),
    "moonlight": mv("Moonlight", "Fairy", "self", 0.0, "buff", "heal", "puff", heal=0.35, energy=100),

    # --- NORMAL
    "hyper_beam": mv("Hyper Beam", "Normal", "beam", 1.6, "beam", "beam", "roar", energy=100, knockback=44),
    "giga_impact": mv("Giga Impact", "Normal", "dash", 1.6, "slam", "impact", "charge", energy=100, dash_speed=600, knockback=46),
    "extreme_speed": mv("Extreme Speed", "Normal", "dash", 1.15, "gust", "star", "charge", windup=0.10, dash_speed=680),
    "body_slam": mv("Body Slam", "Normal", "dash", 1.1, "slam", "impact", "stomp", knockback=28, status={"id": "shock", "chance": 0.25}),
    "quick_attack": mv("Quick Attack", "Normal", "dash", 0.85, "gust", "impact", "charge", windup=0.12, dash_speed=600),
    "swords_dance": mv("Swords Dance", "Normal", "self", 0.0, "buff", "buff", "spin", stage={"stat": "atk", "amount": 2, "who": "self"}, energy=100),
    "recover": mv("Recover", "Normal", "self", 0.0, "buff", "heal", "puff", heal=0.38, energy=100),
    "hyper_voice": mv("Hyper Voice", "Normal", "nova", 1.2, "pulse", "roar_wave", "roar", radius=145),

    # --- MESOZOIC ERA SIGNATURE MOVES
    "amber_prison": mv("Amber Prison", "Rock", "nova", 1.3, "rock", "amber", "cast", energy=100, radius=130, status={"id": "root", "chance": 0.7}),
    "cretaceous_meteor": mv("Cretaceous Meteor", "Dragon", "nova", 1.6, "fireball", "meteor", "roar", energy=100, radius=165, knockback=45, status={"id": "burn", "chance": 0.45}),
    "fossil_fang": mv("Fossil Fang", "Rock", "melee", 1.2, "claw", "fang_dragon", "bite", knockback=22),
    "tectonic_stomp": mv("Tectonic Stomp", "Ground", "nova", 1.35, "slam", "quake", "stomp", energy=100, radius=145, knockback=36),
    "cycad_storm": mv("Cycad Storm", "Grass", "spray", 1.25, "leaf", "leaf", "flap", energy=100, shots=5, spread=0.5),
    "glacier_crush": mv("Glacier Crush", "Ice", "dash", 1.35, "ice", "frost", "charge", energy=100, knockback=36),
    "tar_pit": mv("Tar Pit", "Poison", "nova", 1.15, "venom", "tar", "stomp", radius=135, status={"id": "root", "chance": 0.55}),
}


# ------------------------------------------------------------------ 2. Rich Pokemon Learnsets
LEARNSET_UPDATES = {
    "tyrunt": [[1, "ancient_power"], [8, "fossil_fang"], [14, "crunch"], [22, "dragon_claw"], [28, "rock_slide"]],
    "tyrantrum": [[1, "ancient_power"], [14, "crunch"], [22, "dragon_claw"], [30, "earthquake"], [34, "head_smash"], [44, "cretaceous_meteor"]],
    "amaura": [[1, "ancient_power"], [10, "ice_shard"], [16, "ice_beam"], [24, "freeze_dry"]],
    "aurorus": [[1, "ancient_power"], [16, "ice_beam"], [26, "freeze_dry"], [34, "blizzard"], [42, "glacier_crush"]],
    "cranidos": [[1, "ancient_power"], [10, "zen_headbutt"], [16, "rock_slide"], [24, "iron_head"]],
    "rampardos": [[1, "ancient_power"], [16, "rock_slide"], [24, "zen_headbutt"], [30, "head_smash"], [40, "earthquake"]],
    "shieldon": [[1, "ancient_power"], [12, "iron_defense"], [18, "iron_head"], [24, "rock_slide"]],
    "bastiodon": [[1, "ancient_power"], [18, "iron_head"], [28, "heavy_slam"], [34, "stone_edge"], [42, "earthquake"]],
    "omanyte": [[1, "ancient_power"], [10, "aqua_jet"], [18, "scald"], [24, "rock_blast"]],
    "omastar": [[1, "ancient_power"], [18, "scald"], [28, "ice_beam"], [34, "hydro_pump"], [42, "meteor_beam"]],
    "kabuto": [[1, "ancient_power"], [10, "aqua_jet"], [18, "razor_shell"], [24, "x_scissor"]],
    "kabutops": [[1, "ancient_power"], [18, "liquidation"], [26, "x_scissor"], [34, "stone_edge"], [42, "night_slash"]],
    "aerodactyl": [[1, "ancient_power"], [12, "wing_attack"], [20, "crunch"], [28, "rock_slide"], [36, "iron_head"], [44, "sky_attack"]],
    "mega_aerodactyl": [[1, "wing_attack"], [28, "stone_edge"], [36, "head_smash"], [44, "sky_attack"]],
    "anorith": [[1, "ancient_power"], [12, "x_scissor"], [18, "aqua_jet"], [24, "rock_blast"]],
    "armaldo": [[1, "ancient_power"], [18, "x_scissor"], [28, "stone_edge"], [36, "earthquake"], [44, "amber_prison"]],
    "lileep": [[1, "ancient_power"], [10, "giga_drain"], [18, "energy_ball"], [24, "sludge_bomb"]],
    "cradily": [[1, "ancient_power"], [18, "giga_drain"], [28, "stone_edge"], [36, "solar_beam"], [44, "amber_prison"]],
    "tropius": [[1, "razor_leaf"], [14, "air_slash"], [22, "leaf_blade"], [30, "cycad_storm"], [38, "solar_beam"], [44, "earthquake"]],
    "lapras": [[1, "aqua_jet"], [14, "ice_shard"], [22, "surf"], [30, "ice_beam"], [38, "hydro_pump"], [44, "blizzard"]],
    "larvitar": [[1, "ancient_power"], [10, "bulldoze"], [16, "rock_slide"], [20, "crunch"]],
    "pupitar": [[1, "rock_slide"], [18, "crunch"], [26, "iron_defense"], [34, "earthquake"]],
    "tyranitar": [[1, "rock_slide"], [24, "crunch"], [34, "dark_pulse"], [40, "stone_edge"], [46, "earthquake"], [52, "hyper_beam"]],
    "mega_tyranitar": [[1, "crunch"], [40, "stone_edge"], [46, "earthquake"], [52, "giga_impact"]],
    "gible": [[1, "dragon_rend"], [10, "sand_tomb"], [16, "dragon_claw"], [22, "crunch"]],
    "gabite": [[1, "dragon_claw"], [18, "crunch"], [26, "bulldoze"], [34, "dragon_rush"]],
    "garchomp": [[1, "dragon_claw"], [24, "crunch"], [34, "earthquake"], [42, "outrage"], [48, "draco_meteor"]],
    "mega_garchomp": [[1, "dragon_claw"], [36, "earthquake"], [44, "outrage"], [50, "draco_meteor"]],
    "salamence": [[1, "dragon_claw"], [20, "air_slash"], [30, "flamethrower"], [38, "fly" if False else "brave_bird"], [46, "draco_meteor"]],
    "groudon": [[1, "earthquake"], [28, "stone_edge"], [36, "flamethrower"], [44, "eruption"], [50, "precipice_blades"]],
    "primal_groudon": [[1, "earthquake"], [40, "eruption"], [46, "solar_beam"], [50, "precipice_blades"]],
    "kyogre": [[1, "surf"], [28, "ice_beam"], [36, "thunder"], [44, "hydro_pump"], [50, "origin_pulse"]],
    "primal_kyogre": [[1, "surf"], [40, "thunder"], [46, "blizzard"], [50, "origin_pulse"]],
    "rayquaza": [[1, "air_slash"], [28, "dragon_claw"], [36, "extreme_speed"], [44, "draco_meteor"], [50, "dragon_ascent"]],
    "mega_rayquaza": [[1, "extreme_speed"], [40, "outrage"], [46, "draco_meteor"], [50, "dragon_ascent"]],
    "pikachu": [[1, "quick_attack"], [8, "thunder_wave"], [14, "electro_ball"], [20, "iron_tail"], [26, "thunderbolt"], [36, "volt_tackle"]],
    "bulbasaur": [[1, "razor_leaf"], [8, "leech_seed"], [12, "sludge_bomb"], [15, "giga_drain"]],
    "ivysaur": [[1, "razor_leaf"], [16, "giga_drain"], [22, "sludge_bomb"], [28, "energy_ball"]],
    "venusaur": [[1, "giga_drain"], [24, "sludge_bomb"], [32, "petal_blizzard"], [38, "solar_beam"], [46, "frenzy_plant"]],
    "mega_venusaur": [[1, "sludge_wave"], [34, "solar_beam"], [42, "frenzy_plant"]],
    "charmander": [[1, "ember_shot"], [8, "fire_fang"], [14, "flame_charge"]],
    "charmeleon": [[1, "fire_fang"], [16, "flame_charge"], [24, "dragon_claw"], [30, "flamethrower"]],
    "charizard": [[1, "air_slash"], [24, "dragon_claw"], [32, "flamethrower"], [40, "flare_blitz"], [46, "fire_blast"], [52, "blast_burn"]],
    "mega_charizard_x": [[1, "dragon_claw"], [34, "flamethrower"], [42, "flare_blitz"], [48, "outrage"]],
    "squirtle": [[1, "aqua_jet"], [8, "razor_shell"], [14, "surf"]],
    "wartortle": [[1, "aqua_jet"], [16, "scald"], [24, "aqua_tail"], [30, "ice_beam"]],
    "blastoise": [[1, "scald"], [26, "ice_beam"], [34, "flash_cannon"], [40, "hydro_pump"], [48, "hydro_cannon"]],
    "mega_blastoise": [[1, "aura_sphere"], [34, "dark_pulse"], [40, "hydro_pump"], [48, "hydro_cannon"]],
}


# ------------------------------------------------------------------ 3. Extract 24 Animated VFX Strips from InfiniteFusion2
# Maps our VFX sheet key -> preferred IF2 animation PNGs (first existing file wins!)
VFX_SHEET_SOURCES = {
    "flame": ["015-Fire01.png", "Fire3.png", "Flames.png"],
    "magma": ["030-Explosion01.png", "PRAS- Blaze Kick.png", "015-Fire01.png"],
    "water": ["018-Water01.png", "PRAS- Aqua Jet.png", "PRAS- Brine.png"],
    "leaf": ["PRAS- Bloom Doom.png", "DustandGrass.png"],
    "lightning": ["017-Thunder01.png", "PRAS- Charge Beam.png"],
    "ice": ["016-Ice01.png", "Ice1.png"],
    "rock": ["Earth1.png", "GEN8- Precipice Blades.png"],
    "quake": ["GEN8- Precipice Blades.png", "Earth1.png"],
    "dragon": ["GEN8- DragonEnergy.png", "Dragon_Claw.png"],
    "meteor": ["GEN8- Meteor Beam.png", "030-Explosion01.png"],
    "wind": ["PRAS- Air Slash.png", "Gust.png", "PRAS- Brave Bird.png"],
    "claw": ["Dragon_Claw.png", "003-Attack01.png"],
    "bite": ["PRAS- Bite.png", "PRAS- Bug Bite.png"],
    "fist": ["GEN8- Elemental Punch.png", "PRAS- All Out Pummeling.png", "003-Attack01.png"],
    "aura": ["PRAS- Aura Sphere.png", "023-Burst01.png"],
    "dark": ["PRAS- Dark Pulse.png", "022-Darkness01.png"],
    "ghost": ["PRAS- Curse.png", "022-Darkness01.png"],
    "psy": ["PRAS- Confuse Ray.png", "PRAS- Barrier.png"],
    "metal": ["Iron Head.png", "GEN8- Sunsteel Strike.png"],
    "venom": ["PRAS- Cross Poison.png", "PRAS- Clear Smog.png"],
    "bug": ["PRAS- Bug Buzz.png", "PRAS- Bug Bite.png"],
    "fairy": ["PRAS- Aromatherapy.png", "PRAS- Baby Doll Eyes.png"],
    "beam": ["PRAS- Charge Beam.png", "GEN8- Strange Beam.png", "023-Burst01.png"],
    "heal": ["Heal3.png", "Heal5.png"],
    "buff": ["PRAS- Bulk Up.png", "Heal5.png"],
    "impact": ["023-Burst01.png", "004-Attack02.png"],
}

# Map every effects.json vfx key -> one of our 26 animated sprite strips above
VFX_TO_SHEET = {
    "flame": "flame", "ember": "flame", "magma": "magma", "fang_fire": "bite", "fist_fire": "fist", "smoke": "dark",
    "water_jet": "water", "water_slam": "water", "water_blade": "water", "fang_water": "bite", "bubble": "water", "geyser": "water", "wave": "water",
    "leaf": "leaf", "fang_leaf": "bite", "petal": "leaf", "seed": "leaf", "thorn": "leaf", "vine": "leaf", "spore": "leaf",
    "lightning": "lightning", "spark": "lightning",
    "ice": "ice", "fang_ice": "bite", "frost": "ice",
    "rock": "rock", "crystal": "rock", "amber": "rock", "quake": "quake", "sand": "rock", "mud": "rock",
    "horn": "impact", "impact": "impact", "fist": "fist", "bone": "rock", "tail": "impact",
    "claw": "claw", "shadow_claw": "claw", "fang_dark": "bite", "fang_dragon": "bite", "fang_bug": "bite",
    "scale": "dragon", "dragon_burst": "dragon", "meteor": "meteor",
    "shadow": "ghost", "ghostface": "ghost", "lantern": "ghost", "dark_pulse": "dark",
    "psy": "psy", "rune": "psy", "beam": "beam", "aura": "aura",
    "venom": "venom", "tar": "venom", "sting": "venom", "web": "bug",
    "dust": "wind", "wind": "wind", "feather": "wind",
    "metal": "metal", "shell": "metal",
    "puff": "buff", "sparkle": "fairy", "star": "fairy", "heart": "fairy", "moon": "fairy",
    "roar_wave": "bug", "heal": "heal", "buff": "buff",
}


def extract_vfx_strip(src_path: Path, out_path: Path, size: int = 64, max_frames: int = 8) -> int:
    im = Image.open(src_path).convert("RGBA")
    cols = max(1, im.width // 192)
    rows = max(1, im.height // 192)
    frames = []
    for r in range(rows):
        for c in range(cols):
            cell = im.crop((c * 192, r * 192, (c + 1) * 192, (r + 1) * 192))
            if cell.getbbox() is not None:
                frames.append(cell)
    if not frames:
        # Fallback if non-192 sheet: treat whole image as 1 frame
        frames = [im]
    # Evenly sample up to max_frames so animation plays briskly (~0.45s at 16fps)
    if len(frames) > max_frames:
        idxs = [int(round(i * (len(frames) - 1) / (max_frames - 1))) for i in range(max_frames)]
        frames = [frames[i] for i in idxs]
    strip = Image.new("RGBA", (size * len(frames), size), (0, 0, 0, 0))
    for i, fr in enumerate(frames):
        fr_s = fr.resize((size, size), Image.NEAREST)
        strip.paste(fr_s, (i * size, 0), fr_s)
    strip.save(out_path)
    return len(frames)


def main():
    # 1. Update combat.json
    cm_path = GAME / "data" / "combat.json"
    cm = json.load(open(cm_path, encoding="utf-8"))
    added = 0
    for k, v in FULL_MOVES.items():
        if k not in cm["moves"]:
            cm["moves"][k] = v
            added += 1
    json.dump(cm, open(cm_path, "w", encoding="utf-8"), indent=1)
    print(f"combat.json: added {added} moves (total {len(cm['moves'])})")

    # 2. Enrich Pokemon learnsets in critters.json
    cr_path = GAME / "data" / "critters.json"
    cr = json.load(open(cr_path, encoding="utf-8"))
    upd = 0
    for c in cr["critters"]:
        if c["id"] in LEARNSET_UPDATES:
            c["learnset"] = LEARNSET_UPDATES[c["id"]]
            upd += 1
    json.dump(cr, open(cr_path, "w", encoding="utf-8"), indent=1)
    print(f"critters.json: enriched learnsets for {upd} Pokemon")

    # 3. Extract 26 animated VFX sprite strips from InfiniteFusion2
    VFX_OUT.mkdir(parents=True, exist_ok=True)
    made = 0
    for key, cands in VFX_SHEET_SOURCES.items():
        src = None
        for nm in cands:
            p = IF2_ANIM / nm
            if p.exists():
                src = p
                break
        if src:
            nf = extract_vfx_strip(src, VFX_OUT / f"{key}.png", size=64, max_frames=8)
            made += 1
    print(f"Extracted {made}/{len(VFX_SHEET_SOURCES)} animated move VFX sheets into game/art/vfx/")

    # 4. Update effects.json: fix missing vfx/projectiles + attach sheet key to every vfx
    fx_path = GAME / "data" / "effects.json"
    fx = json.load(open(fx_path, encoding="utf-8"))
    extra_proj = {
        "rock": {"color": "#a89268", "core": "#e4d4b0", "radius": 7, "trail": {"count": 1, "life": 0.25, "size": 3}},
        "ice": {"color": "#8fdfff", "core": "#ffffff", "radius": 6, "trail": {"count": 1, "life": 0.25, "size": 3}},
        "gust": {"color": "#d8e8ff", "core": "#ffffff", "radius": 6, "trail": {"count": 1, "life": 0.2, "size": 3}},
        "wind": {"color": "#c8e6ff", "core": "#ffffff", "radius": 7, "trail": {"count": 1, "life": 0.22, "size": 3}},
        "crescent": {"color": "#d8c8ff", "core": "#ffffff", "radius": 7, "trail": {"count": 1, "life": 0.2, "size": 3}},
        "glimmer": {"color": "#ff9ee0", "core": "#fff4fb", "radius": 6, "trail": {"count": 1, "life": 0.25, "size": 3}},
        "sting": {"color": "#b460e8", "core": "#f0c8ff", "radius": 5, "trail": {"count": 1, "life": 0.2, "size": 2}},
        "venom": {"color": "#9a44cc", "core": "#e0a0ff", "radius": 6, "trail": {"count": 1, "life": 0.28, "size": 3}},
    }
    for k, v in extra_proj.items():
        fx["projectiles"].setdefault(k, v)

    extra_vfx = {
        "meteor": {"shape": "flame", "c1": "#ff7828", "c2": "#fff098", "contact": "none", "impact": "crack", "n": 18, "grav": 180},
        "web": {"shape": "smoke", "c1": "#e4ecff", "c2": "#ffffff", "contact": "none", "impact": "burst", "n": 10, "grav": 20},
        "dragon_burst": {"shape": "star", "c1": "#7e57ff", "c2": "#ffd0ff", "contact": "none", "impact": "burst", "n": 14, "grav": 0},
        "dark_pulse": {"shape": "smoke", "c1": "#2a1842", "c2": "#e83c58", "contact": "none", "impact": "burst", "n": 14, "grav": 0},
        "aura": {"shape": "star", "c1": "#4ea8ff", "c2": "#d8f4ff", "contact": "none", "impact": "burst", "n": 12, "grav": 0},
        "heal": {"shape": "sparkle", "c1": "#58e88a", "c2": "#e8fff0", "contact": "none", "impact": "rise", "n": 12, "grav": -60},
        "buff": {"shape": "star", "c1": "#ffd44a", "c2": "#fff8c8", "contact": "none", "impact": "rise", "n": 12, "grav": -70},
    }
    for k, v in extra_vfx.items():
        fx["vfx"].setdefault(k, v)

    for k, v in fx["vfx"].items():
        if isinstance(v, dict):
            v["sheet"] = VFX_TO_SHEET.get(k, "impact")

    json.dump(fx, open(fx_path, "w", encoding="utf-8"), indent=1)
    print(f"effects.json: {len(fx['projectiles'])} projectiles, {len(fx['vfx'])} vfx (all linked to animated sheets!)")


if __name__ == "__main__":
    main()
