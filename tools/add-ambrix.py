"""Adds Ambrix (Normal) and its 17 type forms to critters.json, their signature moves to combat.json and the
four new held items to items.json. Safe to run again (replaces earlier entries). Run: python -I tools/add-ambrix.py"""
import json, pathlib, copy
G = pathlib.Path(__file__).resolve().parent.parent / "game" / "data"
crit = json.loads((G / "critters.json").read_text(encoding="utf-8"))
comb = json.loads((G / "combat.json").read_text(encoding="utf-8"))
items = json.loads((G / "items.json").read_text(encoding="utf-8"))

BODY = ("a small fluffy feathered dinosaur hatchling the size of a fox, big round eyes, a stubby snout, short arms, "
        "a long fluffy tail, and a large glowing amber crystal crest on its forehead")
# form id, name, type, how it evolves, signature move (template, overrides), style, trait, look, category, dex
FORMS = [
 ("cindrix", "Cindrix", "Fire", {"method": "item", "value": "ember_core", "hint": "Its crest drinks the heat of an Ember Core."},
  ("ember_pounce", {"name": "Cinder Crest", "power": 1.3}), "fight", "ember_hide",
  "its feathers turned to smouldering orange-red plumes with ember tips, a flame-shaped amber crest, glowing coal-like tail fluff", "Ember Plume",
  "Its crest stored the heat of a volcano's heart. The feather tips glow like coals and it purrs a crackling sound when it's happy."),
 ("marinix", "Marinix", "Water", {"method": "item", "value": "tide_pearl", "hint": "Its crest drinks the sea in a Tide Pearl."},
  ("riptide", {"name": "Tide Crest"}), "balanced", "rain_rider",
  "sleek sea-blue scales instead of fluff, fin-shaped frills on its head and tail, a pearly aqua crest", "Tide Plume",
  "Its feathers fused into slick scales. It can hold its breath for an hour and sings to schools of fish to herd them."),
 ("verdrix", "Verdrix", "Grass", {"method": "item", "value": "verdant_seed", "hint": "Its crest drinks the life in a Verdant Seed."},
  ("petal_gale", {"name": "Bloom Crest"}), "balanced", "regrowth",
  "leafy green feathers like fern fronds, small flowers blooming along its back, a mossy emerald crest", "Fern Plume",
  "Seeds sprout in its plumage wherever it naps in the sun. Island farmers leave it berries to bless their fields."),
 ("voltrix", "Voltrix", "Electric", {"method": "item", "value": "storm_shard", "hint": "Its crest drinks the spark of a Storm Shard."},
  ("thunder_stampede", {"name": "Volt Crest", "power": 1.3}), "dodge", "static_fur",
  "spiky crackling yellow fluff standing on end, zig-zag black stripes, a jagged lightning-bolt amber crest", "Spark Plume",
  "Its fluff stands straight up with static. On stormy nights it climbs the highest rock to drink the lightning."),
 ("rimerix", "Rimerix", "Ice", {"method": "item", "value": "frost_crystal", "hint": "Its crest drinks the cold of a Frost Crystal."},
  ("frost_shard", {"name": "Rime Crest", "power": 1.25, "status": {"id": "root", "chance": 0.4}}), "keep_away", "glacial_heart",
  "pale frosty blue fluff with snowflake patterns, icicle-like feathers on its tail, a frozen clear-blue crest", "Frost Plume",
  "The air around it sparkles with frost. It breathes on puddles to make slides and spins across them."),
 ("drakorix", "Drakorix", "Dragon", {"method": "item", "value": "wyrm_scale", "hint": "Its crest drinks the old power in a Wyrm Scale."},
  ("tail_spin", {"name": "Wyrm Crest", "power": 1.1}), "fight", "war_cry",
  "deep indigo scales with gold edges, small horn-like crest spikes, a long whip tail, a regal violet crest", "Wyrm Plume",
  "It woke an old instinct sleeping in its blood. Its roar is tiny, but every dragon on the isles turns to listen."),
 ("glimrix", "Glimrix", "Fairy", {"method": "item", "value": "moon_petal", "hint": "Its crest drinks the glow of a Moon Petal."},
  ("spook", {"name": "Glimmer Crest", "status": {"id": "daze", "chance": 0.4}}), "keep_away", "fluff_spores",
  "soft pink and white cloud-like fluff, ribbon-like tail feathers, tiny sparkles drifting around it, a heart-shaped rose crest", "Glimmer Plume",
  "Petals and motes of light drift after it. Fighting stops when it hums, because nobody can stay angry near it."),
 ("wraithrix", "Wraithrix", "Ghost", {"method": "item", "value": "dusk_lantern", "hint": "Its crest drinks the dusk in a Dusk Lantern."},
  ("mask_curse", {"name": "Wisp Crest"}), "keep_away", "fearless",
  "wispy translucent lavender fluff that fades into mist at the tail, hollow glowing eyes, a lantern-like purple crest", "Wisp Plume",
  "Its tail has faded into fog. It plays hide and seek in old ruins and is very bad at losing."),
 ("zephrix", "Zephrix", "Flying", {"method": "feat", "feat": "dodges", "value": 30, "hint": "Changes after dodging many attacks..."},
  ("gale_dive", {"name": "Gale Crest", "type": "Flying"}), "dodge", "tailwind",
  "sky-blue and white feathers, real wings grown from its arms, a long streamer tail, a sleek feather-shaped crest", "Gale Plume",
  "So many near misses taught it to fly. It rides sea winds for days without landing."),
 ("brawlrix", "Brawlrix", "Fighting", {"method": "feat", "feat": "clashes", "value": 30, "hint": "Changes after winning many clashes..."},
  ("magma_jab", {"name": "Crest Combo", "fx": "slam", "vfx": "impact", "status": {"id": "daze", "chance": 0.3}}), "fight", "sharp_claws",
  "muscular build with rust-red and cream feathers, wrapped wrist feathers like boxing tape, a headband-shaped amber crest", "Brawl Plume",
  "A hundred clashes hardened it. It bows before every fight and after every fight, win or lose."),
 ("ferrix", "Ferrix", "Steel", {"method": "feat", "feat": "guards", "value": 30, "hint": "Changes after guarding many attacks..."},
  ("iron_bash", {"name": "Iron Crest", "power": 1.35, "knockback": 30}), "guard", "stonewill",
  "polished silver armoured scales riveted like plate, steel-grey feathers, a shield-shaped metal crest", "Iron Plume",
  "Every hit it blocked left a little metal behind. Now it clanks when it walks and rings like a bell when struck."),
 ("mystrix", "Mystrix", "Psychic", {"method": "feat", "feat": "se_hits", "value": 30, "hint": "Changes after landing many super-effective hits..."},
  ("gem_beam", {"name": "Mind Crest"}), "keep_away", "night_owl",
  "lilac and white silky fluff, a forked tail, a third-eye-like gem glowing in a floating crest, faintly hovering", "Mind Plume",
  "It learned to read weaknesses so well that it can now read minds. It finishes your sentences, mostly correctly."),
 ("noctrix", "Noctrix", "Dark", {"method": "bond", "value": 70, "time": "night", "hint": "Changes at night when it trusts you deeply."},
  ("night_swoop", {"name": "Night Crest"}), "dodge", "menace",
  "midnight-black fluff with glowing gold ring markings, sharp eyes, a crescent-moon-shaped dark amber crest", "Night Plume",
  "It changed under a moonless sky beside the one it trusts. The gold rings on its fur glow when it's on watch."),
 ("toxrix", "Toxrix", "Poison", {"method": "held", "value": "venom_sac", "hint": "Levels up holding a Venom Sac."},
  ("venom_glob", {"name": "Toxin Crest", "power": 1.2, "status": {"id": "poison", "chance": 0.7}}), "keep_away", "toxic_spines",
  "purple and acid-green spotted fluff, dripping glowing droplets from its tail, a bulb-shaped violet crest", "Toxin Plume",
  "Its tail drips a glowing venom that is harmless to friends. It is very proud of its spots."),
 ("chitrix", "Chitrix", "Bug", {"method": "held", "value": "silk_cocoon", "hint": "Levels up holding a Silk Cocoon."},
  ("swarm_sting", {"name": "Swarm Crest", "count": 5}), "dodge", "hive_mind",
  "glossy beetle-green carapace plates over its back, translucent insect wings, antenna-like crest feathers", "Shell Plume",
  "It slept wrapped in silk and woke with a shell and wings. Fireflies follow it like a little army."),
 ("petrix", "Petrix", "Rock", {"method": "held", "value": "fossil_chip", "hint": "Levels up holding a Fossil Chip."},
  ("ram_charge", {"name": "Fossil Crest"}), "guard", "stonewill",
  "craggy sandstone-brown rocky hide, stone plates on its back like an ankylosaur, a clublike rocky tail, a raw amber crest", "Stone Plume",
  "The fossil it carried woke its oldest memories. It looks almost exactly like its ancestors from a million years ago."),
 ("terrix", "Terrix", "Ground", {"method": "held", "value": "clay_idol", "hint": "Levels up holding a Clay Idol."},
  ("tremor_stomp", {"name": "Quake Crest", "power": 1.25, "radius": 90, "status": {"id": "root", "chance": 0.4}}), "fight", "sand_skin",
  "dusty ochre and tan fluff, digging claws, a shovel-shaped tail, a sandy earthen crest", "Earth Plume",
  "It digs tunnels so fast it seems to swim through dirt. Lost things often turn up in its burrows."),
]

