"""Import 46 iconic Mesozoic, Fossil, Prehistoric & Classic Pokemon (+ Mega/Primal forms)
from D:\\InfiniteFusion2 into CritterClash/Kindlewild with unique Mesozoic visual twists.

- Preserves all 113 existing original CritterClash creatures untouched.
- Adds iconic Pokemon moves to game/data/combat.json.
- Adds 46 Pokemon species (with if2_id, twist, evolutions, Mega/Primal forms, dex entries) to game/data/critters.json.
- Adds Mega Stones + classic Fossils and updates Pokeball/Potion/Pokedex display names in items.json & capture.json (keeping all IDs identical for save compatibility).
- Seeds wild Mesozoic & classic Pokemon across game/world/encounters.json.
- Extracts crisp 80x80 animation strips (idle/attack/hit/dodge/guard/faint) from D:\\InfiniteFusion2\\Graphics\\Battlers\\spritesheets_autogen\\
  and applies bespoke Mesozoic visual twists (amber crests, volcanic cracks, obsidian fins, primeval moss, frost crystals, Mega energy flares)
  so Mesozoic Pokemon have an unmistakable prehistoric twist.
- Also extracts flagship Pokemon x Pokemon fusion sprites into game/art/fusions/.
"""
import json
import math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
IF2_AUTO = Path(r"D:\InfiniteFusion2\Graphics\Battlers\spritesheets_autogen")
CRITTERS_ART = GAME / "art" / "critters"
FUSIONS_ART = GAME / "art" / "fusions"
CELL = 80


# ------------------------------------------------------------------ 1. Iconic Pokemon Moves
NEW_MOVES = {
    "head_smash": {
        "name": "Head Smash", "kind": "dash", "fx": "slam", "type": "Rock",
        "power": 1.45, "range": 165, "windup": 0.34, "recover": 0.34, "energy": 100,
        "dash_speed": 520, "knockback": 36, "vfx": "quake", "pose": "charge",
    },
    "ancient_power": {
        "name": "Ancient Power", "kind": "projectile", "fx": "rock", "type": "Rock",
        "power": 1.0, "range": 280, "windup": 0.24, "recover": 0.24, "speed": 400,
        "stage": {"stat": "atk", "amount": 1, "who": "self", "chance": 0.25},
        "vfx": "rock", "pose": "rear",
    },
    "draco_meteor": {
        "name": "Draco Meteor", "kind": "nova", "fx": "fireball", "type": "Dragon",
        "power": 1.45, "range": 135, "windup": 0.42, "recover": 0.36, "energy": 100,
        "radius": 135, "knockback": 30, "vfx": "meteor", "pose": "roar",
    },
    "flamethrower": {
        "name": "Flamethrower", "kind": "beam", "fx": "fireball", "type": "Fire",
        "power": 1.3, "range": 320, "windup": 0.34, "recover": 0.3, "energy": 100,
        "status": {"id": "burn", "chance": 0.35}, "vfx": "flame", "pose": "spit",
    },
    "hydro_pump": {
        "name": "Hydro Pump", "kind": "beam", "fx": "jet", "type": "Water",
        "power": 1.35, "range": 320, "windup": 0.34, "recover": 0.32, "energy": 100,
        "knockback": 32, "vfx": "water_jet", "pose": "spit",
    },
    "solar_beam": {
        "name": "Solar Beam", "kind": "beam", "fx": "leaf", "type": "Grass",
        "power": 1.4, "range": 340, "windup": 0.44, "recover": 0.32, "energy": 100,
        "vfx": "leaf", "pose": "rear",
    },
    "thunderbolt": {
        "name": "Thunderbolt", "kind": "bolt", "fx": "bolt", "type": "Electric",
        "power": 1.25, "range": 300, "windup": 0.26, "recover": 0.24, "energy": 100,
        "status": {"id": "shock", "chance": 0.35}, "vfx": "lightning", "pose": "rear",
    },
    "ice_beam": {
        "name": "Ice Beam", "kind": "beam", "fx": "ice", "type": "Ice",
        "power": 1.25, "range": 310, "windup": 0.3, "recover": 0.26, "energy": 100,
        "vfx": "ice", "pose": "spit",
    },
    "earthquake": {
        "name": "Earthquake", "kind": "nova", "fx": "slam", "type": "Ground",
        "power": 1.35, "range": 130, "windup": 0.38, "recover": 0.32, "energy": 100,
        "radius": 140, "knockback": 34, "vfx": "quake", "pose": "stomp",
    },
    "rock_slide": {
        "name": "Rock Slide", "kind": "projectile", "fx": "rock", "type": "Rock",
        "power": 1.1, "range": 260, "windup": 0.26, "recover": 0.24, "speed": 390,
        "vfx": "rock", "pose": "stomp",
    },
    "dragon_ascent": {
        "name": "Dragon Ascent", "kind": "dash", "fx": "gust", "type": "Flying",
        "power": 1.55, "range": 220, "windup": 0.34, "recover": 0.3, "energy": 100,
        "dash_speed": 620, "knockback": 40, "vfx": "wind", "pose": "charge",
    },
    "precipice_blades": {
        "name": "Precipice Blades", "kind": "nova", "fx": "slam", "type": "Ground",
        "power": 1.55, "range": 150, "windup": 0.42, "recover": 0.34, "energy": 100,
        "radius": 155, "knockback": 42, "vfx": "quake", "pose": "stomp",
    },
    "origin_pulse": {
        "name": "Origin Pulse", "kind": "beam", "fx": "jet", "type": "Water",
        "power": 1.5, "range": 350, "windup": 0.38, "recover": 0.32, "energy": 100,
        "knockback": 36, "vfx": "water_jet", "pose": "roar",
    },
    "aqua_jet": {
        "name": "Aqua Jet", "kind": "dash", "fx": "jet", "type": "Water",
        "power": 0.95, "range": 160, "windup": 0.16, "recover": 0.18,
        "dash_speed": 560, "vfx": "water_jet", "pose": "charge",
    },
    "crunch": {
        "name": "Crunch", "kind": "melee", "fx": "claw", "type": "Dark",
        "power": 1.1, "range": 72, "windup": 0.22, "recover": 0.22, "lunge": 0.24, "impact": 0.1,
        "vfx": "fang_fire", "pose": "bite",
    },
    "wing_attack": {
        "name": "Wing Attack", "kind": "dash", "fx": "gust", "type": "Flying",
        "power": 1.0, "range": 160, "windup": 0.2, "recover": 0.2,
        "dash_speed": 520, "vfx": "wind", "pose": "swipe",
    },
    "leaf_blade": {
        "name": "Leaf Blade", "kind": "melee", "fx": "leaf", "type": "Grass",
        "power": 1.1, "range": 74, "windup": 0.2, "recover": 0.2, "lunge": 0.24, "impact": 0.1,
        "vfx": "claw", "pose": "swipe",
    },
}


