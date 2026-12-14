"""Grows the move list toward a full-size RPG (Diamond-scale, 400+ moves), all with original names.

Adds new moves to game/data/combat.json "moves" (existing moves are never changed), then gives every species a
level-up learnset of 10-16 moves, builds the TM ("Tech Disc") list and the tutor list in game/data/movelearn.json.

Run: python -I tools/data/make_moves.py    (safe to re-run: it rebuilds the same result from the tables below)
Backups of the files it touches go to tools/raw/*_before_moves.json the first time.
"""
import json
import random
import re
import shutil
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
G = ROOT / "game" / "data"
RAW = ROOT / "tools" / "raw"

# (name, kind, power, energy, status, pose). power: plain attacks 0.7-1.4; energy moves (fire when the bar fills) 1.6-3.0.
# Names are original. Kinds: projectile, bolt, pulse, melee, dash, nova, spray.
NEW = {
 "Fire": [
  ("Kindle Jab", "melee", 0.8, 0, None, "punch"), ("Soot Spit", "projectile", 0.8, 0, None, "spit"), ("Cinder Flick", "projectile", 0.9, 0, ("burn", 0.2), "flick"),
  ("Hearth Bite", "melee", 1.0, 0, ("burn", 0.2), "bite"), ("Flare Dart", "bolt", 1.1, 0, None, "rear"), ("Brand Swipe", "melee", 1.2, 0, None, "swipe"),
  ("Coal Burst", "pulse", 1.1, 0, ("burn", 0.3), "cast"), ("Blaze Tackle", "dash", 1.3, 0, None, "charge"), ("Scorch Line", "projectile", 1.3, 0, None, "spit"),
  ("Pyre Stomp", "melee", 1.4, 0, None, "stomp"),
  ("Wildfire Ring", "nova", 1.8, 1, ("burn", 0.5), "roar"), ("Forge Breath", "spray", 2.0, 1, ("burn", 0.4), "spit"), ("Kiln Charge", "dash", 2.2, 1, None, "charge"),
  ("Sunflare Burst", "pulse", 2.4, 1, None, "cast"), ("Ember Tempest", "spray", 2.6, 1, ("burn", 0.6), "roar"), ("Caldera Crash", "dash", 3.0, 1, None, "dive"),
 ],
 "Water": [
  ("Drizzle Pop", "projectile", 0.8, 0, None, "spit"), ("Brine Nip", "melee", 0.8, 0, None, "bite"), ("Ripple Shot", "projectile", 0.9, 0, None, "spit"),
  ("Undertow Grab", "melee", 1.0, 0, ("root", 0.2), "swipe"), ("Spout Lance", "bolt", 1.1, 0, None, "rear"), ("Current Rush", "dash", 1.2, 0, None, "charge"),
  ("Tidepool Burst", "pulse", 1.1, 0, None, "cast"), ("Surge Fin", "melee", 1.3, 0, None, "swipe"), ("Geyser Jet", "projectile", 1.3, 0, None, "spit"),
  ("Deepwater Slam", "melee", 1.4, 0, None, "stomp"),
  ("Whirlpool Ring", "nova", 1.8, 1, ("root", 0.4), "spin"), ("Torrent Volley", "spray", 2.0, 1, None, "spit"), ("Rogue Wave Rush", "dash", 2.2, 1, None, "charge"),
  ("Abyss Pulse", "pulse", 2.4, 1, ("daze", 0.3), "cast"), ("Monsoon Lash", "spray", 2.6, 1, None, "roar"), ("Tsunami Crash", "dash", 3.0, 1, None, "dive"),
 ],
 "Grass": [
  ("Sprig Flick", "projectile", 0.8, 0, None, "flick"), ("Bark Bump", "melee", 0.8, 0, None, "stomp"), ("Thistle Dart", "projectile", 0.9, 0, ("poison", 0.2), "spit"),
  ("Vine Snare", "melee", 1.0, 0, ("root", 0.3), "swipe"), ("Pollen Lance", "bolt", 1.1, 0, None, "cast"), ("Bramble Rush", "dash", 1.2, 0, None, "charge"),
  ("Sap Burst", "pulse", 1.1, 0, ("root", 0.2), "cast"), ("Leafblade Arc", "melee", 1.3, 0, None, "swipe"), ("Seedshot Line", "projectile", 1.3, 0, None, "spit"),
  ("Timber Slam", "melee", 1.4, 0, None, "stomp"),
  ("Overgrowth Ring", "nova", 1.8, 1, ("root", 0.5), "roar"), ("Petal Squall", "spray", 2.0, 1, None, "flap"), ("Thicket Charge", "dash", 2.2, 1, None, "charge"),
  ("Chlorophyll Beam", "pulse", 2.4, 1, None, "cast"), ("Canopy Barrage", "spray", 2.6, 1, None, "spit"), ("Old Growth Crash", "dash", 3.0, 1, None, "dive"),
 ],
 "Electric": [
  ("Spark Tap", "melee", 0.8, 0, ("shock", 0.2), "punch"), ("Zap Pellet", "projectile", 0.8, 0, None, "spit"), ("Static Prick", "bolt", 0.9, 0, ("shock", 0.2), "rear"),
  ("Volt Nibble", "melee", 1.0, 0, ("shock", 0.2), "bite"), ("Arc Dart", "bolt", 1.1, 0, None, "rear"), ("Charge Rush", "dash", 1.2, 0, None, "charge"),
  ("Coil Burst", "pulse", 1.1, 0, ("shock", 0.3), "cast"), ("Circuit Claw", "melee", 1.3, 0, None, "swipe"), ("Rail Shot", "projectile", 1.3, 0, None, "spit"),
  ("Dynamo Stomp", "melee", 1.4, 0, None, "stomp"),
  ("Tesla Ring", "nova", 1.8, 1, ("shock", 0.5), "puff"), ("Ion Storm", "spray", 2.0, 1, ("shock", 0.3), "roar"), ("Overload Charge", "dash", 2.2, 1, None, "charge"),
  ("Plasma Pulse", "pulse", 2.4, 1, None, "cast"), ("Skybreaker Bolt", "bolt", 2.6, 1, ("shock", 0.4), "rear"), ("Gigawatt Crash", "dash", 3.0, 1, None, "dive"),
 ],
 "Rock": [
  ("Pebble Toss", "projectile", 0.8, 0, None, "flick"), ("Shale Bump", "melee", 0.8, 0, None, "stomp"), ("Grit Shot", "projectile", 0.9, 0, None, "spit"),
  ("Flint Chop", "melee", 1.0, 0, None, "swipe"), ("Quarry Dart", "bolt", 1.1, 0, None, "rear"), ("Rubble Rush", "dash", 1.2, 0, None, "charge"),
  ("Geode Burst", "pulse", 1.1, 0, ("daze", 0.2), "cast"), ("Crag Hammer", "melee", 1.3, 0, None, "stomp"), ("Slate Volley", "projectile", 1.3, 0, None, "spit"),
  ("Monolith Drop", "melee", 1.4, 0, ("daze", 0.2), "stomp"),
  ("Rockfall Ring", "nova", 1.8, 1, ("daze", 0.4), "stomp"), ("Shrapnel Storm", "spray", 2.0, 1, None, "roar"), ("Avalanche Charge", "dash", 2.2, 1, None, "charge"),
  ("Strata Pulse", "pulse", 2.4, 1, None, "cast"), ("Meteorite Hail", "spray", 2.6, 1, None, "rear"), ("Bedrock Crash", "dash", 3.0, 1, None, "dive"),
 ],
 "Psychic": [
  ("Thought Poke", "projectile", 0.8, 0, None, "cast"), ("Mind Nudge", "melee", 0.8, 0, ("daze", 0.2), "punch"), ("Psi Pellet", "projectile", 0.9, 0, None, "cast"),
  ("Focus Lance", "bolt", 1.0, 0, None, "cast"), ("Echo Thought", "pulse", 1.1, 0, ("daze", 0.2), "cast"), ("Kinetic Rush", "dash", 1.2, 0, None, "charge"),
  ("Aura Burst", "pulse", 1.1, 0, None, "cast"), ("Prism Palm", "melee", 1.3, 0, None, "punch"), ("Insight Beam", "bolt", 1.3, 0, None, "cast"),
  ("Gravity Press", "melee", 1.4, 0, ("root", 0.2), "stomp"),
  ("Hypnotic Ring", "nova", 1.8, 1, ("sleep", 0.4), "cast"), ("Mindstorm Shards", "spray", 2.0, 1, None, "cast"), ("Teleport Strike", "dash", 2.2, 1, None, "dive"),
  ("Cosmic Pulse", "pulse", 2.4, 1, ("daze", 0.3), "cast"), ("Astral Barrage", "spray", 2.6, 1, None, "cast"), ("Singularity Crash", "dash", 3.0, 1, None, "dive"),
 ],
 "Ghost": [
  ("Chill Touch", "melee", 0.8, 0, ("fear", 0.2), "swipe"), ("Wisp Pellet", "projectile", 0.8, 0, None, "spit"), ("Haunt Dart", "bolt", 0.9, 0, None, "cast"),
  ("Grave Grasp", "melee", 1.0, 0, ("root", 0.2), "swipe"), ("Phantom Lance", "bolt", 1.1, 0, None, "cast"), ("Specter Rush", "dash", 1.2, 0, None, "charge"),
  ("Shroud Burst", "pulse", 1.1, 0, ("fear", 0.3), "cast"), ("Soulclaw", "melee", 1.3, 0, None, "swipe"), ("Poltergeist Toss", "projectile", 1.3, 0, None, "flick"),
  ("Tombstone Drop", "melee", 1.4, 0, None, "stomp"),
  ("Wailing Ring", "nova", 1.8, 1, ("fear", 0.5), "roar"), ("Ectoplasm Storm", "spray", 2.0, 1, None, "spit"), ("Nightwalk Charge", "dash", 2.2, 1, None, "charge"),
  ("Requiem Pulse", "pulse", 2.4, 1, ("sleep", 0.3), "cast"), ("Banshee Barrage", "spray", 2.6, 1, ("fear", 0.4), "roar"), ("Underworld Crash", "dash", 3.0, 1, None, "dive"),
 ],
 "Dragon": [
  ("Scale Flick", "projectile", 0.8, 0, None, "flick"), ("Drake Nip", "melee", 0.8, 0, None, "bite"), ("Wyrm Spark", "projectile", 0.9, 0, None, "spit"),
  ("Talon Rake", "melee", 1.0, 0, None, "swipe"), ("Drakefire Dart", "bolt", 1.1, 0, None, "rear"), ("Wyvern Rush", "dash", 1.2, 0, None, "charge"),
  ("Draconic Burst", "pulse", 1.1, 0, None, "cast"), ("Fang of Ages", "melee", 1.3, 0, None, "bite"), ("Comet Scale", "projectile", 1.3, 0, None, "spit"),
  ("Tailquake", "melee", 1.4, 0, ("daze", 0.2), "spin"),
  ("Hoard Ring", "nova", 1.8, 1, None, "roar"), ("Wyrmstorm", "spray", 2.0, 1, None, "roar"), ("Sky Tyrant Charge", "dash", 2.2, 1, None, "charge"),
  ("Elder Roar Pulse", "pulse", 2.4, 1, ("fear", 0.3), "roar"), ("Dragonglass Barrage", "spray", 2.6, 1, None, "spit"), ("Apex Descent", "dash", 3.0, 1, None, "dive"),
 ],
 "Normal": [
  ("Paw Pat", "melee", 0.8, 0, None, "punch"), ("Pebble Flick", "projectile", 0.8, 0, None, "flick"), ("Body Bump", "melee", 0.9, 0, None, "charge"),
  ("Quick Nip", "melee", 1.0, 0, None, "bite"), ("Pounce", "dash", 1.1, 0, None, "charge"), ("Hoof Kick", "melee", 1.2, 0, None, "stomp"),
  ("Shout Burst", "pulse", 1.1, 0, ("daze", 0.2), "roar"), ("Wild Swipe", "melee", 1.3, 0, None, "swipe"), ("Stone Throw", "projectile", 1.3, 0, None, "flick"),
  ("Heavy Hug", "melee", 1.4, 0, ("root", 0.2), "stomp"),
  ("Uproar Ring", "nova", 1.8, 1, ("daze", 0.4), "roar"), ("Frenzy Flurry", "spray", 2.0, 1, None, "swipe"), ("Full Gallop", "dash", 2.2, 1, None, "charge"),
  ("Bellow Blast", "pulse", 2.4, 1, ("fear", 0.3), "roar"), ("Hyper Volley", "spray", 2.6, 1, None, "spit"), ("Last Stand Crash", "dash", 3.0, 1, None, "dive"),
 ],
 "Bug": [
  ("Larva Nip", "melee", 0.8, 0, None, "bite"), ("Silk Shot", "projectile", 0.8, 0, ("root", 0.2), "spit"), ("Stinger Dart", "bolt", 0.9, 0, ("poison", 0.2), "rear"),
  ("Pincer Snip", "melee", 1.0, 0, None, "bite"), ("Hive Dart", "projectile", 1.1, 0, None, "spit"), ("Beetle Rush", "dash", 1.2, 0, None, "charge"),
  ("Chitter Burst", "pulse", 1.1, 0, ("daze", 0.2), "cast"), ("Mantis Slash", "melee", 1.3, 0, None, "swipe"), ("Swarm Line", "projectile", 1.3, 0, None, "spit"),
  ("Horn Heave", "melee", 1.4, 0, None, "stomp"),
  ("Cocoon Ring", "nova", 1.8, 1, ("root", 0.4), "puff"), ("Locust Storm", "spray", 2.0, 1, None, "flap"), ("Stag Charge", "dash", 2.2, 1, None, "charge"),
  ("Chrysalis Pulse", "pulse", 2.4, 1, None, "cast"), ("Plague Barrage", "spray", 2.6, 1, ("poison", 0.4), "spit"), ("Hercules Crash", "dash", 3.0, 1, None, "dive"),
 ],
 "Fighting": [
  ("Jab", "melee", 0.8, 0, None, "punch"), ("Knuckle Pop", "projectile", 0.8, 0, None, "punch"), ("Low Sweep", "melee", 0.9, 0, ("daze", 0.2), "swipe"),
  ("Palm Strike", "melee", 1.0, 0, None, "punch"), ("Chi Dart", "bolt", 1.1, 0, None, "punch"), ("Shoulder Rush", "dash", 1.2, 0, None, "charge"),
  ("Ki Burst", "pulse", 1.1, 0, None, "cast"), ("Uppercut", "melee", 1.3, 0, ("daze", 0.2), "punch"), ("Fist Volley", "projectile", 1.3, 0, None, "punch"),
  ("Axe Kick", "melee", 1.4, 0, None, "stomp"),
  ("Dojo Ring", "nova", 1.8, 1, ("daze", 0.4), "stomp"), ("Hundred Fists", "spray", 2.0, 1, None, "punch"), ("Flying Knee", "dash", 2.2, 1, None, "charge"),
  ("Spirit Pulse", "pulse", 2.4, 1, None, "cast"), ("Meteor Kicks", "spray", 2.6, 1, None, "stomp"), ("Final Form Crash", "dash", 3.0, 1, None, "dive"),
 ],
 "Dark": [
  ("Sneak Nip", "melee", 0.8, 0, None, "bite"), ("Gloom Pellet", "projectile", 0.8, 0, None, "spit"), ("Dirty Trick", "melee", 0.9, 0, ("fear", 0.2), "swipe"),
  ("Shadow Snap", "melee", 1.0, 0, None, "bite"), ("Dusk Dart", "bolt", 1.1, 0, None, "rear"), ("Ambush Rush", "dash", 1.2, 0, None, "charge"),
  ("Menace Burst", "pulse", 1.1, 0, ("fear", 0.3), "roar"), ("Rogue Claw", "melee", 1.3, 0, None, "swipe"), ("Nightshade Volley", "projectile", 1.3, 0, None, "spit"),
  ("Blackout Slam", "melee", 1.4, 0, ("daze", 0.2), "stomp"),
  ("Eclipse Ring", "nova", 1.8, 1, ("fear", 0.4), "roar"), ("Shadowstorm", "spray", 2.0, 1, None, "roar"), ("Midnight Charge", "dash", 2.2, 1, None, "charge"),
  ("Void Pulse", "pulse", 2.4, 1, None, "cast"), ("Raven Barrage", "spray", 2.6, 1, None, "flap"), ("Doomfall Crash", "dash", 3.0, 1, None, "dive"),
 ],
 "Ice": [
  ("Frost Nip", "melee", 0.8, 0, None, "bite"), ("Sleet Pellet", "projectile", 0.8, 0, None, "spit"), ("Icicle Dart", "bolt", 0.9, 0, None, "rear"),
  ("Rime Swipe", "melee", 1.0, 0, ("root", 0.2), "swipe"), ("Hail Lance", "bolt", 1.1, 0, None, "rear"), ("Glide Rush", "dash", 1.2, 0, None, "charge"),
  ("Snowflake Burst", "pulse", 1.1, 0, ("root", 0.2), "cast"), ("Glacial Claw", "melee", 1.3, 0, None, "swipe"), ("Snowball Volley", "projectile", 1.3, 0, None, "flick"),
  ("Iceberg Drop", "melee", 1.4, 0, None, "stomp"),
  ("Frostbite Ring", "nova", 1.8, 1, ("root", 0.5), "puff"), ("Blizzard Squall", "spray", 2.0, 1, None, "roar"), ("Toboggan Charge", "dash", 2.2, 1, None, "charge"),
  ("Absolute Zero Pulse", "pulse", 2.4, 1, ("sleep", 0.3), "cast"), ("Diamond Dust Barrage", "spray", 2.6, 1, None, "spit"), ("Glacier Crash", "dash", 3.0, 1, None, "dive"),
 ],
 "Poison": [
  ("Toxic Nip", "melee", 0.8, 0, ("poison", 0.2), "bite"), ("Sludge Pellet", "projectile", 0.8, 0, ("poison", 0.2), "spit"), ("Fume Puff", "pulse", 0.9, 0, ("poison", 0.2), "puff"),
  ("Barb Jab", "melee", 1.0, 0, ("poison", 0.3), "punch"), ("Acid Dart", "bolt", 1.1, 0, None, "spit"), ("Ooze Rush", "dash", 1.2, 0, None, "charge"),
  ("Miasma Burst", "pulse", 1.1, 0, ("poison", 0.3), "cast"), ("Venom Fang", "melee", 1.3, 0, ("poison", 0.3), "bite"), ("Bile Volley", "projectile", 1.3, 0, None, "spit"),
  ("Corrode Slam", "melee", 1.4, 0, None, "stomp"),
  ("Blight Ring", "nova", 1.8, 1, ("poison", 0.6), "puff"), ("Smog Storm", "spray", 2.0, 1, ("poison", 0.4), "spit"), ("Toxic Stampede", "dash", 2.2, 1, None, "charge"),
  ("Pestilence Pulse", "pulse", 2.4, 1, ("poison", 0.4), "cast"), ("Acid Rain", "spray", 2.6, 1, None, "roar"), ("Venomfall Crash", "dash", 3.0, 1, None, "dive"),
 ],
 "Ground": [
  ("Dirt Kick", "projectile", 0.8, 0, None, "flick"), ("Burrow Nip", "melee", 0.8, 0, None, "bite"), ("Sand Pellet", "projectile", 0.9, 0, None, "spit"),
  ("Clay Clap", "melee", 1.0, 0, ("daze", 0.2), "punch"), ("Fissure Dart", "bolt", 1.1, 0, None, "stomp"), ("Dune Rush", "dash", 1.2, 0, None, "charge"),
  ("Dust Burst", "pulse", 1.1, 0, None, "stomp"), ("Bone Rattle Swing", "melee", 1.3, 0, None, "swipe"), ("Mudslide Shot", "projectile", 1.3, 0, ("root", 0.2), "spit"),
  ("Pillar Stomp", "melee", 1.4, 0, None, "stomp"),
  ("Sinkhole Ring", "nova", 1.8, 1, ("root", 0.5), "stomp"), ("Sandstorm Barrage", "spray", 2.0, 1, None, "roar"), ("Landslide Charge", "dash", 2.2, 1, None, "charge"),
  ("Tectonic Pulse", "pulse", 2.4, 1, ("daze", 0.3), "stomp"), ("Desert Squall", "spray", 2.6, 1, None, "roar"), ("Faultline Crash", "dash", 3.0, 1, None, "dive"),
 ],
 "Flying": [
  ("Wing Tap", "melee", 0.8, 0, None, "flap"), ("Gust Pellet", "projectile", 0.8, 0, None, "flap"), ("Quill Dart", "bolt", 0.9, 0, None, "flap"),
  ("Swoop Peck", "melee", 1.0, 0, None, "bite"), ("Updraft Lance", "bolt", 1.1, 0, None, "flap"), ("Aerial Rush", "dash", 1.2, 0, None, "dive"),
  ("Downdraft Burst", "pulse", 1.1, 0, None, "flap"), ("Hawk Talon", "melee", 1.3, 0, None, "swipe"), ("Plume Volley", "projectile", 1.3, 0, None, "flap"),
  ("Cloud Stomp", "melee", 1.4, 0, None, "stomp"),
  ("Cyclone Ring", "nova", 1.8, 1, ("daze", 0.3), "spin"), ("Featherstorm", "spray", 2.0, 1, None, "flap"), ("Jetstream Charge", "dash", 2.2, 1, None, "dive"),
  ("Thunderhead Pulse", "pulse", 2.4, 1, None, "flap"), ("Tailwind Barrage", "spray", 2.6, 1, None, "flap"), ("Stratosphere Dive", "dash", 3.0, 1, None, "dive"),
 ],
 "Steel": [
  ("Rivet Shot", "projectile", 0.8, 0, None, "spit"), ("Tin Tap", "melee", 0.8, 0, None, "punch"), ("Bolt Toss", "projectile", 0.9, 0, None, "flick"),
  ("Gear Grind", "melee", 1.0, 0, None, "spin"), ("Chrome Dart", "bolt", 1.1, 0, None, "rear"), ("Piston Rush", "dash", 1.2, 0, None, "charge"),
  ("Magnet Burst", "pulse", 1.1, 0, ("root", 0.2), "cast"), ("Blade Edge", "melee", 1.3, 0, None, "swipe"), ("Shrapnel Line", "projectile", 1.3, 0, None, "spit"),
  ("Anvil Drop", "melee", 1.4, 0, ("daze", 0.2), "stomp"),
  ("Forge Ring", "nova", 1.8, 1, None, "stomp"), ("Bullet Storm", "spray", 2.0, 1, None, "spit"), ("Juggernaut Charge", "dash", 2.2, 1, None, "charge"),
  ("Railgun Pulse", "pulse", 2.4, 1, None, "cast"), ("Blade Barrage", "spray", 2.6, 1, None, "swipe"), ("Titanium Crash", "dash", 3.0, 1, None, "dive"),
 ],
 "Fairy": [
  ("Twinkle Tap", "melee", 0.8, 0, None, "punch"), ("Glitter Pellet", "projectile", 0.8, 0, None, "spit"), ("Wish Dart", "bolt", 0.9, 0, None, "cast"),
  ("Pixie Pinch", "melee", 1.0, 0, ("daze", 0.2), "bite"), ("Moonbeam Lance", "bolt", 1.1, 0, None, "cast"), ("Sprite Rush", "dash", 1.2, 0, None, "charge"),
  ("Bloom Burst", "pulse", 1.1, 0, ("sleep", 0.15), "cast"), ("Fae Slash", "melee", 1.3, 0, None, "swipe"), ("Stardust Volley", "projectile", 1.3, 0, None, "spit"),
  ("Fairy Ring Stomp", "melee", 1.4, 0, None, "stomp"),
  ("Enchant Ring", "nova", 1.8, 1, ("sleep", 0.4), "puff"), ("Petal Blizzard", "spray", 2.0, 1, None, "flap"), ("Unicorn Charge", "dash", 2.2, 1, None, "charge"),
  ("Lullaby Pulse", "pulse", 2.4, 1, ("sleep", 0.4), "cast"), ("Aurora Barrage", "spray", 2.6, 1, None, "cast"), ("Starlight Crash", "dash", 3.0, 1, None, "dive"),
 ],
}

