import json
import os

ROOT = r"F:\CritterClash\game"
COMBAT_PATH = os.path.join(ROOT, "data", "combat.json")
CRIT_PATH = os.path.join(ROOT, "data", "critters.json")

combat = json.load(open(COMBAT_PATH, encoding="utf-8"))
traits = combat["traits"]

# Canonical Pokemon Infinite Fusion 2 Abilities (all 100% live & data-driven in battle_sim.gd!)
IF2_ABILITIES = {
    # Starter & Type Pinch Boosters
    "overgrow": {"name": "Overgrow", "kind": "boost", "type": "Grass", "below": 0.35, "mult": 1.45, "text": "Powers up Grass-type moves when HP is low."},
    "blaze": {"name": "Blaze", "kind": "boost", "type": "Fire", "below": 0.35, "mult": 1.45, "text": "Powers up Fire-type moves when HP is low."},
    "torrent": {"name": "Torrent", "kind": "boost", "type": "Water", "below": 0.35, "mult": 1.45, "text": "Powers up Water-type moves when HP is low."},
    "swarm": {"name": "Swarm", "kind": "boost", "type": "Bug", "below": 0.35, "mult": 1.45, "text": "Powers up Bug-type moves when HP is low."},
    # Weather Setters & Primal Weather
    "drought": {"name": "Drought", "kind": "weather", "weather": "sun", "text": "Turns the sunlight harsh when entering battle."},
    "drizzle": {"name": "Drizzle", "kind": "weather", "weather": "rain", "text": "Summons rain when entering battle."},
    "sand_stream": {"name": "Sand Stream", "kind": "weather", "weather": "sandstorm", "text": "Summons a sandstorm when entering battle."},
    "snow_warning": {"name": "Snow Warning", "kind": "weather", "weather": "snow", "text": "Summons snow when entering battle."},
    "desolate_land": {"name": "Desolate Land", "parts": [
        {"kind": "weather", "weather": "sun"},
        {"kind": "immune", "type": "Water"},
        {"kind": "boost", "type": "Fire", "mult": 1.3},
    ], "text": "Intense sunlight nullifies Water moves and boosts Fire attacks."},
    "primordial_sea": {"name": "Primordial Sea", "parts": [
        {"kind": "weather", "weather": "rain"},
        {"kind": "immune", "type": "Fire"},
        {"kind": "boost", "type": "Water", "mult": 1.3},
    ], "text": "Heavy rain nullifies Fire moves and boosts Water attacks."},
    "delta_stream": {"name": "Delta Stream", "parts": [
        {"kind": "weather", "weather": "storm"},
        {"kind": "dmg_taken_mult", "types": ["Electric", "Ice", "Rock"], "mult": 0.65},
        {"kind": "boost", "type": "Dragon", "mult": 1.25},
    ], "text": "Mysterious winds shield against Ice, Rock, and Electric attacks."},
    "air_lock": {"name": "Air Lock", "parts": [
        {"kind": "weather", "weather": "clear"},
        {"kind": "boost", "type": "Dragon", "mult": 1.2},
    ], "text": "Eliminates weather effects and empowers Dragon attacks."},
    # Weather Beneficiaries
    "chlorophyll": {"name": "Chlorophyll", "kind": "stage_start", "stat": "spd", "amount": 2, "weather": "sun", "text": "Boosts Speed sharply in harsh sunlight."},
    "solar_power": {"name": "Solar Power", "kind": "boost", "weather": "sun", "mult": 1.35, "text": "Boosts offensive power in harsh sunlight."},
    "swift_swim": {"name": "Swift Swim", "kind": "stage_start", "stat": "spd", "amount": 2, "weather": "rain", "text": "Boosts Speed sharply in rain."},
    "rain_dish": {"name": "Rain Dish", "kind": "regen", "every": 4.0, "amount": 4, "weather": "rain", "text": "Gradually regains HP in rain."},
    "sand_veil": {"name": "Sand Veil", "kind": "boost", "mult": 1.0, "dodge_bonus": 0.14, "weather": "sandstorm", "text": "Boosts evasion in a sandstorm."},
    "sand_force": {"name": "Sand Force", "kind": "boost", "weather": "sandstorm", "mult": 1.3, "text": "Boosts Rock, Ground, and Steel power in a sandstorm."},
    "sand_rush": {"name": "Sand Rush", "kind": "stage_start", "stat": "spd", "amount": 2, "weather": "sandstorm", "text": "Boosts Speed sharply in a sandstorm."},
    "slush_rush": {"name": "Slush Rush", "kind": "stage_start", "stat": "spd", "amount": 2, "weather": "snow", "text": "Boosts Speed sharply in snow."},
    "harvest": {"name": "Harvest", "kind": "regen", "every": 4.5, "amount": 5, "text": "Periodically restores HP by harvesting berries."},
    "hydration": {"name": "Hydration", "kind": "status_immune", "statuses": ["burn", "poison", "shock", "sleep"], "text": "Moisture shields the Pokémon from status ailments."},
    # Immunities & Absorbers
    "levitate": {"name": "Levitate", "kind": "immune", "type": "Ground", "text": "Gives full immunity to Ground-type moves."},
    "water_absorb": {"name": "Water Absorb", "kind": "absorb", "type": "Water", "text": "Restores HP if hit by a Water-type move."},
    "storm_drain": {"name": "Storm Drain", "kind": "absorb", "type": "Water", "text": "Draws in Water-type moves to restore HP."},
    "lightning_rod": {"name": "Lightning Rod", "kind": "absorb", "type": "Electric", "text": "Draws in Electric-type moves to restore HP."},
    "volt_absorb": {"name": "Volt Absorb", "kind": "absorb", "type": "Electric", "text": "Restores HP if hit by an Electric-type move."},
    "flash_fire": {"name": "Flash Fire", "kind": "absorb", "type": "Fire", "text": "Absorbs Fire-type moves to restore HP."},
    "sap_sipper": {"name": "Sap Sipper", "kind": "absorb", "type": "Grass", "text": "Absorbs Grass-type moves to restore HP."},
    "soundproof": {"name": "Soundproof", "kind": "dmg_taken_mult", "types": ["Normal", "Fairy"], "mult": 0.7, "text": "Gives strong resistance against sound and shock waves."},
    # Contact & Offensive Powerhouses
    "strong_jaw": {"name": "Strong Jaw", "kind": "boost", "poses": ["jaws"], "mult": 1.35, "text": "Boosts the power of biting moves by 35%."},
    "tough_claws": {"name": "Tough Claws", "kind": "boost", "kinds": ["melee", "dash"], "mult": 1.3, "text": "Boosts the power of contact moves by 30%."},
    "mega_launcher": {"name": "Mega Launcher", "kind": "boost", "kinds": ["projectile", "beam", "pulse"], "mult": 1.35, "text": "Powers up aura, beam, and pulse moves by 35%."},
    "sheer_force": {"name": "Sheer Force", "kind": "boost", "mult": 1.25, "text": "Boosts raw move power by 25%."},
    "mold_breaker": {"name": "Mold Breaker", "kind": "boost", "mult": 1.2, "text": "Strikes through enemy defenses with 20% extra force."},
    "refrigerate": {"name": "Refrigerate", "kind": "boost", "type": "Ice", "mult": 1.3, "text": "Supercharges Ice-type attacks by 30%."},
    "aerilate": {"name": "Aerilate", "kind": "boost", "type": "Flying", "mult": 1.3, "text": "Supercharges Flying-type attacks by 30%."},
    "pixilate": {"name": "Pixilate", "kind": "boost", "type": "Fairy", "mult": 1.3, "text": "Supercharges Fairy-type attacks by 30%."},
    "rock_head": {"name": "Rock Head", "kind": "dmg_taken_mult", "mult": 0.85, "text": "Hardened cranium reduces incoming impact damage."},
    "technician": {"name": "Technician", "kind": "boost", "mult": 1.25, "text": "Powers up swift and tactical moves by 25%."},
    "adaptability": {"name": "Adaptability", "kind": "boost", "mult": 1.3, "text": "Powers up same-type attacks dramatically."},
    "huge_power": {"name": "Huge Power", "kind": "boost", "kinds": ["melee", "dash"], "mult": 1.5, "text": "Greatly boosts the power of physical attacks."},
    "guts": {"name": "Guts", "kind": "status_atk", "mult": 1.45, "text": "Boosts Attack by 45% when afflicted with a status condition."},
    "moxie": {"name": "Moxie", "kind": "on_ko_stage", "stat": "atk", "stages": 1, "text": "Boosts Attack every time this Pokémon knocks out a foe."},
    "speed_boost": {"name": "Speed Boost", "kind": "periodic_stage", "every": 4.5, "stat": "spd", "stages": 1, "text": "Gradually raises Speed throughout battle."},
    # Defensive & Disruption Classics
    "intimidate": {"name": "Intimidate", "kind": "intimidate", "stat": "atk", "amount": -1, "text": "Lowers the Attack of opposing Pokémon on entry."},
    "sturdy": {"name": "Sturdy", "kind": "sturdy", "above": 0.5, "text": "Cannot be knocked out in a single hit from high HP."},
    "thick_fat": {"name": "Thick Fat", "kind": "dmg_taken_mult", "types": ["Fire", "Ice"], "mult": 0.5, "text": "Halves damage taken from Fire- and Ice-type moves."},
    "multiscale": {"name": "Multiscale", "kind": "full_hp_halve", "text": "Halves damage taken when HP is full."},
    "wonder_guard": {"name": "Wonder Guard", "kind": "wonder_guard", "text": "Only super-effective moves can hit this Pokémon."},
    "battle_armor": {"name": "Battle Armor", "kind": "dmg_taken_mult", "mult": 0.82, "text": "Hard armor protects against critical strikes and reduces damage."},
    "shell_armor": {"name": "Shell Armor", "kind": "dmg_taken_mult", "mult": 0.82, "text": "A hard shell blocks critical hits and cushions blows."},
    "solid_rock": {"name": "Solid Rock", "kind": "dmg_taken_mult", "mult": 0.8, "text": "Reduces the power of heavy attacks taken."},
    "suction_cups": {"name": "Suction Cups", "kind": "status_immune", "statuses": ["fear", "root"], "text": "Anchors firmly to the ground, resisting displacement and fear."},
    "weak_armor": {"name": "Weak Armor", "kind": "last_stand", "below": 0.55, "stat": "spd", "amount": 2, "text": "Sheds armor under pressure to sharply raise Speed."},
    "shed_skin": {"name": "Shed Skin", "kind": "status_immune", "statuses": ["poison", "burn", "shock"], "text": "Sheds its skin to shrug off status ailments."},
    "regenerator": {"name": "Regenerator", "kind": "regen", "every": 4.0, "amount": 5, "text": "Steadily restores HP over the course of battle."},
    "clear_body": {"name": "Clear Body", "kind": "status_immune", "statuses": ["fear", "root"], "text": "Prevents other Pokémon from lowering its resolve."},
    "inner_focus": {"name": "Inner Focus", "kind": "status_immune", "statuses": ["fear", "sleep"], "text": "Intense focus prevents flinching and fear."},
    "pressure": {"name": "Pressure", "kind": "intimidate", "stat": "atk", "amount": -1, "text": "Unnerves opposing Pokémon with an intimidating aura."},
    # Contact Status / Thorns
    "rough_skin": {"name": "Rough Skin", "kind": "thorns", "damage": 4, "text": "Inflicts recoil damage on attackers that make contact."},
    "iron_barbs": {"name": "Iron Barbs", "kind": "thorns", "damage": 5, "text": "Inflicts sharp recoil damage on contact attackers."},
    "static": {"name": "Static", "kind": "thorns", "damage": 2, "status": "shock", "chance": 0.35, "text": "Contact with this Pokémon may cause paralysis."},
    "flame_body": {"name": "Flame Body", "kind": "thorns", "damage": 2, "status": "burn", "chance": 0.35, "text": "Contact with this Pokémon may burn the attacker."},
    "poison_point": {"name": "Poison Point", "kind": "thorns", "damage": 2, "status": "poison", "chance": 0.35, "text": "Contact with this Pokémon may poison the attacker."},
    "effect_spore": {"name": "Effect Spore", "kind": "thorns", "damage": 1, "status": "sleep", "chance": 0.3, "text": "Contact may scatter spores that induce sleep."},
    "cursed_body": {"name": "Cursed Body", "kind": "thorns", "damage": 2, "status": "fear", "chance": 0.3, "text": "May rattle and fear attackers that make contact."},
}