# ------------------------------------------------------------------ 2. Unified Mesozoic Pokemon Roster
# twist_style: controls visual Mesozoic twist overlay on the IF2 sprite:
#   "amber" (glowing amber crown/veins), "magma" (volcanic cracks/ember glow),
#   "obsidian" (dark volcanic wing/fin edges + gold rune), "moss" (primeval fern/moss accents),
#   "frost" (glacial amber-ice crystals), "coral" (ancient bioluminescent reef runes),
#   "mega_fire", "mega_grass", "mega_water", "mega_rock", "mega_dark", "mega_dragon", "mega_sky",
#   "primal_magma", "primal_sea", "classic" (crisp classic look)
POKEMON_SPECS = [
    # --- Mesozoic Fossil & Dinosaur Pokemon (each with a Mesozoic twist!)
    dict(id="tyrunt", if2_id=425, name="Tyrunt", types=["Rock", "Dragon"], tier=2, atk=4, hp=5, size=0.72,
         sig="ancient_power", trait="tyrant_crown", hidden="stonewill", style="fight", gait="stomp", catch=0.4, xp=65,
         evos=[{"to": "tyrantrum", "method": "level", "value": 32}], learn=[[1, "ancient_power"], [14, "crunch"], [24, "dragon_rend"]],
         cat="Amber-Jaws Tyrant", twist="amber shards fused along its collar and jaw", twist_style="amber",
         dex="A Mesozoic Tyrunt whose rocky jaws are veined with glowing prehistoric amber. Its bite can crack basalt."),
    dict(id="tyrantrum", if2_id=426, name="Tyrantrum", types=["Rock", "Dragon"], tier=6, atk=9, hp=9, size=1.32,
         sig="head_smash", trait="tyrant_crown", hidden="stonewill", style="fight", gait="stomp", catch=0.18, xp=135,
         evos=[], learn=[[1, "ancient_power"], [14, "crunch"], [24, "dragon_rend"], [34, "head_smash"], [44, "draco_meteor"]],
         cat="Amber-Crowned Despot", twist="blazing amber crown spikes and glowing fossil ribs", twist_style="amber",
         dex="King of the Mesozoic Kindle Isles. Ancient resin hardened into a burning amber crown along its skull."),
    dict(id="amaura", if2_id=461, name="Amaura", types=["Rock", "Ice"], tier=2, atk=3, hp=6, size=0.78,
         sig="ice_beam", trait="chill_hide", hidden="overcast", style="keep_away", gait="walk", catch=0.4, xp=65,
         evos=[{"to": "aurorus", "method": "level", "value": 32}], learn=[[1, "ancient_power"], [16, "ice_beam"]],
         cat="Glacial-Amber Tundra", twist="frozen amber veins glowing through its aurora sails", twist_style="frost",
         dex="Raised under Mesozoic glaciers, this Amaura carries golden amber flecks frozen inside its icy crests."),
    dict(id="aurorus", if2_id=462, name="Aurorus", types=["Rock", "Ice"], tier=6, atk=7, hp=12, size=1.35,
         sig="ice_beam", trait="chill_hide", hidden="overcast", style="guard", gait="stomp", catch=0.18, xp=135,
         evos=[], learn=[[1, "ancient_power"], [16, "ice_beam"], [34, "landslide"]],
         cat="Permafrost Sail Titan", twist="crystalline frost-amber sails pulsing with polar light", twist_style="frost",
         dex="Its frost-amber sails paint primeval auroras over the White Shelf and flash-freeze charging predators."),
    dict(id="cranidos", if2_id=305, name="Cranidos", types=["Rock"], tier=2, atk=5, hp=4, size=0.72,
         sig="rock_slide", trait="stonewill", hidden="fearless", style="fight", gait="walk", catch=0.45, xp=62,
         evos=[{"to": "rampardos", "method": "level", "value": 30}], learn=[[1, "ancient_power"], [14, "rock_slide"]],
         cat="Magma-Dome Striker", twist="volcanic ember veins glowing across its skull dome", twist_style="magma",
         dex="Mesozoic Cranidos temper their domed skulls against volcanic basalt until molten cracks glow across their brows."),
    dict(id="rampardos", if2_id=306, name="Rampardos", types=["Rock"], tier=5, atk=10, hp=7, size=1.18,
         sig="head_smash", trait="stonewill", hidden="fearless", style="fight", gait="stomp", catch=0.2, xp=125,
         evos=[], learn=[[1, "ancient_power"], [14, "rock_slide"], [30, "head_smash"], [40, "earthquake"]],
         cat="Cinder-Skull Crusher", twist="glowing magma fissures and obsidian horns on its dome", twist_style="magma",
         dex="One volcanic headbutt from this Mesozoic Rampardos shatters monoliths and leaves scorched craters behind."),
    dict(id="shieldon", if2_id=307, name="Shieldon", types=["Rock", "Steel"], tier=2, atk=3, hp=6, size=0.7,
         sig="ancient_power", trait="bulwark", hidden="thick_scales", style="guard", gait="stomp", catch=0.45, xp=62,
         evos=[{"to": "bastiodon", "method": "level", "value": 30}], learn=[[1, "ancient_power"], [16, "rock_slide"]],
         cat="Basalt-Plate Grazer", twist="carved obsidian-gold trim along its face shield", twist_style="obsidian",
         dex="Its facial armor is reinforced with volcanic obsidian plates mined from ancient craters."),
    dict(id="bastiodon", if2_id=308, name="Bastiodon", types=["Rock", "Steel"], tier=5, atk=5, hp=12, size=1.22,
         sig="landslide", trait="bulwark", hidden="thick_scales", style="guard", gait="stomp", catch=0.2, xp=125,
         evos=[], learn=[[1, "ancient_power"], [16, "rock_slide"], [32, "landslide"], [40, "earthquake"]],
         cat="Monolith Bastion", twist="ancient gilded rune plates across its fortress brow", twist_style="obsidian",
         dex="A herd of Mesozoic Bastiodon locks horns to form an unbreakable basalt wall against apex tyrants."),
    dict(id="omanyte", if2_id=138, name="Omanyte", types=["Rock", "Water"], tier=2, atk=3, hp=5, size=0.62,
         sig="aqua_jet", trait="soak_skin", hidden="thick_scales", style="keep_away", gait="float", catch=0.45, xp=60,
         evos=[{"to": "omastar", "method": "level", "value": 32}], learn=[[1, "ancient_power"], [12, "aqua_jet"]],
         cat="Coral-Spiral Nautilus", twist="bioluminescent reef coral growing along its spiral shell", twist_style="coral",
         dex="This primeval Omanyte carries glowing deep-reef coral fused directly into its ancient shell."),
    dict(id="omastar", if2_id=139, name="Omastar", types=["Rock", "Water"], tier=5, atk=7, hp=8, size=1.02,
         sig="hydro_pump", trait="soak_skin", hidden="thick_scales", style="keep_away", gait="walk", catch=0.2, xp=120,
         evos=[], learn=[[1, "ancient_power"], [12, "aqua_jet"], [32, "hydro_pump"], [40, "ice_beam"]],
         cat="Reef-Spire Ammonite", twist="luminous coral spikes and sea-amber ridges on its shell", twist_style="coral",
         dex="Its spiral shell bristles with glowing prehistoric reef spires that channel pressurized ocean jets."),
    dict(id="kabuto", if2_id=140, name="Kabuto", types=["Rock", "Water"], tier=2, atk=4, hp=4, size=0.62,
         sig="aqua_jet", trait="thick_scales", hidden="undercurrent", style="dodge", gait="walk", catch=0.45, xp=60,
         evos=[{"to": "kabutops", "method": "level", "value": 32}], learn=[[1, "ancient_power"], [12, "aqua_jet"]],
         cat="Amber-Carapace Trilobite", twist="amber-glazed dorsal ridge and emerald glowing eyes", twist_style="amber",
         dex="Thriving untouched in Mesozoic coves, its shell gleams with hardened resin that deflects claws."),
    dict(id="kabutops", if2_id=141, name="Kabutops", types=["Rock", "Water"], tier=5, atk=8, hp=7, size=1.12,
         sig="aqua_jet", trait="undercurrent", hidden="fearless", style="fight", gait="walk", catch=0.2, xp=125,
         evos=[], learn=[[1, "ancient_power"], [12, "aqua_jet"], [26, "rock_slide"], [34, "hydro_pump"]],
         cat="Amber-Scythe Hunter", twist="serrated glowing amber scythe blades and moss-trimmed crest", twist_style="amber",
         dex="A ruthless Mesozoic tide-stalker whose forearm scythes are edged in razor-sharp crystallized amber."),
    dict(id="aerodactyl", if2_id=142, name="Aerodactyl", types=["Rock", "Flying"], tier=5, atk=8, hp=7, size=1.22,
         sig="wing_attack", trait="tailwind", hidden="fearless", style="dodge", gait="fly", catch=0.22, xp=128,
         evos=[], learn=[[1, "ancient_power"], [15, "wing_attack"], [26, "crunch"], [34, "rock_slide"]],
         cat="Obsidian-Wing Terror", twist="volcanic obsidian wing-spurs and amber crest markings", twist_style="obsidian",
         dex="Ruler of the Mesozoic skies. Volcanic ash and obsidian shards have hardened along its jagged wings."),
    dict(id="mega_aerodactyl", if2_id=142, name="Mega Aerodactyl", types=["Rock", "Flying"], tier=7, atk=11, hp=9, size=1.38,
         sig="head_smash", trait="tailwind", hidden="fearless", style="fight", gait="fly", catch=0.0, xp=150,
         form_of="aerodactyl", evos=[], learn=[[1, "wing_attack"], [34, "head_smash"]],
         cat="Primal Sky Tyrant", twist="jagged glowing obsidian-amber stone spikes erupting across its body", twist_style="mega_rock",
         dex="Mega Energy awakens Aerodactyl's true apex Mesozoic form, bristling with volcanic stone blades."),
    dict(id="anorith", if2_id=303, name="Anorith", types=["Rock", "Bug"], tier=2, atk=4, hp=4, size=0.65,
         sig="ancient_power", trait="hive_mind", hidden="undercurrent", style="dodge", gait="float", catch=0.45, xp=60,
         evos=[{"to": "armaldo", "method": "level", "value": 32}], learn=[[1, "ancient_power"], [14, "aqua_jet"]],
         cat="Cambrian Amber-Fin", twist="translucent golden-amber side fins that shimmer underwater", twist_style="amber",
         dex="An ancient sea hunter whose ribbon fins glow with golden Cambrian bioluminescence."),
    dict(id="armaldo", if2_id=304, name="Armaldo", types=["Rock", "Bug"], tier=5, atk=8, hp=8, size=1.18,
         sig="rock_slide", trait="thick_scales", hidden="hive_mind", style="fight", gait="stomp", catch=0.2, xp=125,
         evos=[], learn=[[1, "ancient_power"], [18, "rock_slide"], [32, "earthquake"]],
         cat="Amber-Plated Leviathan", twist="golden fossil-amber armor plates and barbed claws", twist_style="amber",
         dex="Walking ashore from prehistoric seas, its amber-bonded carapace shrugs off giant theropod bites."),
    dict(id="lileep", if2_id=301, name="Lileep", types=["Rock", "Grass"], tier=2, atk=3, hp=6, size=0.68,
         sig="leaf_blade", trait="deep_roots", hidden="regrowth", style="guard", gait="walk", catch=0.45, xp=60,
         evos=[{"to": "cradily", "method": "level", "value": 32}], learn=[[1, "ancient_power"], [14, "leaf_blade"]],
         cat="Fern-Bloom Sea Lily", twist="glowing prehistoric fern petals and mossy base", twist_style="moss",
         dex="Rooted along mossy Mesozoic reefs, its glowing fern tendrils lure passing prey."),
    dict(id="cradily", if2_id=302, name="Cradily", types=["Rock", "Grass"], tier=5, atk=6, hp=10, size=1.15,
         sig="solar_beam", trait="deep_roots", hidden="regrowth", style="guard", gait="stomp", catch=0.2, xp=122,
         evos=[], learn=[[1, "ancient_power"], [16, "leaf_blade"], [34, "solar_beam"]],
         cat="Primeval Bloom Anchor", twist="luminous jungle-fern crown and moss-wrapped stone neck", twist_style="moss",
         dex="Its crown blooms with glowing primeval flora that drinks sunlight to unleash searing Solar Beams."),
    dict(id="tropius", if2_id=556, name="Tropius", types=["Grass", "Flying"], tier=4, atk=6, hp=9, size=1.3,
         sig="solar_beam", trait="wildgrowth", hidden="tailwind", style="balanced", gait="fly", catch=0.28, xp=110,
         evos=[], learn=[[1, "leaf_blade"], [16, "wing_attack"], [30, "solar_beam"], [38, "earthquake"]],
         cat="Sun-Cycad Sauropod", twist="ancient golden cycad fronds and glowing amber fruit clusters", twist_style="moss",
         dex="A towering Mesozoic sauropod crowned with giant cycad wings and sweet amber-gold jungle fruit."),
    dict(id="lapras", if2_id=131, name="Lapras", types=["Water", "Ice"], tier=5, atk=6, hp=11, size=1.25,
         sig="ice_beam", trait="soak_skin", hidden="chill_hide", style="guard", gait="float", catch=0.22, xp=125,
         evos=[], learn=[[1, "aqua_jet"], [18, "ice_beam"], [32, "hydro_pump"]],
         cat="Abyssal-Rune Plesiosaur", twist="carved glowing aqua-amber ocean runes across its heavy shell", twist_style="coral",
         dex="Ancient island navigators revered this Mesozoic plesiosaur whose shell bears luminous sea-runes."),

    # --- Prehistoric Pseudo-Legendaries & Titans (+ Megas/Primals)
    dict(id="larvitar", if2_id=246, name="Larvitar", types=["Rock", "Ground"], tier=2, atk=4, hp=5, size=0.65,
         sig="rock_slide", trait="dust_bringer", hidden="stonewill", style="fight", gait="stomp", catch=0.35, xp=65,
         evos=[{"to": "pupitar", "method": "level", "value": 24}], learn=[[1, "ancient_power"], [14, "rock_slide"]],
         cat="Cinder-Soil Hatchling", twist="glowing volcanic fissure markings on its chest scale", twist_style="magma",
         dex="Devours volcanic basalt beneath Ashcradle until molten energy glows along its carapace."),
    dict(id="pupitar", if2_id=247, name="Pupitar", types=["Rock", "Ground"], tier=4, atk=6, hp=7, size=0.85,
         sig="rock_slide", trait="thick_scales", hidden="dust_bringer", style="guard", gait="hop", catch=0.22, xp=95,
         evos=[{"to": "tyranitar", "method": "level", "value": 42}], learn=[[1, "ancient_power"], [18, "rock_slide"], [28, "crunch"]],
         cat="Volcanic Chrysalis", twist="obsidian-rimmed shell venting golden volcanic sparks", twist_style="magma",
         dex="Pressurized magma vents inside its obsidian shell let it rocket through Mesozoic canyons."),
    dict(id="tyranitar", if2_id=248, name="Tyranitar", types=["Rock", "Dark"], tier=6, atk=9, hp=10, size=1.32,
         sig="earthquake", trait="dust_bringer", hidden="unnerve", style="fight", gait="stomp", catch=0.14, xp=145,
         evos=[], learn=[[1, "rock_slide"], [24, "crunch"], [38, "earthquake"], [46, "head_smash"]],
         cat="Cretaceous Apex Kaiju", twist="molten obsidian dorsal spines and amber chest plates", twist_style="magma",
         dex="A walking cataclysm of the Mesozoic badlands whose crimson-veined armor shrugs off volcanic blasts."),
    dict(id="mega_tyranitar", if2_id=248, name="Mega Tyranitar", types=["Rock", "Dark"], tier=7, atk=11, hp=12, size=1.45,
         sig="earthquake", trait="dust_bringer", hidden="unnerve", style="fight", gait="stomp", catch=0.0, xp=165,
         form_of="tyranitar", evos=[], learn=[[1, "crunch"], [38, "earthquake"], [46, "head_smash"]],
         cat="Cataclysm Sovereign", twist="blazing crimson magma core and colossal jagged crown horns", twist_style="mega_dark",
         dex="Mega Energy splits Tyranitar's volcanic carapace wide open, venting raw tectonic fury."),
    dict(id="gible", if2_id=297, name="Gible", types=["Dragon", "Ground"], tier=2, atk=4, hp=5, size=0.65,
         sig="dragon_rend", trait="dust_bringer", hidden="fearless", style="fight", gait="walk", catch=0.35, xp=65,
         evos=[{"to": "gabite", "method": "level", "value": 24}], learn=[[1, "dragon_rend"], [14, "crunch"]],
         cat="Rift-Tooth Landshark", twist="amber-edged dorsal fin and prehistoric sandstone stripes", twist_style="amber",
         dex="Nests in steaming geothermal burrows of the prehistoric badlands, snapping at anything that moves."),
    dict(id="gabite", if2_id=298, name="Gabite", types=["Dragon", "Ground"], tier=4, atk=7, hp=7, size=0.95,
         sig="dragon_rend", trait="dust_bringer", hidden="fearless", style="fight", gait="walk", catch=0.22, xp=95,
         evos=[{"to": "garchomp", "method": "level", "value": 42}], learn=[[1, "dragon_rend"], [18, "crunch"], [28, "earthquake"]],
         cat="Amber-Fin Stalker", twist="razor amber wing-fins that gleam in desert dust storms", twist_style="amber",
         dex="Hoards glowing fossil amber inside deep canyon dens and slices prey with crystal-edged fins."),
    dict(id="garchomp", if2_id=299, name="Garchomp", types=["Dragon", "Ground"], tier=6, atk=10, hp=9, size=1.3,
         sig="draco_meteor", trait="dust_bringer", hidden="fearless", style="fight", gait="walk", catch=0.14, xp=145,
         evos=[], learn=[[1, "dragon_rend"], [24, "crunch"], [36, "earthquake"], [46, "draco_meteor"]],
         cat="Mach-Rift Apex Dragon", twist="glowing golden-amber rift edges along its scythe fins", twist_style="amber",
         dex="Skims Mesozoic dunes at supersonic speeds, its amber-forged scythes carving shockwaves through rock."),
    dict(id="mega_garchomp", if2_id=299, name="Mega Garchomp", types=["Dragon", "Ground"], tier=7, atk=12, hp=10, size=1.42,
         sig="draco_meteor", trait="dust_bringer", hidden="fearless", style="fight", gait="stomp", catch=0.0, xp=165,
         form_of="garchomp", evos=[], learn=[[1, "dragon_rend"], [36, "earthquake"], [46, "draco_meteor"]],
         cat="Crimson Scythe Tyrant", twist="molten crimson energy scythes and blazing jagged jaw crest", twist_style="mega_dragon",
         dex="Excess Mega power melts its forearm fins into massive crimson battle-scythes that cleave mountains."),
    dict(id="salamence", if2_id=336, name="Salamence", types=["Dragon", "Flying"], tier=6, atk=9, hp=9, size=1.3,
         sig="draco_meteor", trait="unnerve", hidden="tailwind", style="fight", gait="fly", catch=0.14, xp=145,
         evos=[], learn=[[1, "dragon_rend"], [22, "wing_attack"], [34, "flamethrower"], [46, "draco_meteor"]],
         cat="Primeval Crescent Wyrm", twist="ancient crescent-plumed crimson wings and obsidian scales", twist_style="obsidian",
         dex="An ancestral Mesozoic Salamence whose sweeping crescent wings echo the ancient Roaring Moon legend."),

    # --- Ancient Primordial Legendaries (+ Primal/Mega)
    dict(id="groudon", if2_id=341, name="Groudon", types=["Ground"], tier=7, atk=10, hp=14, size=1.45,
         sig="precipice_blades", trait="kiln_heart", hidden="stonewill", style="fight", gait="stomp", catch=0.08, xp=165,
         legendary=True, evos=[], learn=[[1, "earthquake"], [35, "flamethrower"], [50, "precipice_blades"]],
         cat="Continent Titan", twist="molten primeval magma fissures glowing between its plates", twist_style="magma",
         dex="The slumbering continent shaper awakened by the Mesozoic caldera's magma tides."),
    dict(id="primal_groudon", if2_id=341, name="Primal Groudon", types=["Ground", "Fire"], tier=7, atk=12, hp=16, size=1.55,
         sig="precipice_blades", trait="kiln_heart", hidden="blaze_heart", style="fight", gait="stomp", catch=0.0, xp=185,
         legendary=True, form_of="groudon", evos=[], learn=[[1, "earthquake"], [45, "precipice_blades"]],
         cat="Omega Magma Sovereign", twist="blazing golden magma veins and obsidian armor plates", twist_style="primal_magma",
         dex="Reverted to its primeval age of fire, its obsidian plates burn like the dawn of the earth."),
    dict(id="kyogre", if2_id=340, name="Kyogre", types=["Water"], tier=7, atk=10, hp=14, size=1.45,
         sig="origin_pulse", trait="tide_bringer", hidden="soak_skin", style="keep_away", gait="float", catch=0.08, xp=165,
         legendary=True, evos=[], learn=[[1, "hydro_pump"], [35, "ice_beam"], [50, "origin_pulse"]],
         cat="Sea Basin Leviathan", twist="luminous ancient sea-runes tracing its colossal fins", twist_style="coral",
         dex="Sovereign of the primordial ocean trenches who raised the ancient seas around the Kindle Isles."),
    dict(id="primal_kyogre", if2_id=340, name="Primal Kyogre", types=["Water"], tier=7, atk=12, hp=16, size=1.55,
         sig="origin_pulse", trait="tide_bringer", hidden="undercurrent", style="keep_away", gait="float", catch=0.0, xp=185,
         legendary=True, form_of="kyogre", evos=[], learn=[[1, "hydro_pump"], [45, "origin_pulse"]],
         cat="Alpha Abyss Sovereign", twist="radiant translucent sapphire energy fins and glowing alpha runes", twist_style="primal_sea",
         dex="Overflowing with primordial ocean energy, its body shimmers like living abyssal starlight."),
    dict(id="rayquaza", if2_id=342, name="Rayquaza", types=["Dragon", "Flying"], tier=7, atk=11, hp=14, size=1.48,
         sig="dragon_ascent", trait="sky_sovereign", hidden="tailwind", style="fight", gait="fly", catch=0.08, xp=175,
         legendary=True, evos=[], learn=[[1, "dragon_rend"], [35, "draco_meteor"], [50, "dragon_ascent"]],
         cat="Ozone Sky Sovereign", twist="golden meteor-etched rings glowing along its emerald coils", twist_style="amber",
         dex="Having watched over the skies since the Cretaceous asteroid, it descends only when titans clash."),
    dict(id="mega_rayquaza", if2_id=342, name="Mega Rayquaza", types=["Dragon", "Flying"], tier=7, atk=13, hp=16, size=1.55,
         sig="dragon_ascent", trait="sky_sovereign", hidden="tailwind", style="fight", gait="fly", catch=0.0, xp=195,
         legendary=True, form_of="rayquaza", evos=[], learn=[[1, "draco_meteor"], [50, "dragon_ascent"]],
         cat="Delta Meteor Sovereign", twist="blazing golden-emerald delta ribbons and incandescent meteor jaw", twist_style="mega_sky",
         dex="Fueled by swallowed meteorites, its delta filaments part storm clouds across the entire archipelago."),

    # --- Classic Fan-Favorite Pokemon (+ Mega Evolutions!)
    dict(id="pikachu", if2_id=25, name="Pikachu", types=["Electric"], tier=3, atk=6, hp=5, size=0.65,
         sig="thunderbolt", trait="static_fur", hidden="tailwind", style="dodge", gait="hop", catch=0.45, xp=82,
         evos=[], learn=[[1, "coil_snap"], [12, "thunder_lance"], [22, "thunderbolt"]],
         cat="Mouse Pokemon", twist="crackling golden cheek sparks", twist_style="classic",
         dex="An iconic electric partner whose lightning cheeks spark even brighter near storm-struck conifers."),
    dict(id="bulbasaur", if2_id=1, name="Bulbasaur", types=["Grass", "Poison"], tier=1, atk=3, hp=4, size=0.62,
         sig="leaf_blade", trait="wildgrowth", hidden="deep_roots", style="balanced", gait="walk", catch=0.45, xp=48,
         evos=[{"to": "ivysaur", "method": "level", "value": 16}], learn=[[1, "seed_spit"], [10, "leaf_blade"]],
         cat="Seed Pokemon", twist="prehistoric cycad-tinted bulb", twist_style="classic",
         dex="The prehistoric bulb on its back thrives explosively in the warm Mesozoic sunlight of Fernhollow."),
    dict(id="ivysaur", if2_id=2, name="Ivysaur", types=["Grass", "Poison"], tier=3, atk=5, hp=6, size=0.82,
         sig="leaf_blade", trait="wildgrowth", hidden="deep_roots", style="balanced", gait="walk", catch=0.3, xp=85,
         evos=[{"to": "venusaur", "method": "level", "value": 32}], learn=[[1, "seed_spit"], [10, "leaf_blade"], [22, "leaf_storm"]],
         cat="Seed Pokemon", twist="swelling jungle bud", twist_style="classic",
         dex="When its prehistoric bud swells with sweet nectar, it is nearly ready to bloom into a giant Venusaur."),
    dict(id="venusaur", if2_id=3, name="Venusaur", types=["Grass", "Poison"], tier=6, atk=8, hp=10, size=1.25,
         sig="solar_beam", trait="wildgrowth", hidden="deep_roots", style="guard", gait="stomp", catch=0.18, xp=135,
         evos=[], learn=[[1, "leaf_blade"], [22, "leaf_storm"], [32, "solar_beam"], [40, "earthquake"]],
         cat="Seed Pokemon", twist="colossal Mesozoic fern flower", twist_style="classic",
         dex="Its massive palm-like flower drinks primeval sunlight and turns the surrounding earth into lush jungle."),
    dict(id="mega_venusaur", if2_id=3, name="Mega Venusaur", types=["Grass", "Poison"], tier=7, atk=10, hp=12, size=1.38,
         sig="solar_beam", trait="thick_scales", hidden="deep_roots", style="guard", gait="stomp", catch=0.0, xp=160,
         form_of="venusaur", evos=[], learn=[[1, "leaf_storm"], [32, "solar_beam"]],
         cat="Mega Bloom Titan", twist="radiant emerald-pink mega bloom crown and thick vine armor", twist_style="mega_grass",
         dex="Mega Evolution awakens an ancient canopy flower so thick it shrugs off fire and ice alike."),
    dict(id="charmander", if2_id=4, name="Charmander", types=["Fire"], tier=1, atk=4, hp=4, size=0.62,
         sig="ember_bite", trait="fire_within", hidden="blaze_heart", style="fight", gait="walk", catch=0.45, xp=48,
         evos=[{"to": "charmeleon", "method": "level", "value": 16}], learn=[[1, "ember_shot"], [10, "ember_bite"]],
         cat="Lizard Pokemon", twist="bright volcanic tail flame", twist_style="classic",
         dex="The flame on its tail burns fiercely in the volcanic air of the Kindle Isles."),
    dict(id="charmeleon", if2_id=5, name="Charmeleon", types=["Fire"], tier=3, atk=6, hp=5, size=0.85,
         sig="ember_bite", trait="fire_within", hidden="blaze_heart", style="fight", gait="walk", catch=0.3, xp=85,
         evos=[{"to": "charizard", "method": "level", "value": 36}], learn=[[1, "ember_shot"], [10, "ember_bite"], [24, "flame_rush"]],
         cat="Flame Pokemon", twist="searing crimson claw heat", twist_style="classic",
         dex="Eager for fierce duels against prehistoric predators, its tail burns bluish-white when excited."),
    dict(id="charizard", if2_id=6, name="Charizard", types=["Fire", "Flying"], tier=6, atk=9, hp=9, size=1.26,
         sig="flamethrower", trait="fire_within", hidden="blaze_heart", style="fight", gait="fly", catch=0.18, xp=135,
         evos=[], learn=[[1, "ember_bite"], [20, "wing_attack"], [34, "flamethrower"], [42, "dragon_rend"]],
         cat="Flame Pokemon", twist="soaring volcanic flame wings", twist_style="classic",
         dex="Soars above volcanic calderas seeking worthy rivals. Its breath can melt ancient fossil boulders."),
    dict(id="mega_charizard_x", if2_id=6, name="Mega Charizard X", types=["Fire", "Dragon"], tier=7, atk=12, hp=10, size=1.36,
         sig="flamethrower", trait="blaze_heart", hidden="tyrant_crown", style="fight", gait="fly", catch=0.0, xp=165,
         form_of="charizard", evos=[], learn=[[1, "dragon_rend"], [34, "flamethrower"], [42, "draco_meteor"]],
         cat="Blue-Flame Dragon", twist="jet-black obsidian scales and searing azure-blue mouth flames", twist_style="mega_fire",
         dex="Transformed by Charizardite X, its scales turn volcanic black and its blue flames burn hotter than lava."),
    dict(id="squirtle", if2_id=7, name="Squirtle", types=["Water"], tier=1, atk=3, hp=4, size=0.62,
         sig="aqua_jet", trait="soak_skin", hidden="undercurrent", style="balanced", gait="walk", catch=0.45, xp=48,
         evos=[{"to": "wartortle", "method": "level", "value": 16}], learn=[[1, "aqua_lance"], [10, "aqua_jet"]],
         cat="Tiny Turtle Pokemon", twist="streamlined wave shell", twist_style="classic",
         dex="Rides the warm prehistoric currents between islands and blasts foes with pinpoint water jets."),
    dict(id="wartortle", if2_id=8, name="Wartortle", types=["Water"], tier=3, atk=5, hp=6, size=0.82,
         sig="aqua_jet", trait="soak_skin", hidden="undercurrent", style="balanced", gait="walk", catch=0.3, xp=85,
         evos=[{"to": "blastoise", "method": "level", "value": 36}], learn=[[1, "aqua_lance"], [10, "aqua_jet"], [22, "riptide"]],
         cat="Turtle Pokemon", twist="feathered wave tail", twist_style="classic",
         dex="Its furry wave-shaped tail is prized across the islands as a symbol of endurance and longevity."),
    dict(id="blastoise", if2_id=9, name="Blastoise", types=["Water"], tier=6, atk=8, hp=10, size=1.24,
         sig="hydro_pump", trait="soak_skin", hidden="bulwark", style="guard", gait="stomp", catch=0.18, xp=135,
         evos=[], learn=[[1, "aqua_jet"], [22, "riptide"], [34, "hydro_pump"], [42, "ice_beam"]],
         cat="Shellfish Pokemon", twist="pressurized twin hydro cannons", twist_style="classic",
         dex="Anchors its heavy feet into the earth before blasting Hydro Pumps strong enough to punch through stone."),
    dict(id="mega_blastoise", if2_id=9, name="Mega Blastoise", types=["Water"], tier=7, atk=11, hp=11, size=1.36,
         sig="hydro_pump", trait="bulwark", hidden="soak_skin", style="keep_away", gait="stomp", catch=0.0, xp=160,
         form_of="blastoise", evos=[], learn=[[1, "riptide"], [34, "hydro_pump"]],
         cat="Siege Cannon Titan", twist="massive central sapphire siege cannon and armored arm turrets", twist_style="mega_water",
         dex="Its twin shells fuse into a colossal main hydro cannon capable of shattering obsidian fortifications."),
]


