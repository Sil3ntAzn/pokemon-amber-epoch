"""Cross-checks every reference between the game's JSON files (moves, items, evolutions, scenes, speakers,
scripts, sprites, cries, music, maps). Run from game/: python -I ../tools/check-data.py"""
import json, glob, os
J = lambda p: json.load(open(p, encoding="utf-8"))
crit = {c["id"]: c for c in J("data/critters.json")["critters"]}
comb = J("data/combat.json"); moves, statuses, traits = comb["moves"], comb["statuses"], comb["traits"]
items = J("data/items.json"); chars = J("story/characters.json")
dlg = {}
for f in glob.glob("story/dialogue/*.json"):
    dlg.update({k: v for k, v in J(f).items() if isinstance(v, list)})
scripts = J("world/scripts.json"); trainers = J("world/trainers.json")
enc = J("world/encounters.json"); senc = J("story/encounters.json"); chap = J("story/chapters.json")
P = []
def bad(*a): P.append(" ".join(map(str, a)))
for cid, c in crit.items():
    if c.get("signature") and c["signature"] not in moves: bad("move missing", cid, c["signature"])
    for lv, m in c.get("learnset", []):
        if m not in moves: bad("learnset move", cid, m)
    for e in c.get("evolutions", []):
        if e["to"] not in crit: bad("evo target", cid, e["to"])
        if e["method"] in ("item", "held") and e["value"] not in items: bad("evo item", cid, e["value"])
    for t in ("trait", "hidden_trait"):
        if c.get(t) and c[t] not in traits: bad("trait", cid, c[t])
    if not os.path.exists(f"art/critters/{cid}_idle.png"): bad("no art", cid)
    if not c.get("token") and not os.path.exists(f"audio/cry_{cid}.wav"): bad("no cry", cid)
for k, m in moves.items():
    if isinstance(m, dict) and "status" in m and m["status"]["id"] not in statuses: bad("status", k, m["status"]["id"])
def walk(cmds, ctx):
    for c in cmds:
        k = c.get("cmd")
        if k == "scene" and c["id"] not in dlg: bad("scene missing", ctx, c["id"])
        if k in ("give", "take") and c["item"] not in items: bad("item missing", ctx, c["item"])
        if k == "give_critter" and c["id"] not in crit: bad("critter missing", ctx, c["id"])
        if k == "say" and c.get("who", "narrator") not in chars and c.get("who", "narrator") != "narrator": bad("speaker", ctx, c.get("who"))
        if k == "battle" and c.get("trainer") and c["trainer"] not in trainers: bad("trainer", ctx, c["trainer"])
        for sub in ("then", "else"): walk(c.get(sub, []), ctx)
for k, v in scripts.items():
    if isinstance(v, list): walk(v, k)
for f in glob.glob("world/maps/*.json"):
    m = J(f)
    for n in m.get("npcs", []) + m.get("trainers", []):
        if n.get("script") and n["script"] not in scripts: bad("npc script", f, n["script"])
        for s in ("intro", "defeat"):
            if n.get(s) and n[s] not in dlg: bad("trainer scene", f, n[s])
        if not (os.path.exists(f"art/world/{n['sprite']}_down.png") or os.path.exists(f"art/world/{n['sprite']}_walk.png")): bad("sprite", f, n["sprite"])
        for t in n.get("team", []):
            if t[0].rstrip("*") not in crit: bad("team critter", f, t[0])
    for o in m.get("objects", []):
        sc = o.get("interact", {}).get("script")
        if sc and sc not in scripts: bad("obj script", f, sc)
        if not os.path.exists(f"art/world/{o['sprite']}.png"): bad("obj sprite", f, o["sprite"])
    if m.get("encounters") and m["encounters"] not in enc: bad("enc table", f, m["encounters"])
    for w in m.get("warps", []):
        to = w.get("to") or w.get("map")
        if to and not os.path.exists(f"world/maps/{to}.json"): bad("warp", f, to)
for t, tab in enc.items():
    if isinstance(tab, dict):
        for key in ("grass", "roam", "water", "cave"):
            for e in tab.get(key, []):
                if e["id"] not in crit: bad("enc critter", t, e["id"])
for k, e in senc.items():
    if not isinstance(e, dict): continue
    for x in e.get("team", []) + e.get("allies", []):
        if x.rstrip("*") not in crit: bad("story team", k, x)
    if e.get("music") and not os.path.exists(f"audio/{e['music']}.wav"): bad("music", k, e["music"])
for ch in chap["chapters"]:
    for st in ch["steps"]:
        if st.get("do") == "scene" and st["id"] not in dlg: bad("chapter scene", ch["id"], st["id"])
        if st.get("do") == "battle" and st["encounter"] not in senc: bad("chapter enc", ch["id"], st["encounter"])
for k, v in dlg.items():
    for l in v:
        if l["s"] not in chars and l["s"] not in ("narrator", "you"): bad("dialogue speaker", k, l["s"])
# every NPC you can talk to says something; placeholders are ones the game fills in; scenes named in code exist
import re
for f in glob.glob("world/maps/*.json"):
    for n in J(f).get("npcs", []):
        if not n.get("script") and not n.get("hidden") and not n.get("text"): bad("silent npc", f, n["id"])
TOK = {"{player}", "{rival}", "{pip}", "{rival_pip}"}
for k, v in dlg.items():
    for l in v:
        for t in re.findall(r"\{[a-z_]+\}", l["t"]):
            if t not in TOK: bad("unknown placeholder", k, t)
for g in glob.glob("scripts/**/*.gd", recursive=True):
    for sid in re.findall(r'\bscene\("([a-z0-9_]+)"\)', open(g, encoding="utf-8").read()):
        if sid not in dlg: bad("code scene", g, sid)
P = sorted(set(P))
print(len(P), "problems"); print("\n".join(P[:120]))