ids = {"ambrix"} | {f[0] for f in FORMS}
crit["critters"] = [c for c in crit["critters"] if c["id"] not in ids]

base_evos = [dict(to=f[0], **f[3]) for f in FORMS]
crit["critters"].append({
 "id": "ambrix", "signature": "amber_crest", "name": "Ambrix", "type": "Normal", "tier": 2, "atk": 2, "hp": 3,
 "text": "On play: gain +1/+1. Evolves into any of 17 types.",
 "abilities": [{"when": "play", "do": "buff", "who": "self", "atk": 1, "hp": 1}],
 "types": ["Normal"], "catch_rate": 0.12, "xp_yield": 55, "learnset": [[10, "amber_crest"]],
 "evolutions": base_evos, "shiny_palette": {"scheme": "royal", "note": "golden-violet, the one Dr. Ines gives"}, "style": "balanced",
 "category": "Amber Plume", "size": 0.6, "trait": "early_riser", "hidden_trait": "swift_start",
 "look": BODY + ", cream and caramel fluff, a fluffy white collar ruff",
 "twist": "the amber crest shows a tiny shifting swirl of colour, like a mood ring",
 "dex": "A rare hatchling whose amber crest soaks up whatever it lives with: a stone, a habit, a feeling. Seventeen forms are known. Researchers suspect there are more."})