added = 0
for tid, tdef in IF2_ABILITIES.items():
    if tid not in traits:
        added += 1
    traits[tid] = tdef

with open(COMBAT_PATH, "w", encoding="utf-8") as f:
    json.dump(combat, f, indent=1, ensure_ascii=False)

# Assign exact canonical Ability + Hidden Ability to all 48 ported Pokemon!
CANONICAL_PORTED = {
    "bulbasaur": ("overgrow", "chlorophyll"),
    "ivysaur": ("overgrow", "chlorophyll"),
    "venusaur": ("overgrow", "chlorophyll"),
    "mega_venusaur": ("thick_fat", "thick_fat"),
    "charmander": ("blaze", "solar_power"),
    "charmeleon": ("blaze", "solar_power"),
    "charizard": ("blaze", "solar_power"),
    "mega_charizard_x": ("tough_claws", "tough_claws"),
    "squirtle": ("torrent", "rain_dish"),
    "wartortle": ("torrent", "rain_dish"),
    "blastoise": ("torrent", "rain_dish"),
    "mega_blastoise": ("mega_launcher", "mega_launcher"),
    "pikachu": ("static", "lightning_rod"),
    "tyrunt": ("strong_jaw", "sturdy"),
    "tyrantrum": ("strong_jaw", "rock_head"),
    "amaura": ("refrigerate", "snow_warning"),
    "aurorus": ("refrigerate", "snow_warning"),
    "cranidos": ("mold_breaker", "sheer_force"),
    "rampardos": ("mold_breaker", "sheer_force"),
    "shieldon": ("sturdy", "soundproof"),
    "bastiodon": ("sturdy", "soundproof"),
    "omanyte": ("swift_swim", "weak_armor"),
    "omastar": ("swift_swim", "shell_armor"),
    "kabuto": ("swift_swim", "battle_armor"),
    "kabutops": ("swift_swim", "weak_armor"),
    "aerodactyl": ("rock_head", "pressure"),
    "mega_aerodactyl": ("tough_claws", "tough_claws"),
    "anorith": ("battle_armor", "swift_swim"),
    "armaldo": ("battle_armor", "swift_swim"),
    "lileep": ("suction_cups", "storm_drain"),
    "cradily": ("suction_cups", "storm_drain"),
    "tropius": ("chlorophyll", "harvest"),
    "lapras": ("water_absorb", "hydration"),
    "larvitar": ("guts", "sand_veil"),
    "pupitar": ("shed_skin", "shed_skin"),
    "tyranitar": ("sand_stream", "pressure"),
    "mega_tyranitar": ("sand_stream", "sand_stream"),
    "gible": ("sand_veil", "rough_skin"),
    "gabite": ("sand_veil", "rough_skin"),
    "garchomp": ("sand_veil", "rough_skin"),
    "mega_garchomp": ("sand_force", "sand_force"),
    "salamence": ("intimidate", "moxie"),
    "groudon": ("drought", "drought"),
    "primal_groudon": ("desolate_land", "desolate_land"),
    "kyogre": ("drizzle", "drizzle"),
    "primal_kyogre": ("primordial_sea", "primordial_sea"),
    "rayquaza": ("air_lock", "air_lock"),
    "mega_rayquaza": ("delta_stream", "delta_stream"),
}

crit_data = json.load(open(CRIT_PATH, encoding="utf-8"))
assigned = 0
for c in crit_data["critters"]:
    cid = c["id"]
    if cid in CANONICAL_PORTED:
        t1, t2 = CANONICAL_PORTED[cid]
        assert t1 in traits and t2 in traits, f"Missing trait {t1}/{t2}"
        c["trait"] = t1
        c["hidden_trait"] = t2
        assigned += 1

with open(CRIT_PATH, "w", encoding="utf-8") as f:
    json.dump(crit_data, f, indent=1, ensure_ascii=False)

print(f"Imported {added} new canonical IF2 abilities (total traits now: {len(traits) - (1 if '_comment' in traits else 0)}). Assigned canonical Ability + Hidden Ability to {assigned}/48 ported Pokemon!")
