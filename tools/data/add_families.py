"""Adds first-stage and final-stage forms so more families have 2 or 3 stages (2026-12-12).
Each new species copies its family's signature, style, gait and traits, and is inserted next to its family in critters.json.
They are "adventure_only" (kept out of the Story-mode shop pool) until their art exists. Art: rerun tools/redraw-all.py.
Safe to rerun: existing ids are skipped. Backup: tools/raw/critters_before_families.json."""
import json
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
P = ROOT / "game" / "data" / "critters.json"
data = json.loads(P.read_text(encoding="utf-8"))
crit = data["critters"]
D = {c["id"]: c for c in crit}
bk = ROOT / "tools" / "raw" / "critters_before_families.json"
if not bk.exists():
    shutil.copy(P, bk)

# (id, name, family member it links to, "pre" = evolves INTO it / "post" = evolves FROM it, types, tier, hp, atk, size,
#  evolution {method, value, ...}, category, look, dex, twist)
NEW = [
    ("zaplet", "Zaplet", "stormhawk", "pre", ["Electric", "Flying"], 1, 1, 2, 0.45, {"method": "level", "value": 22},
     "Static Chick", "a round fluffy yellow storm chick with tiny static-charged wing tufts and a zigzag crest feather",
     "Its down stands on end before a storm. Flocks of them huddle on fence wires, buzzing softly.",
     "its crest feather crackles with a tiny spark when it is happy"),
    ("kindlehog", "Kindlehog", "blazeboar", "pre", ["Fire"], 1, 2, 1, 0.45, {"method": "level", "value": 20},
     "Ember Piglet", "a small round piglet with ember-orange bristles and a smouldering tuft of flame on its back",
     "Roots for warm stones in ash fields. When it sneezes, the tuft on its back flares up.",
     "the flame tuft on its back is shaped like a curl of smoke"),
    ("mosslet", "Mosslet", "mossback", "pre", ["Grass", "Ground"], 1, 2, 1, 0.4, {"method": "level", "value": 18},
     "Moss Hatchling", "a tiny shy tortoise with a mossy green shell sprouting a single curled fern frond",
     "Hatches in damp leaf litter and naps for days. Moss grows on its shell faster than it walks.",
     "a ladybug always lives on its fern frond"),
    ("thornlet", "Thornlet", "thornbeast", "pre", ["Grass", "Poison"], 1, 1, 1, 0.4, {"method": "level", "value": 20},
     "Bramble Ball", "a small round bramble ball with violet thorns and two beady eyes peeking out between the vines",
     "Rolls downhill when startled and gets tangled in hedges. Its thorns only sting when it is scared.",
     "one thorn on its head has a tiny purple flower"),
    ("coralit", "Coralit", "coralord", "pre", ["Water", "Rock"], 2, 3, 1, 0.45, {"method": "level", "value": 30},
     "Reef Seed", "a little round sea critter wearing a pink coral cone on its back like a shell, with stubby flippers",
     "Each Coralit starts its own reef by letting tiny fish shelter in its coral. The coral grows with it.",
     "a single striped fish lives in its coral and never leaves"),
    ("fawnbloom", "Fawnbloom", "bloomstag", "pre", ["Grass"], 2, 2, 2, 0.55, {"method": "level", "value": 28, "time": "day"},
     "Bud Fawn", "a dappled green fawn with soft flower buds on its head where antlers will grow",
     "Its buds open a little more every sunny morning. It evolves when they finally bloom in daylight.",
     "its spots are shaped like clover leaves"),
    ("hexlet", "Hexlet", "hexowl", "pre", ["Psychic", "Flying"], 2, 2, 1, 0.45, {"method": "level", "value": 26, "time": "night"},
     "Rune Owlet", "a fluffy round owlet with huge eyes and one glowing violet rune on its forehead feathers",
     "Learns a new rune every night it watches the stars. It evolves under a night sky.",
     "the rune on its forehead changes shape when it dreams"),
    ("glimmite", "Glimmite", "spectrail", "pre", ["Ghost", "Poison"], 2, 2, 2, 0.4, {"method": "level", "value": 28, "time": "night"},
     "Glow Mite", "a small translucent spider made of pale light with a glowing violet abdomen and thin wispy legs",
     "Spins one thread of cold light at a time. Lost travellers follow the threads out of ruins.",
     "its glowing abdomen has a little crescent-moon mark"),
    ("pummeroo", "Pummeroo", "magmaroo", "pre", ["Fighting", "Fire"], 2, 2, 3, 0.55, {"method": "level", "value": 30},
     "Spark Boxer", "a young kangaroo-like critter with oversized glowing-red boxing paws and a warm orange belly pouch",
     "Shadow-boxes against falling leaves all day. Its paws glow brighter the harder it trains.",
     "it keeps a smooth river stone in its pouch for luck"),
    ("seerhound", "Seerhound", "psypup", "post", ["Psychic", "Normal"], 5, 5, 5, 1.0, {"method": "bond", "value": 70},
     "Oracle Hound", "a tall graceful hound with a large glowing forehead gem and a flowing mane like the northern lights",
     "Psypup grows into Seerhound only when it trusts its trainer completely. It senses danger a day before it comes.",
     "its mane ripples in colours that match its trainer's mood"),
]

added = []
for (cid, name, fam, rel, types, tier, hp, atk, size, ev, cat, look, dex, twist) in NEW:
    if cid in D:
        continue
    base = D[fam]
    c = {
        "id": cid, "signature": base["signature"], "name": name, "type": types[0], "tier": tier, "atk": atk, "hp": hp,
        "text": "", "abilities": [], "look": look, "types": types,
        "catch_rate": 0.45 if rel == "pre" else 0.12, "xp_yield": 30 + tier * 12 if rel == "pre" else 70 + tier * 12,
        "learnset": [l for l in base.get("learnset", []) if int(l[0]) <= (int(ev.get("value", 20)) if rel == "pre" else 99)],
        "evolutions": [],
        "shiny_palette": base.get("shiny_palette", {"hue": 0.3, "sat": 1.0, "val": 1.0}),
        "style": base.get("style", "brawler"), "category": cat, "dex": dex, "size": size, "twist": twist,
        "trait": base.get("trait", ""), "hidden_trait": base.get("hidden_trait", ""),
        "adventure_only": True,
    }
    if "gait" in base:
        c["gait"] = base["gait"]
    i = crit.index(base)
    if rel == "pre":
        c["evolutions"] = [dict({"to": fam}, **ev)]
        crit.insert(i, c)
    else:
        base.setdefault("evolutions", []).append(dict({"to": cid}, **ev, hint="Changes when it trusts you deeply."))
        crit.insert(i + 1, c)
    D[cid] = c
    added.append(cid)

# Seedling -> Sapling -> Elderoak: the seed that wandered off finally takes root
sd = D["seedling"]
if not any(e["to"] == "sapling" for e in sd.get("evolutions", [])):
    sd.setdefault("evolutions", []).append({"to": "sapling", "method": "level", "value": 14, "hint": "Takes root when it has grown enough."})
    added.append("seedling->sapling")

P.write_text(json.dumps(data, indent=1, ensure_ascii=False), encoding="utf-8")
print("added:", added)