# timing / shape per kind (plain attack, energy move)
SHAPE = {
 "projectile": ({"windup": 0.22, "recover": 0.2, "speed": 360}, {"windup": 0.3, "recover": 0.3, "speed": 380, "range": 220}),
 "bolt":       ({"windup": 0.28, "recover": 0.2}, {"windup": 0.35, "recover": 0.3, "range": 240}),
 "pulse":      ({"windup": 0.24, "recover": 0.2, "delay": 0.35, "radius": 26}, {"windup": 0.35, "recover": 0.3, "delay": 0.45, "radius": 46, "range": 220}),
 "melee":      ({"windup": 0.3, "recover": 0.25, "lunge": 0.24, "impact": 0.1}, {"windup": 0.35, "recover": 0.3, "lunge": 0.3, "impact": 0.14, "range": 60}),
 "dash":       ({"windup": 0.32, "recover": 0.3, "range": 140, "dash_speed": 480, "knockback": 18}, {"windup": 0.38, "recover": 0.38, "range": 160, "dash_speed": 540, "knockback": 30}),
 "nova":       ({"windup": 0.35, "recover": 0.3, "range": 70, "radius": 70}, {"windup": 0.4, "recover": 0.35, "range": 90, "radius": 90}),
 "spray":      ({"windup": 0.3, "recover": 0.3, "range": 180, "speed": 380, "count": 3, "spread": 0.3}, {"windup": 0.35, "recover": 0.35, "range": 200, "speed": 400, "count": 5, "spread": 0.45}),
}
# a plain nova or dash still needs a range; plain moves without "energy" are what a critter uses between energy moves.
MELEE_FX = {"melee": "claw", "dash": "slam"}