# ------------------------------------------------------------------ 3. Sprite extraction + Mesozoic Twist pass
def extract_if2_cell(head_id: int, body_id: int) -> Image.Image:
    sheet_path = IF2_AUTO / f"{head_id}.png"
    im = Image.open(sheet_path).convert("RGBA")
    col = body_id % 10
    row = body_id // 10
    cell = im.crop((col * 96, row * 96, (col + 1) * 96, (row + 1) * 96))
    return cell


def fit_to_80(img: Image.Image) -> Image.Image:
    """Trim transparent margin, scale cleanly with nearest-neighbor to fit 72x72 inside 80x80 anchored at feet."""
    bbox = img.getbbox()
    if not bbox:
        return Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    crop = img.crop(bbox)
    cw, ch = crop.size
    max_dim = 68
    scale = min(max_dim / max(1, cw), max_dim / max(1, ch))
    nw = max(8, int(round(cw * scale)))
    nh = max(8, int(round(ch * scale)))
    # Keep pixel sharpness via NEAREST
    resized = crop.resize((nw, nh), Image.NEAREST)
    canvas = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    ox = (CELL - nw) // 2
    oy = CELL - nh - 4
    canvas.paste(resized, (ox, oy), resized)
    return canvas


def rgb_to_hsv_arr(arr: np.ndarray):
    r, g, b = arr[..., 0], arr[..., 1], arr[..., 2]
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    df = mx - mn
    h = np.zeros_like(mx)
    mask = df > 1e-5
    rm = mask & (mx == r)
    gm = mask & (mx == g)
    bm = mask & (mx == b)
    h[rm] = ((g[rm] - b[rm]) / df[rm]) % 6.0
    h[gm] = ((b[gm] - r[gm]) / df[gm]) + 2.0
    h[bm] = ((r[bm] - g[bm]) / df[bm]) + 4.0
    h = (h / 6.0) % 1.0
    s = np.where(mx > 1e-5, df / np.maximum(mx, 1e-5), 0.0)
    return h, s, mx


