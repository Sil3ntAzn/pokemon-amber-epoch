"""Deep integrity & storyline audit for Pokemon: Amber Epoch (F:\\CritterClash)."""
import json
from pathlib import Path

GAME = Path(r"F:\CritterClash\game")
cr = json.load(open(GAME / "data/critters.json", encoding="utf-8"))
cm = json.load(open(GAME / "data/combat.json", encoding="utf-8"))
fx = json.load(open(GAME / "data/effects.json", encoding="utf-8"))
it = json.load(open(GAME / "data/items.json", encoding="utf-8"))
fu = json.load(open(GAME / "data/fusion.json", encoding="utf-8"))
tr = json.load(open(GAME / "world/trainers.json", encoding="utf-8"))
enc = json.load(open(GAME / "world/encounters.json", encoding="utf-8"))
henc = json.load(open(GAME / "world/hoenn_encounters.json", encoding="utf-8"))
cast = json.load(open(GAME / "story/characters.json", encoding="utf-8"))
quests = json.load(open(GAME / "world/quests.json", encoding="utf-8"))

cids = {c["id"] for c in cr["critters"]}
moves = cm["moves"]
traits = cm["traits"]
projs = fx.get("projectiles", {})
vfxs = fx.get("vfx", {})

bugs = []
# 1. Critters -> moves, traits, sprites, cries
for c in cr["critters"]:
    cid = c["id"]
    sig = c.get("signature", "")
    if sig and sig not in moves:
        bugs.append(f"critter {cid} missing signature move {sig}")
    for _, mid in c.get("learnset", []):
        if mid not in moves:
            bugs.append(f"critter {cid} missing learnset move {mid}")
    for tk in ("trait", "hidden_trait"):
        t = c.get(tk, "")
        if t and t not in traits:
            bugs.append(f"critter {cid} missing {tk} {t}")
    for ev in c.get("evolutions", []):
        if ev.get("to") not in cids:
            bugs.append(f"critter {cid} missing evo target {ev}")
    for st in ("idle", "walk", "attack", "hit", "dodge", "guard", "faint"):
        if not (GAME / f"art/critters/{cid}_{st}.png").exists():
            bugs.append(f"missing sprite {cid}_{st}.png")
    if not (GAME / f"audio/cry_{cid}.wav").exists():
        bugs.append(f"missing cry_{cid}.wav")

# 2. Moves -> fx, vfx, vfx.sheet PNG
for mid, mv in moves.items():
    if not isinstance(mv, dict):
        continue
    mfx = mv.get("fx", "")
    mvfx = mv.get("vfx", "")
    if mfx and mfx not in projs:
        bugs.append(f"move {mid} missing projectile fx {mfx}")
    if mvfx and mvfx not in vfxs:
        bugs.append(f"move {mid} missing vfx {mvfx}")
    elif mvfx:
        sh = vfxs[mvfx].get("sheet", "")
        if sh and not (GAME / f"art/vfx/{sh}.png").exists():
            bugs.append(f"vfx {mvfx} missing sheet art/vfx/{sh}.png")

# 3. Items -> revives, mega
for iid, iv in it.items():
    if not isinstance(iv, dict):
        continue
    rv = iv.get("revives")
    if rv and rv not in cids:
        bugs.append(f"item {iid} bad revives {rv}")
    mg = iv.get("mega", {})
    if mg:
        if mg.get("for") not in cids:
            bugs.append(f"item {iid} bad mega.for {mg.get('for')}")
        if mg.get("form") not in cids:
            bugs.append(f"item {iid} bad mega.form {mg.get('form')}")

# 4. Triple fusion recipes
for rec in fu.get("triple_recipes", []):
    if rec["id"] not in cids:
        bugs.append(f"triple recipe target missing: {rec['id']}")
    for n in rec.get("need", []):
        if n not in cids:
            bugs.append(f"triple recipe ingredient missing: {n}")

# 5. Trainers & Encounters -> critters
for tk, tv in tr.items():
    if not isinstance(tv, dict):
        continue
    for pair in tv.get("team", []):
        sp = str(pair[0]).rstrip("*")
        if sp != "rival_starter" and sp not in cids:
            bugs.append(f"trainer {tk} missing species {sp}")
for src_name, tbl in [("encounters", enc), ("hoenn_encounters", henc)]:
    for rk, bks in tbl.items():
        if not isinstance(bks, dict):
            continue
        for bn, rows in bks.items():
            if not isinstance(rows, list):
                continue
            for r in rows:
                sp = r["id"] if isinstance(r, dict) else r
                if sp not in cids:
                    bugs.append(f"{src_name}.{rk}.{bn} missing species {sp}")

# 6. Dialogue speaker check + leftover modern-tech check
modern_words = ["smartphone", "internet", "laptop", "computer", "electricity bill", "tv show", "neon"]
modern_hits = []
for dp in sorted((GAME / "story/dialogue").glob("*.json")):
    dd = json.load(open(dp, encoding="utf-8"))
    print(f"DIALOGUE {dp.name}: {len(dd)} scenes")
    for sc, lines in dd.items():
        if not isinstance(lines, list):
            continue
        for ln in lines:
            if isinstance(ln, dict):
                sp = ln.get("s", "")
                if sp and sp not in cast:
                    bugs.append(f"{dp.name}:{sc} unknown speaker {sp}")
                txt = str(ln.get("t", "")).lower()
                for mw in modern_words:
                    if mw in txt:
                        modern_hits.append(f"{dp.name}:{sc} has '{mw}': {ln.get('t')[:70]}")

print(f"QUESTS ({len([k for k in quests if not k.startswith('_')])}): {[k for k in quests if not k.startswith('_')]}")
print(f"TOTAL SPECIES: {len(cids)} | TOTAL MOVES: {len(moves)-1} | TOTAL BUGS: {len(bugs)} | MODERN HITS: {len(modern_hits)}")
for b in bugs[:40]:
    print("  BUG:", b)
for mh in modern_hits[:10]:
    print("  MODERN:", mh)