def slug(name):
    return re.sub(r"[^a-z0-9]+", "_", name.lower()).strip("_")


def main():
    random.seed(7)
    combat_p = G / "combat.json"
    crit_p = G / "critters.json"
    for p in (combat_p, crit_p):
        b = RAW / (p.stem + "_before_moves.json")
        if not b.exists():
            shutil.copy(p, b)
    combat = json.loads(combat_p.read_text(encoding="utf-8"))
    crit = json.loads(crit_p.read_text(encoding="utf-8"))
    moves = combat["moves"]
    old = {k: v for k, v in moves.items() if isinstance(v, dict) and not v.get("_generated")}
    # visual defaults per type, taken from the hand-made moves
    vis = defaultdict(Counter)
    vis_kind = defaultdict(Counter)
    for v in old.values():
        vis[v["type"]][(v["fx"], v["vfx"])] += 1
        vis_kind[(v["type"], v["kind"] in ("melee", "dash"))][(v["fx"], v["vfx"])] += 1
    # drop the generated moves from a previous run, keep the hand-made ones
    for k in [k for k, v in moves.items() if isinstance(v, dict) and v.get("_generated")]:
        del moves[k]
    added = 0
    by_type = defaultdict(list)     # type -> [(id, power, energy)]
    for ty, rows in NEW.items():
        for (name, kind, power, energy, status, pose) in rows:
            mid = slug(name)
            if mid in moves:
                mid = mid + "_" + ty.lower()
            base = dict(SHAPE[kind][1 if energy else 0])
            vk = vis_kind.get((ty, kind in ("melee", "dash"))) or vis[ty]
            fx, vfx = vk.most_common(1)[0][0]
            # keep them in line with the hand-made moves: plain 0.8-1.3, energy 1.2-1.8 (signatures add effects on top)
            power = round(1.2 + (power - 1.8) * 0.5, 2) if energy else min(power, 1.3)
            mv = {"name": name, "kind": kind, "fx": fx, "type": ty, "power": power, "vfx": vfx, "pose": pose, "_generated": True}
            mv.update(base)
            if energy:
                mv["energy"] = 100
            if status:
                mv["status"] = {"id": status[0], "chance": status[1]}
            moves[mid] = mv
            by_type[ty].append((mid, power, bool(energy)))
            added += 1
    for mid, v in old.items():
        by_type[v["type"]].append((mid, float(v.get("power", 1.0)), "energy" in v))
    # ---------------------------------------------------------------- learnsets: 10-16 moves per species
    defs = {c["id"]: c for c in crit["critters"] if isinstance(c, dict) and "id" in c}
    sigs = {c.get("signature") for c in defs.values() if c.get("signature")}
    # moves that belong to one species (signatures, the rix crests, legend moves) never go into other learnsets
    for ty in by_type:
        by_type[ty] = [m for m in by_type[ty] if m[0] not in sigs and not m[0].endswith("_crest")]
    prev = {}      # pre-evolution -> keeps the family's learnset consistent
    for c in defs.values():
        for ev in c.get("evolutions", []):
            prev[ev["to"]] = c["id"]
    stage_of = {}
    for cid in defs:
        n, x = 0, cid
        while x in prev and n < 4:
            x = prev[x]; n += 1
        stage_of[cid] = n
    for cid, c in defs.items():
        if c.get("_learnset_hand"):
            continue
        rng = random.Random(cid)
        types = c.get("types") or [c["type"]]
        keep = [l for l in c.get("learnset", []) if l[1] in moves and not moves[l[1]].get("_generated")]
        sig = c.get("signature")
        tier = int(c.get("tier", 1))
        legend = c.get("legendary") or c.get("primal") or c.get("mythical") or tier >= 7
        start = 1 if stage_of[cid] == 0 and not legend else (16 if stage_of[cid] == 1 else 30) if not legend else 40
        n_total = rng.randint(12, 16) if not legend else rng.randint(10, 12)
        pool_main = sorted([m for m in by_type[types[0]] if m[0] != sig], key=lambda m: (m[2], m[1]))
        pool_2 = sorted([m for m in by_type[types[1]]] if len(types) > 1 else [], key=lambda m: (m[2], m[1]))
        pool_n = sorted(by_type["Normal"], key=lambda m: (m[2], m[1]))
        picks = []
        # main type: a ladder from weak to strong, and two energy moves
        plain = [m for m in pool_main if not m[2]]
        strong = [m for m in pool_main if m[2]]
        step = max(1, len(plain) // 7)
        picks += plain[::step][:7]
        picks += rng.sample(strong, min(2, len(strong)))
        if pool_2:
            p2 = [m for m in pool_2 if not m[2]]
            picks += p2[::max(1, len(p2) // 3)][:3]
            s2 = [m for m in pool_2 if m[2]]
            if s2:
                picks.append(rng.choice(s2))
        picks.insert(0, pool_n[0])
        if len(picks) < n_total:
            extra = [m for m in pool_n[1:] if not m[2]]
            picks += extra[: n_total - len(picks)]
        seen = set()
        uniq = []
        for m in picks:
            if m[0] not in seen and m[0] != sig:
                seen.add(m[0]); uniq.append(m)
        uniq = uniq[:n_total]
        uniq.sort(key=lambda m: (m[1] + (1.5 if m[2] else 0)))
        top = 62 if not legend else 80
        ls = []
        for i, m in enumerate(uniq):
            lv = start if i < 2 else int(start + (top - start) * (i / max(1, len(uniq) - 1)) ** 1.15)
            ls.append([lv, m[0]])
        for l in keep:          # the hand-made moves keep their levels
            if l[1] not in seen:
                ls.append(l); seen.add(l[1])
        ls.sort(key=lambda l: (l[0], l[1]))
        while len(ls) > 16:      # trim the plain filler first, never the hand-made moves
            drop = next((l for l in ls[1:] if l not in keep and not moves[l[1]].get("energy")), None)
            if drop is None:
                break
            ls.remove(drop)
        c["learnset"] = ls
    crit_p.write_text(json.dumps(crit, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    # ---------------------------------------------------------------- Tech Discs (TMs) and tutors
    tms = []
    for ty in sorted(NEW):
        plain = sorted([m for m in by_type[ty] if not m[2]], key=lambda m: m[1])
        strong = sorted([m for m in by_type[ty] if m[2]], key=lambda m: m[1])
        for m in (plain[-2], strong[-3] if len(strong) >= 3 else strong[0]):
            tms.append(m[0])
    tutors = []
    for ty in sorted(NEW):
        strong = sorted([m for m in by_type[ty] if m[2] and moves[m[0]].get("_generated")], key=lambda m: m[1])
        tutors.append(strong[-1][0])
    learn = {
        "_comment": "Built by tools/data/make_moves.py. tm: Tech Disc move ids (item tm_<n>); a critter can use a disc if the move's type is one of its types, or Normal, or in coverage[type]. tutors: moves the Move Tutor teaches for a price. relearn_price: the Move Relearner's fee.",
        "tm": tms,
        "tm_price": 3000,
        "tutors": tutors,
        "tutor_price": 6000,
        "relearn_price": 500,
        "coverage": {"Normal": ["Fighting"], "Fire": ["Normal", "Fighting"], "Water": ["Ice", "Normal"], "Grass": ["Normal", "Poison"], "Electric": ["Normal", "Steel"],
                     "Rock": ["Ground", "Fighting"], "Ground": ["Rock", "Fighting"], "Psychic": ["Fairy", "Ghost"], "Ghost": ["Dark", "Psychic"],
                     "Dragon": ["Fire", "Flying", "Normal"], "Bug": ["Poison", "Grass"], "Fighting": ["Rock", "Normal"], "Dark": ["Ghost", "Fighting"],
                     "Ice": ["Water", "Normal"], "Poison": ["Bug", "Dark"], "Flying": ["Normal", "Bug"], "Steel": ["Rock", "Electric"], "Fairy": ["Psychic", "Normal"]},
    }
    (G / "movelearn.json").write_text(json.dumps(learn, indent=1) + "\n", encoding="utf-8")
    # items: one Tech Disc per tm move
    items_p = G / "items.json"
    b = RAW / "items_before_moves.json"
    if not b.exists():
        shutil.copy(items_p, b)
    items = json.loads(items_p.read_text(encoding="utf-8"))
    for k in [k for k in items if k.startswith("tm_")]:
        del items[k]
    for i, mid in enumerate(tms, 1):
        items["tm_%02d" % i] = {"name": "Tech Disc %02d: %s" % (i, moves[mid]["name"]), "kind": "tm", "move": mid, "price": learn["tm_price"],
                                "badges": 1 + (i * 7) // len(tms), "text": "Teaches %s (%s) to a critter that can use it. Never runs out." % (moves[mid]["name"], moves[mid]["type"])}
    items_p.write_text(json.dumps(items, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    combat_p.write_text(json.dumps(combat, indent=1, ensure_ascii=False) + "\n", encoding="utf-8")
    total = len([v for v in moves.values() if isinstance(v, dict)])
    sizes = [len(c["learnset"]) for c in defs.values()]
    print("moves: %d (+%d new), learnsets %d-%d per species, %d Tech Discs, %d tutor moves" % (total, added, min(sizes), max(sizes), len(tms), len(tutors)))


if __name__ == "__main__":
    main()