def hsv_to_rgb_arr(h, s, v):
    i = np.floor(h * 6.0).astype(np.int32) % 6
    f = h * 6.0 - np.floor(h * 6.0)
    p = v * (1.0 - s)
    q = v * (1.0 - f * s)
    t = v * (1.0 - (1.0 - f) * s)
    out = np.zeros(h.shape + (3,), dtype=np.float32)
    for k, (a, b, c) in enumerate([(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)]):
        m = (i == k)
        out[m, 0] = a[m]
        out[m, 1] = b[m]
        out[m, 2] = c[m]
    return out


def apply_mesozoic_twist(img: Image.Image, style: str, seed_int: int) -> Image.Image:
    """Applies a crisp pixel-art Mesozoic regional twist or Mega/Primal transformation!"""
    if style == "classic":
        return img
    arr = np.array(img, dtype=np.float32)
    alpha = arr[..., 3]
    opaque = alpha > 128
    if not opaque.any():
        return img
    rgb = arr[..., :3] / 255.0
    h, s, v = rgb_to_hsv_arr(rgb)
    ys, xs = np.where(opaque)
    y0, y1 = int(ys.min()), int(ys.max())
    x0, x1 = int(xs.min()), int(xs.max())
    midx = (x0 + x1) // 2
    midy = (y0 + y1) // 2

    # 1. Palette shift for distinct Mesozoic regional look or Mega/Primal form
    colored = opaque & (s > 0.16) & (v > 0.18)
    if style == "amber":
        # Richer prehistoric warmth + golden amber highlight shift on brightest accents
        hi = opaque & (v > 0.62) & (s > 0.2)
        h[hi] = (h[hi] * 0.45 + 0.10 * 0.55) % 1.0
        s[hi] = np.clip(s[hi] * 1.18, 0, 1)
    elif style == "magma":
        # Deeper basalt body, glowing ember-orange veins on highlights
        dark = opaque & (v < 0.45) & (v > 0.14)
        v[dark] *= 0.86
        hi = opaque & (v > 0.58) & (s > 0.22)
        h[hi] = 0.055
        s[hi] = np.clip(s[hi] * 1.25, 0, 1)
        v[hi] = np.clip(v[hi] * 1.12, 0, 1)
    elif style == "obsidian":
        # Darker volcanic obsidian scales with warm gold rim highlights
        v[colored] *= 0.82
        s[colored] *= 0.85
        hi = opaque & (v > 0.55)
        h[hi] = 0.11
        s[hi] = 0.72
        v[hi] = np.clip(v[hi] * 1.18, 0, 1)
    elif style == "moss":
        # Lush emerald-cycad tone shift + golden pollen highlight
        h[colored] = (h[colored] * 0.65 + 0.30 * 0.35) % 1.0
        s[colored] = np.clip(s[colored] * 1.12, 0, 1)
    elif style == "frost":
        # Crystalline glacial cyan-white + warm amber crystal flecks
        h[colored] = (h[colored] * 0.65 + 0.54 * 0.35) % 1.0
        v[colored] = np.clip(v[colored] * 1.06, 0, 1)
    elif style == "coral":
        # Deep sea teal/cobalt with luminous bioluminescent cyan-gold highlights
        hi = opaque & (v > 0.62)
        h[hi] = 0.48
        s[hi] = np.clip(s[hi] * 1.25, 0, 1)
    elif style == "mega_fire":
        # Mega Charizard X: sleek obsidian-charcoal scales, slate belly, electric azure-blue flames & wing membranes!
        orange_scales = opaque & (h < 0.14) & (s > 0.35) & (v > 0.20)
        # Keep tail flame (far left side of flipped sprite) + brightest flame sparks neon blue; turn body scales charcoal!
        xs_grid = np.arange(CELL)[None, :]
        tail_zone = xs_grid < (x0 + int((x1 - x0) * 0.36))
        blue_flame = orange_scales & tail_zone & (v > 0.55)
        body_scales = orange_scales & (~blue_flame)
        v[body_scales] = np.clip(v[body_scales] * 0.36, 0.12, 0.34)
        s[body_scales] *= 0.25
        h[body_scales] = 0.60
        h[blue_flame] = 0.55
        s[blue_flame] = 0.95
        v[blue_flame] = np.clip(v[blue_flame] * 1.15, 0, 1)
        # Wing teal/cyan -> vivid electric blue
        wings = opaque & (h > 0.40) & (h < 0.62) & (s > 0.25)
        h[wings] = 0.57
        s[wings] = 0.90
        v[wings] = np.clip(v[wings] * 1.12, 0, 1)
    elif style == "mega_grass":
        s[colored] = np.clip(s[colored] * 1.22, 0, 1)
        v[colored] = np.clip(v[colored] * 1.08, 0, 1)
    elif style == "mega_water":
        h[colored] = (h[colored] * 0.75 + 0.58 * 0.25) % 1.0
        s[colored] = np.clip(s[colored] * 1.25, 0, 1)
    elif style == "mega_rock":
        v[colored] *= 0.85
        hi = opaque & (v > 0.52)
        h[hi] = 0.08
        s[hi] = 0.85
        v[hi] = np.clip(v[hi] * 1.18, 0, 1)
    elif style == "mega_dark":
        # Mega Tyranitar: deep obsidian-emerald armor + glowing crimson belly plates (no hard box!)
        belly = opaque & (h > 0.42) & (h < 0.72) & (s > 0.18)
        v[colored & (~belly)] *= 0.78
        h[belly] = 0.98
        s[belly] = 0.92
        v[belly] = np.clip(v[belly] * 1.25, 0, 1)
    elif style == "mega_dragon":
        # Mega Garchomp: deep midnight navy body + blazing crimson belly/scythe accents
        warm = opaque & ((h < 0.14) | (h > 0.90)) & (s > 0.25)
        h[warm] = 0.97
        s[warm] = 0.94
        v[warm] = np.clip(v[warm] * 1.15, 0, 1)
        cool = opaque & (h >= 0.45) & (h <= 0.75) & (s > 0.20)
        v[cool] *= 0.80
        s[cool] = np.clip(s[cool] * 1.15, 0, 1)
    elif style == "mega_sky":
        # Golden emerald radiance
        hi = opaque & (v > 0.52)
        h[hi] = 0.13
        s[hi] = 0.92
        v[hi] = np.clip(v[hi] * 1.22, 0, 1)
    elif style == "primal_magma":
        # Deep volcanic black plates + blazing molten gold/orange channels!
        v[colored] *= 0.62
        veins = opaque & (v < 0.26) & (v > 0.08)
        h[veins] = 0.09
        s[veins] = 0.98
        v[veins] = 0.98
    elif style == "primal_sea":
        # Luminous sapphire + glowing cyan-white alpha lines!
        h[colored] = 0.58
        s[colored] = np.clip(s[colored] * 1.2, 0, 1)
        veins = opaque & (v > 0.6)
        h[veins] = 0.52
        s[veins] = 0.65
        v[veins] = 1.0

    new_rgb = np.clip(hsv_to_rgb_arr(h, s, v) * 255.0, 0, 255)
    arr[..., :3] = np.where(opaque[..., None], new_rgb, arr[..., :3])
    out = Image.fromarray(arr.astype(np.uint8), "RGBA")
    draw = ImageDraw.Draw(out)

    # 2. Pixel-crisp Mesozoic Twist signature accessories anchored directly to actual opaque pixels!
    top_band = opaque[y0:min(CELL, y0 + 8), :]
    top_xs = np.where(top_band.any(axis=0))[0]
    crest_x = int(top_xs.mean()) if len(top_xs) > 0 else midx
    # Find the exact top opaque pixel at crest_x so crystals never float in empty space!
    col_ys = np.where(opaque[:, crest_x])[0]
    crest_y = int(col_ys[0]) if len(col_ys) > 0 else y0 + 4

    # Find an interior body point that is guaranteed opaque for embedded gems/runes
    body_xs = np.where(opaque[midy, :])[0]
    body_x = int(body_xs.mean()) if len(body_xs) > 0 else midx

    def crystal_spike(cx, cy, dx, dy, length, c_out, c_mid, c_hi):
        for step in range(length):
            px = int(round(cx + dx * step))
            py = int(round(cy + dy * step))
            w = max(1, (length - step) // 2)
            for ox in range(-w, w + 1):
                tx, ty = px + ox, py
                if 0 <= tx < CELL and 0 <= ty < CELL:
                    if abs(ox) == w and w > 0:
                        out.putpixel((tx, ty), c_out)
                    elif step >= length - 2:
                        out.putpixel((tx, ty), c_hi)
                    else:
                        out.putpixel((tx, ty), c_mid)

    def gem_dot(cx, cy, c_out, c_mid, c_hi):
        if not (0 <= cx < CELL and 0 <= cy < CELL and opaque[cy, cx]):
            return
        for ox in range(-2, 3):
            for oy in range(-2, 3):
                if abs(ox) + abs(oy) <= 2 and 0 <= cx + ox < CELL and 0 <= cy + oy < CELL:
                    col = c_out if abs(ox) + abs(oy) == 2 else (c_hi if ox <= 0 and oy <= 0 else c_mid)
                    out.putpixel((cx + ox, cy + oy), col)

    if style == "amber":
        crystal_spike(crest_x - 2, crest_y + 1, -0.35, -1.0, 5, (92, 42, 10, 255), (242, 162, 32, 255), (255, 236, 130, 255))
        crystal_spike(crest_x + 2, crest_y + 1, 0.35, -1.0, 4, (92, 42, 10, 255), (242, 162, 32, 255), (255, 236, 130, 255))
        gem_dot(body_x, midy, (92, 42, 10, 255), (245, 168, 36, 255), (255, 245, 170, 255))
    elif style == "magma":
        gem_dot(crest_x, min(CELL - 1, crest_y + 4), (70, 16, 10, 255), (245, 92, 24, 255), (255, 224, 96, 255))
        gem_dot(body_x, midy + 2, (70, 16, 10, 255), (245, 92, 24, 255), (255, 224, 96, 255))
    elif style == "obsidian":
        crystal_spike(crest_x - 3, crest_y + 1, -0.45, -1.0, 5, (22, 18, 28, 255), (68, 56, 84, 255), (246, 198, 72, 255))
        crystal_spike(crest_x + 3, crest_y + 1, 0.45, -1.0, 5, (22, 18, 28, 255), (68, 56, 84, 255), (246, 198, 72, 255))
    elif style == "frost":
        crystal_spike(crest_x - 2, crest_y + 1, -0.35, -1.0, 5, (28, 78, 122, 255), (120, 224, 255, 255), (255, 240, 150, 255))
        gem_dot(body_x, midy, (28, 78, 122, 255), (255, 210, 90, 255), (255, 250, 210, 255))
    elif style == "moss":
        crystal_spike(crest_x - 2, crest_y + 1, -0.5, -0.9, 5, (22, 68, 28, 255), (82, 186, 72, 255), (248, 224, 92, 255))
        gem_dot(body_x, midy - 2, (34, 72, 28, 255), (248, 192, 54, 255), (255, 246, 180, 255))
    elif style == "coral":
        crystal_spike(crest_x - 2, crest_y + 1, -0.4, -1.0, 4, (18, 74, 92, 255), (64, 228, 214, 255), (210, 255, 248, 255))
        gem_dot(body_x, midy + 2, (18, 66, 98, 255), (80, 232, 240, 255), (235, 255, 255, 255))
    elif style.startswith("mega_") or style.startswith("primal_"):
        c_map = {
            "mega_fire": ((16, 48, 118, 255), (64, 186, 255, 255), (225, 250, 255, 255)),
            "mega_grass": ((24, 88, 42, 255), (96, 228, 118, 255), (255, 160, 210, 255)),
            "mega_water": ((18, 54, 126, 255), (72, 176, 255, 255), (225, 248, 255, 255)),
            "mega_rock": ((58, 34, 24, 255), (242, 146, 42, 255), (255, 236, 140, 255)),
            "mega_dark": ((76, 12, 28, 255), (236, 48, 76, 255), (255, 200, 120, 255)),
            "mega_dragon": ((76, 12, 34, 255), (244, 58, 92, 255), (255, 224, 112, 255)),
            "mega_sky": ((20, 96, 54, 255), (250, 204, 52, 255), (255, 252, 196, 255)),
            "primal_magma": ((72, 18, 10, 255), (255, 132, 24, 255), (255, 248, 156, 255)),
            "primal_sea": ((14, 48, 128, 255), (74, 224, 255, 255), (236, 255, 255, 255)),
        }
        c_out, c_mid, c_hi = c_map[style]
        crystal_spike(crest_x - 3, crest_y + 1, -0.45, -1.0, 5, c_out, c_mid, c_hi)
        crystal_spike(crest_x + 3, crest_y + 1, 0.45, -1.0, 5, c_out, c_mid, c_hi)
        gem_dot(body_x, midy, c_out, c_mid, c_hi)
        # Subtle sparkle motes around silhouette
        for sx, sy in [(max(2, x0 - 2), y0 + 10), (min(CELL - 3, x1 + 2), y0 + 12)]:
            out.putpixel((sx, sy), c_hi)
            out.putpixel((sx - 1, sy), c_mid)
            out.putpixel((sx + 1, sy), c_mid)
            out.putpixel((sx, sy - 1), c_mid)
            out.putpixel((sx, sy + 1), c_mid)

    return out


def make_squash_frame(base: Image.Image, sx: float, sy: float, dx: int = 0, dy: int = 0, rot: float = 0.0) -> Image.Image:
    bbox = base.getbbox()
    if not bbox:
        return base.copy()
    crop = base.crop(bbox)
    nw = max(4, int(round(crop.width * sx)))
    nh = max(4, int(round(crop.height * sy)))
    r = crop.resize((nw, nh), Image.NEAREST)
    if abs(rot) > 0.5:
        r = r.rotate(rot, resample=Image.NEAREST, expand=True)
    out = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    foot_y = bbox[3]
    cx = (bbox[0] + bbox[2]) // 2
    ox = cx - r.width // 2 + dx
    oy = foot_y - r.height + dy
    out.paste(r, (ox, oy), r)
    return out


def write_sprite_strips(cid: str, base80: Image.Image) -> None:
    CRITTERS_ART.mkdir(parents=True, exist_ok=True)
    # 1. Idle (2 frames: standing + breathing squash)
    f0 = base80
    f1 = make_squash_frame(base80, 1.04, 0.96, 0, 0)
    idle = Image.new("RGBA", (CELL * 2, CELL), (0, 0, 0, 0))
    idle.paste(f0, (0, 0))
    idle.paste(f1, (CELL, 0))
    idle.save(CRITTERS_ART / f"{cid}_idle.png")

    # 2. Attack (3 frames: windup crouch back, forward strike lunge, follow-through)
    a0 = make_squash_frame(base80, 0.94, 1.06, -4, 0, 6.0)
    a1 = make_squash_frame(base80, 1.12, 0.92, 6, -2, -8.0)
    a2 = make_squash_frame(base80, 1.03, 0.98, 2, 0, -2.0)
    atk = Image.new("RGBA", (CELL * 3, CELL), (0, 0, 0, 0))
    atk.paste(a0, (0, 0))
    atk.paste(a1, (CELL, 0))
    atk.paste(a2, (CELL * 2, 0))
    atk.save(CRITTERS_ART / f"{cid}_attack.png")

    # 3. Hit / Dodge / Guard / Faint (single-frame strips)
    make_squash_frame(base80, 1.10, 0.88, -5, 0, 12.0).save(CRITTERS_ART / f"{cid}_hit.png")
    make_squash_frame(base80, 0.92, 0.88, -6, 2, 10.0).save(CRITTERS_ART / f"{cid}_dodge.png")
    make_squash_frame(base80, 1.08, 0.90, -2, 1, 0.0).save(CRITTERS_ART / f"{cid}_guard.png")
    make_squash_frame(base80, 1.12, 0.72, 0, 4, 24.0).save(CRITTERS_ART / f"{cid}_faint.png")


def build_flagship_fusions(id_map: dict):
    """Extract crisp pre-made Infinite Fusion 2 sprites for flagship Pokemon x Pokemon pairs."""
    FUSIONS_ART.mkdir(parents=True, exist_ok=True)
    pairs = [
        ("tyrantrum", "charizard"), ("charizard", "tyrantrum"),
        ("tyrantrum", "tyranitar"), ("tyranitar", "tyrantrum"),
        ("tyrantrum", "rayquaza"), ("rayquaza", "tyrantrum"),
        ("tyrantrum", "garchomp"), ("garchomp", "tyrantrum"),
        ("tyrantrum", "aurorus"), ("aurorus", "tyrantrum"),
        ("aerodactyl", "charizard"), ("charizard", "aerodactyl"),
        ("aerodactyl", "kabutops"), ("kabutops", "aerodactyl"),
        ("tyranitar", "garchomp"), ("garchomp", "tyranitar"),
        ("groudon", "tyranitar"), ("tyranitar", "groudon"),
        ("kyogre", "lapras"), ("lapras", "kyogre"),
        ("pikachu", "tyrantrum"), ("tyrantrum", "pikachu"),
        ("pikachu", "charizard"), ("charizard", "pikachu"),
        ("venusaur", "tropius"), ("tropius", "venusaur"),
        ("blastoise", "bastiodon"), ("bastiodon", "blastoise"),
        ("rampardos", "tyrantrum"), ("armaldo", "kabutops"),
        ("cradily", "venusaur"), ("omastar", "blastoise"),
    ]
    made = 0
    for hid, bid in pairs:
        hi = id_map.get(hid)
        bi = id_map.get(bid)
        if not hi or not bi:
            continue
        cell = extract_if2_cell(hi, bi)
        if cell.getbbox() is None:
            continue
        cell = cell.transpose(Image.FLIP_LEFT_RIGHT)
        b80 = fit_to_80(cell)
        # Write 2-frame idle strip so it breathes smoothly in battle!
        idle = Image.new("RGBA", (CELL * 2, CELL), (0, 0, 0, 0))
        idle.paste(b80, (0, 0))
        idle.paste(make_squash_frame(b80, 1.04, 0.96), (CELL, 0))
        idle.save(FUSIONS_ART / f"{hid}.{bid}_idle.png")
        made += 1
    print(f"Extracted {made} flagship Infinite Fusion 2 sprites into game/art/fusions/")


def main():
    # 1. Update combat.json with iconic Pokemon moves
    cm_path = GAME / "data" / "combat.json"
    cm = json.load(open(cm_path, encoding="utf-8"))
    added_m = 0
    for mid, mdef in NEW_MOVES.items():
        if mid not in cm["moves"]:
            cm["moves"][mid] = mdef
            added_m += 1
    json.dump(cm, open(cm_path, "w", encoding="utf-8"), indent=1)
    print(f"combat.json: added {added_m} Pokemon moves (total {len(cm['moves'])})")

    # 2. Update critters.json + generate sprites with Mesozoic twists
    cr_path = GAME / "data" / "critters.json"
    cr = json.load(open(cr_path, encoding="utf-8"))
    by_id = {c["id"]: i for i, c in enumerate(cr["critters"])}
    id_map = {}
    added_c = 0
    for spec in POKEMON_SPECS:
        cid = spec["id"]
        id_map[cid] = spec["if2_id"]
        entry = {
            "id": cid,
            "if2_id": spec["if2_id"],
            "name": spec["name"],
            "type": spec["types"][0],
            "types": spec["types"],
            "tier": spec["tier"],
            "atk": spec["atk"],
            "hp": spec["hp"],
            "signature": spec["sig"],
            "trait": spec["trait"],
            "hidden_trait": spec["hidden"],
            "text": "",
            "abilities": [],
            "look": f"chibi pixel art {spec['name']} Pokemon with a Mesozoic prehistoric twist: {spec['twist']}",
            "catch_rate": spec["catch"],
            "xp_yield": spec["xp"],
            "learnset": spec["learn"],
            "shiny_palette": {"hue": 0.45, "sat": 1.0, "val": 1.0},
            "style": spec["style"],
            "size": spec["size"],
            "gait": spec["gait"],
            "category": spec["cat"],
            "dex": spec["dex"],
            "twist": spec["twist"],
            "pokemon": True,
        }
        if spec.get("evos"):
            entry["evolutions"] = spec["evos"]
        if spec.get("legendary"):
            entry["legendary"] = True
        if spec.get("form_of"):
            entry["form_of"] = spec["form_of"]
        if cid in by_id:
            cr["critters"][by_id[cid]] = entry
        else:
            cr["critters"].append(entry)
            by_id[cid] = len(cr["critters"]) - 1
            added_c += 1

        # Extract from D:\InfiniteFusion2 & apply Mesozoic twist!
        raw = extract_if2_cell(spec["if2_id"], spec["if2_id"])
        # Flip to face right (CritterClash sprites face right by default; IF2 battlers face left!)
        raw = raw.transpose(Image.FLIP_LEFT_RIGHT)
        base80 = fit_to_80(raw)
        twisted = apply_mesozoic_twist(base80, spec["twist_style"], spec["if2_id"])
        write_sprite_strips(cid, twisted)

    json.dump(cr, open(cr_path, "w", encoding="utf-8"), indent=1)
    print(f"critters.json: added/updated {len(POKEMON_SPECS)} Pokemon ({added_c} new, total {len(cr['critters'])})")

    # 3. Extract flagship IF2 fusion sprites (flipped right to match CritterClash facing!)
    build_flagship_fusions(id_map)

    # 4. Update items.json & capture.json: Mega Stones, classic Fossils, and Pokemon terminology
    it_path = GAME / "data" / "items.json"
    it = json.load(open(it_path, encoding="utf-8"))
    renames = {
        "tether_charm": ("Poke Ball", "A classic Poke Ball for catching wild Pokemon and critters."),
        "keen_charm": ("Great Ball", "A high-performance Ball with a higher catch rate than a Poke Ball."),
        "gilded_charm": ("Ultra Ball", "An ultra-performance Ball with a much higher catch rate."),
        "bramble_charm": ("Nest Ball", "Works especially well on Rooted or Grass-type Pokemon."),
        "hush_charm": ("Dream Ball", "Works especially well on sleeping Pokemon."),
        "swift_charm": ("Quick Ball", "Works best when thrown in the first 10 seconds of battle."),
        "lure_charm": ("Dusk Ball", "Works especially well at night and inside caverns."),
        "crown_charm": ("Fossil Ball", "A rare amber-trimmed Ball crafted for Mesozoic giants."),
        "sovereign_charm": ("Master Ball", "The ultimate Ball that catches any wild Pokemon without fail."),
        "berry_tonic": ("Potion", "Restores 20 HP. In battle: Use Item heals your weakest Pokemon."),
        "super_tonic": ("Super Potion", "Restores 60 HP."),
        "max_tonic": ("Max Potion", "Fully restores HP."),
        "revive_seed": ("Revive", "Revives a fainted Pokemon with half its HP."),
        "max_revive": ("Max Revive", "Revives a fainted Pokemon with full HP."),
        "critterdex": ("Pokedex", "Records every Pokemon, critter, and fusion you see and catch."),
    }
    for k, (nm, txt) in renames.items():
        if k in it:
            it[k]["name"] = nm
            it[k]["text"] = txt

    mega_and_fossil_items = {
        "charizardite_x": {"name": "Charizardite X", "kind": "hold", "price": 4500, "badges": 3,
                           "text": "Mega Stone: held by Charizard to Mega Evolve into Mega Charizard X [M] in battle.",
                           "mega": {"for": "charizard", "form": "mega_charizard_x"}},
        "venusaurite": {"name": "Venusaurite", "kind": "hold", "price": 4500, "badges": 3,
                        "text": "Mega Stone: held by Venusaur to Mega Evolve into Mega Venusaur [M] in battle.",
                        "mega": {"for": "venusaur", "form": "mega_venusaur"}},
        "blastoisinite": {"name": "Blastoisinite", "kind": "hold", "price": 4500, "badges": 3,
                          "text": "Mega Stone: held by Blastoise to Mega Evolve into Mega Blastoise [M] in battle.",
                          "mega": {"for": "blastoise", "form": "mega_blastoise"}},
        "aerodactylite": {"name": "Aerodactylite", "kind": "hold", "price": 4500, "badges": 3,
                          "text": "Mega Stone: held by Aerodactyl to Mega Evolve into Mega Aerodactyl [M] in battle.",
                          "mega": {"for": "aerodactyl", "form": "mega_aerodactyl"}},
        "tyranitarite": {"name": "Tyranitarite", "kind": "hold", "price": 5000, "badges": 4,
                         "text": "Mega Stone: held by Tyranitar to Mega Evolve into Mega Tyranitar [M] in battle.",
                         "mega": {"for": "tyranitar", "form": "mega_tyranitar"}},
        "garchompite": {"name": "Garchompite", "kind": "hold", "price": 5000, "badges": 4,
                        "text": "Mega Stone: held by Garchomp to Mega Evolve into Mega Garchomp [M] in battle.",
                        "mega": {"for": "garchomp", "form": "mega_garchomp"}},
        "red_orb": {"name": "Red Orb", "kind": "hold", "price": 0,
                    "text": "Primal Orb: held by Groudon to trigger Primal Reversion [M] in battle.",
                    "mega": {"for": "groudon", "form": "primal_groudon"}},
        "blue_orb": {"name": "Blue Orb", "kind": "hold", "price": 0,
                     "text": "Primal Orb: held by Kyogre to trigger Primal Reversion [M] in battle.",
                     "mega": {"for": "kyogre", "form": "primal_kyogre"}},
        "meteor_jade": {"name": "Meteor Jade", "kind": "hold", "price": 0,
                        "text": "Ancient meteorite: held by Rayquaza to Mega Evolve into Mega Rayquaza [M] in battle.",
                        "mega": {"for": "rayquaza", "form": "mega_rayquaza"}},
        "jaw_fossil": {"name": "Jaw Fossil", "kind": "fossil", "price": 2500, "badges": 2,
                       "text": "An amber-veined fossil jaw. Revives into a Mesozoic Tyrunt at the lab.",
                       "revives": "tyrunt", "level": 18},
        "sail_fossil": {"name": "Sail Fossil", "kind": "fossil", "price": 2500, "badges": 2,
                        "text": "A frost-amber fossil sail. Revives into a Mesozoic Amaura at the lab.",
                        "revives": "amaura", "level": 18},
        "old_amber": {"name": "Old Amber", "kind": "fossil", "price": 3200, "badges": 3,
                      "text": "Prehistoric amber holding ancient DNA. Revives into a Mesozoic Aerodactyl.",
                      "revives": "aerodactyl", "level": 25},
        "dome_fossil": {"name": "Dome Fossil", "kind": "fossil", "price": 2200, "badges": 1,
                        "text": "An amber-glazed ancient shell. Revives into a Mesozoic Kabuto.",
                        "revives": "kabuto", "level": 15},
        "helix_fossil": {"name": "Helix Fossil", "kind": "fossil", "price": 2200, "badges": 1,
                         "text": "A coral-crusted spiral shell. Revives into a Mesozoic Omanyte.",
                         "revives": "omanyte", "level": 15},
        "skull_fossil": {"name": "Skull Fossil", "kind": "fossil", "price": 2500, "badges": 2,
                         "text": "A magma-veined stone skull. Revives into a Mesozoic Cranidos.",
                         "revives": "cranidos", "level": 18},
        "armor_fossil": {"name": "Armor Fossil", "kind": "fossil", "price": 2500, "badges": 2,
                         "text": "A basalt-plated shield skull. Revives into a Mesozoic Shieldon.",
                         "revives": "shieldon", "level": 18},
    }
    for k, v in mega_and_fossil_items.items():
        it[k] = v
    json.dump(it, open(it_path, "w", encoding="utf-8"), indent=1)
    print("items.json updated with Mega Stones, Fossils & Pokemon names.")

    cap_path = GAME / "data" / "capture.json"
    cap = json.load(open(cap_path, encoding="utf-8"))
    for k, (nm, _) in renames.items():
        if k in cap.get("charms", {}):
            cap["charms"][k]["name"] = nm
    json.dump(cap, open(cap_path, "w", encoding="utf-8"), indent=1)
    print("capture.json updated with Poke Ball names.")

    # 5. Seed Mesozoic & Classic Pokemon into world/encounters.json (idempotent)
    enc_path = GAME / "world" / "encounters.json"
    enc = json.load(open(enc_path, encoding="utf-8"))
    additions = {
        "route1": {"grass": [
            {"id": "pikachu", "lv": [4, 6], "w": 12, "time": "any"},
            {"id": "bulbasaur", "lv": [4, 6], "w": 8, "time": "day"},
            {"id": "charmander", "lv": [4, 6], "w": 8, "time": "day"},
            {"id": "squirtle", "lv": [4, 6], "w": 8, "time": "any"},
            {"id": "tyrunt", "lv": [5, 7], "w": 10, "time": "any"},
        ]},
        "route2": {"grass": [
            {"id": "cranidos", "lv": [10, 14], "w": 14, "time": "any"},
            {"id": "larvitar", "lv": [11, 14], "w": 12, "time": "any"},
            {"id": "charmander", "lv": [10, 13], "w": 10, "time": "day"},
            {"id": "tyrunt", "lv": [11, 15], "w": 10, "time": "any"},
        ]},
        "route3": {"grass": [
            {"id": "cranidos", "lv": [14, 18], "w": 14, "time": "any"},
            {"id": "aerodactyl", "lv": [18, 22], "w": 8, "time": "day"},
            {"id": "charmeleon", "lv": [16, 19], "w": 8, "time": "any"},
        ]},
        "route4": {"grass": [
            {"id": "anorith", "lv": [18, 22], "w": 14, "time": "any"},
            {"id": "lileep", "lv": [18, 22], "w": 14, "time": "any"},
            {"id": "kabuto", "lv": [18, 22], "w": 12, "time": "any"},
            {"id": "ivysaur", "lv": [18, 22], "w": 8, "time": "day"},
        ]},
        "route5": {"grass": [
            {"id": "tropius", "lv": [24, 28], "w": 14, "time": "day"},
            {"id": "pikachu", "lv": [22, 26], "w": 12, "time": "any"},
            {"id": "aerodactyl", "lv": [25, 29], "w": 10, "time": "day"},
        ]},
        "route7": {"grass": [
            {"id": "gible", "lv": [26, 30], "w": 16, "time": "any"},
            {"id": "shieldon", "lv": [26, 30], "w": 14, "time": "any"},
            {"id": "tyrunt", "lv": [26, 30], "w": 14, "time": "any"},
            {"id": "pupitar", "lv": [28, 32], "w": 10, "time": "any"},
        ]},
        "route8": {"grass": [
            {"id": "gabite", "lv": [32, 36], "w": 12, "time": "any"},
            {"id": "tyrantrum", "lv": [34, 38], "w": 8, "time": "day"},
            {"id": "bastiodon", "lv": [33, 37], "w": 10, "time": "any"},
            {"id": "rampardos", "lv": [33, 37], "w": 10, "time": "any"},
        ]},
        "route9": {"grass": [
            {"id": "amaura", "lv": [34, 38], "w": 16, "time": "any"},
            {"id": "lapras", "lv": [36, 40], "w": 10, "time": "any"},
        ]},
        "glacier": {"grass": [
            {"id": "amaura", "lv": [36, 40], "w": 16, "time": "any"},
            {"id": "aurorus", "lv": [40, 44], "w": 10, "time": "any"},
            {"id": "lapras", "lv": [38, 42], "w": 10, "time": "any"},
        ]},
        "basalt_caverns": {"grass": [
            {"id": "tyranitar", "lv": [46, 52], "w": 8, "time": "any"},
            {"id": "garchomp", "lv": [46, 52], "w": 8, "time": "any"},
            {"id": "salamence", "lv": [46, 52], "w": 8, "time": "any"},
            {"id": "charizard", "lv": [45, 50], "w": 8, "time": "any"},
            {"id": "venusaur", "lv": [45, 50], "w": 8, "time": "any"},
            {"id": "blastoise", "lv": [45, 50], "w": 8, "time": "any"},
        ]},
        "hearthmoor": {"water": [
            {"id": "omanyte", "lv": [8, 12], "w": 18, "rod": 1, "time": "any"},
            {"id": "kabuto", "lv": [8, 12], "w": 18, "rod": 1, "time": "any"},
            {"id": "squirtle", "lv": [8, 12], "w": 14, "rod": 1, "time": "any"},
            {"id": "lapras", "lv": [24, 30], "w": 12, "rod": 2, "time": "any"},
        ]},
    }
    added_enc = 0
    for rkey, buckets in additions.items():
        if rkey not in enc:
            continue
        for bname, rows in buckets.items():
            lst = enc[rkey].setdefault(bname, [])
            existing_ids = {r["id"] for r in lst}
            for row in rows:
                if row["id"] not in existing_ids:
                    lst.append(row)
                    added_enc += 1
    json.dump(enc, open(enc_path, "w", encoding="utf-8"), indent=1)
    print(f"encounters.json: added {added_enc} Mesozoic/classic Pokemon encounter entries.")


if __name__ == "__main__":
    main()