comb["moves"]["amber_crest"] = {"name": "Amber Crest", "kind": "pulse", "fx": "pulse", "type": "Normal", "power": 0.9, "range": 190,
  "windup": 0.3, "recover": 0.25, "energy": 100, "delay": 0.25, "radius": 40, "vfx": "beam", "pose": "rear"}

for fid, name, typ, evo, (tmpl, over), style, trait, look, cat, dex in FORMS:
    mv = copy.deepcopy(comb["moves"][tmpl])
    mv.update(over)
    mv["type"] = typ
    mv.setdefault("energy", 100)
    sig = fid + "_crest"
    comb["moves"][sig] = mv
    crit["critters"].append({
     "id": fid, "signature": sig, "name": name, "type": typ, "tier": 4, "atk": 4, "hp": 5,
     "text": "Ambrix form. Whenever you play a %s, give it +1/+1." % typ,
     "abilities": [{"when": "friend_played", "if_type": typ, "do": "buff", "who": "played", "atk": 1, "hp": 1}],
     "types": [typ], "catch_rate": 0.1, "xp_yield": 90, "learnset": [[1, sig], [30, "amber_crest"]],
     "shiny_palette": {"hue": 0.5, "sat": 1.1, "val": 1.05}, "style": style, "category": cat, "size": 0.85,
     "trait": trait, "hidden_trait": "early_riser" if trait != "early_riser" else "swift_start",
     "look": BODY.replace("hatchling the size of a fox", "the size of a large dog, now older and sleeker") + ", " + look,
     "twist": "the amber crest from its hatchling days is still there, now coloured by its type",
     "dex": dex, "from": "ambrix"})

for iid, nm, txt in [("venom_sac", "Venom Sac", "Held: a pouch of harmless glowing venom. Some critters change when they level up holding it."),
                     ("silk_cocoon", "Silk Cocoon", "Held: an empty cocoon of tough silk. Some critters change when they level up holding it."),
                     ("fossil_chip", "Fossil Chip", "Held: a chip of ancient bone in amber. Some critters change when they level up holding it."),
                     ("clay_idol", "Clay Idol", "Held: a little figure of island clay. Some critters change when they level up holding it.")]:
    items[iid] = {"name": nm, "kind": "hold", "price": 2000, "badges": 2, "text": txt}

for p, d in [(G / "critters.json", crit), (G / "combat.json", comb), (G / "items.json", items)]:
    p.write_text(json.dumps(d, indent=1, ensure_ascii=False), encoding="utf-8")
print("added", len(FORMS) + 1, "critters")
