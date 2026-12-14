"""Edit Critter Clash maps in Tiled (free map editor, mapeditor.org) and bring them back.

The game's maps stay in game/world/maps/<id>.json (the source of truth, easy to port). This tool turns them
into Tiled maps in maps_tiled/ and back:

  python tools/tiled.py export [ids...]     JSON -> maps_tiled/<id>.tmj  (all maps if no ids; --force overwrites)
  python tools/tiled.py import [ids...]     maps_tiled/<id>.tmj -> JSON  (all .tmj files if no ids)
  python tools/tiled.py new <id> <w> <h>    a blank outdoor map to paint
  python tools/tiled.py check               export + import every map in memory and confirm nothing changes

In Tiled, open maps_tiled/critterclash.tiled-project. Each map has:
  - "ground": paint tiles from the "tiles" tileset (the tile's "char" property is the letter in the JSON).
  - object layers: objects, warps, npcs, trainers, triggers, signs. Draw a rectangle on the right layer
    (or copy an existing one), give it the layer's class, and fill in its properties. Lists such as a
    trainer's team are typed as JSON, e.g. [["sparkit", 4], ["pebblit", 5]].
  - map properties (Map > Map Properties): name, music, battle_bg, encounters, auto, weather...
Positions come from where the rectangle is, in 16 px tiles; you never type coordinates.
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "game"
MAPS = GAME / "world" / "maps"
OUT = ROOT / "maps_tiled"
TILES = json.loads((GAME / "world" / "tiles.json").read_text(encoding="utf-8"))
SIZE = int(TILES["size"])
ORDER = TILES["order"]
CHAR_OF = {v[0]: ch for ch, v in TILES["legend"].items()}   # tile name -> char
LAYERS = ["objects", "warps", "npcs", "trainers", "triggers", "signs"]
CLASS = {"objects": "object", "warps": "warp", "npcs": "npc", "trainers": "trainer", "triggers": "trigger", "signs": "sign"}
COLOR = {"objects": "#a0a0a0", "warps": "#ff4040", "npcs": "#40c0ff", "trainers": "#ffa020", "triggers": "#c040ff", "signs": "#40ff80"}
MAP_SKIP = {"id", "w", "h", "tiles"} | set(LAYERS)


# ---------------------------------------------------------------- values <-> Tiled properties
def to_prop(name, v):
    if isinstance(v, bool):
        return {"name": name, "type": "bool", "value": v}
    if isinstance(v, int):
        return {"name": name, "type": "int", "value": v}
    if isinstance(v, float):
        return {"name": name, "type": "float", "value": v}
    if isinstance(v, str):
        return {"name": name, "type": "string", "value": v}
    return {"name": name, "type": "string", "value": json.dumps(v, ensure_ascii=False)}


def from_prop(p):
    v = p.get("value")
    if p.get("type", "string") == "string" and isinstance(v, str) and v[:1] in "[{":
        try:
            return json.loads(v)
        except ValueError:
            return v
    return v


# ---------------------------------------------------------------- shared files
def write_tileset():
    tiles = []
    for i, name in enumerate(ORDER):
        t = {"id": i, "properties": [{"name": "name", "type": "string", "value": name}]}
        if name in CHAR_OF:
            leg = TILES["legend"][CHAR_OF[name]]
            t["properties"] += [{"name": "char", "type": "string", "value": CHAR_OF[name]},
                                {"name": "solid", "type": "bool", "value": bool(leg[1])}]
        if name in TILES.get("animated", {}):
            t["animation"] = [{"tileid": i, "duration": 500}, {"tileid": ORDER.index(TILES["animated"][name]), "duration": 500}]
        tiles.append(t)
    ts = {"type": "tileset", "version": "1.10", "tiledversion": "1.12.2", "name": "tiles", "tilewidth": SIZE, "tileheight": SIZE,
          "tilecount": len(ORDER), "columns": len(ORDER), "image": "../game/art/world/tiles.png",
          "imagewidth": SIZE * len(ORDER), "imageheight": SIZE, "margin": 0, "spacing": 0, "tiles": tiles}
    (OUT / "tiles.tsj").write_text(json.dumps(ts, indent=1), encoding="utf-8")


def write_project():
    """Custom classes so a new object picks up the right fields (Tiled > Custom Types)."""
    fields = {
        "object": [("sprite", ""), ("door", ""), ("interact", "")],
        "warp": [("to", ""), ("pos", "[0, 0]"), ("facing", "down"), ("script", "")],
        "npc": [("id", ""), ("sprite", "villager"), ("facing", "down"), ("script", ""), ("unless", ""), ("wander", False), ("hidden", False), ("battle_name", "")],
        "trainer": [("id", ""), ("name", ""), ("sprite", "youngster"), ("facing", "down"), ("sight", 4), ("team", "[[\"sparkit\", 5]]"), ("intro", ""), ("defeat", ""), ("money", 100)],
        "trigger": [("script", ""), ("unless", "")],
        "sign": [("text", "")],
    }
    types = []
    for i, (cls, fl) in enumerate(fields.items()):
        members = [{"name": n, "type": "bool" if isinstance(d, bool) else "int" if isinstance(d, int) else "string", "value": d} for n, d in fl]
        types.append({"id": i + 1, "name": cls, "type": "class", "useAs": ["object"], "color": COLOR[[k for k, v in CLASS.items() if v == cls][0]], "members": members})
    proj = {"automappingRulesFile": "", "commands": [], "extensionsPath": "extensions", "folders": ["."], "propertyTypes": types}
    (OUT / "critterclash.tiled-project").write_text(json.dumps(proj, indent=1), encoding="utf-8")


# ---------------------------------------------------------------- JSON map -> Tiled
def to_tiled(d):
    w, h = int(d["w"]), int(d["h"])
    data = []
    for row in d["tiles"]:
        for ch in row.ljust(w)[:w]:
            name = TILES["legend"].get(ch, ["void"])[0]
            data.append(ORDER.index(name) + 1)
    layers = [{"id": 1, "name": "ground", "type": "tilelayer", "width": w, "height": h, "x": 0, "y": 0, "opacity": 1, "visible": True, "data": data}]
    nid = 1
    for li, L in enumerate(LAYERS):
        objs = []
        for o in d.get(L, []):
            o = dict(o)
            if "rect" in o:
                x, y, ow, oh = o.pop("rect")
                shape = "rect"
            else:
                x, y = o.pop("at")
                ow, oh = int(o.pop("w", 1)), int(o.pop("h", 1))
                shape = "wh" if L == "objects" else "at"
            props = [to_prop(k, v) for k, v in o.items()]
            props.append({"name": "_shape", "type": "string", "value": shape})
            label = o.get("id") or o.get("name") or o.get("sprite") or o.get("to") or o.get("script") or CLASS[L]
            objs.append({"id": nid, "name": str(label), "type": CLASS[L], "x": x * SIZE, "y": y * SIZE, "width": ow * SIZE, "height": oh * SIZE,
                         "rotation": 0, "visible": True, "properties": props})
            nid += 1
        layers.append({"id": li + 2, "name": L, "type": "objectgroup", "draworder": "index", "color": COLOR[L], "opacity": 1, "visible": True, "x": 0, "y": 0, "objects": objs})
    mprops = [to_prop(k, v) for k, v in d.items() if k not in MAP_SKIP]
    mprops.append(to_prop("_keys", list(d.keys())))   # remembers the field order of the JSON
    return {"type": "map", "version": "1.10", "tiledversion": "1.12.2", "orientation": "orthogonal", "renderorder": "right-down",
            "width": w, "height": h, "tilewidth": SIZE, "tileheight": SIZE, "infinite": False, "nextlayerid": len(layers) + 1, "nextobjectid": nid,
            "tilesets": [{"firstgid": 1, "source": "tiles.tsj"}], "layers": layers, "properties": mprops}


# ---------------------------------------------------------------- Tiled -> JSON map
def from_tiled(t, mid):
    w, h = int(t["width"]), int(t["height"])
    props = {p["name"]: from_prop(p) for p in t.get("properties", [])}
    keys = props.pop("_keys", None)
    d = {"id": mid}
    d.update({"name": props.pop("name", mid.replace("_", " ").title()), "w": w, "h": h})
    lay = {L.get("name"): L for L in t["layers"]}
    for L in LAYERS:
        out = []
        for o in (lay.get(L) or {}).get("objects", []):
            op = {p["name"]: from_prop(p) for p in o.get("properties", [])}
            shape = op.pop("_shape", "rect" if L == "triggers" else ("wh" if L == "objects" else "at"))
            x, y = round(o["x"] / SIZE), round(o["y"] / SIZE)
            if o.get("gid"):   # tile objects are anchored at the bottom
                y -= max(1, round(o.get("height", SIZE) / SIZE))
            ow, oh = max(1, round(o.get("width", SIZE) / SIZE)), max(1, round(o.get("height", SIZE) / SIZE))
            e = {}
            if shape == "rect":
                e["rect"] = [x, y, ow, oh]
            else:
                e["at"] = [x, y]
            if shape == "wh":
                e["w"], e["h"] = ow, oh
            for k, v in op.items():
                if v == "" and k not in ("text",):
                    continue   # empty class fields are not written
                e[k] = v
            # keep the usual key order: id/sprite first, position, then the rest
            order = ["id", "name", "sprite", "rect", "at", "w", "h"]
            out.append({k: e[k] for k in sorted(e, key=lambda k: (order.index(k) if k in order else 99))})
        d[L] = out
    d.update(props)
    ground = (lay.get("ground") or {}).get("data", [])
    rows = []
    for yy in range(h):
        row = ""
        for xx in range(w):
            g = int(ground[yy * w + xx]) & 0x1FFFFFFF if ground else 0
            name = ORDER[g - 1] if 0 < g <= len(ORDER) else "void"
            row += CHAR_OF.get(name, CHAR_OF.get(TILES.get("animated_of", {}).get(name, ""), " "))
        rows.append(row)
    d["tiles"] = rows
    if keys:   # same field order as the original JSON, new fields at the end
        d = {k: d[k] for k in keys if k in d} | {k: v for k, v in d.items() if k not in keys}
    return d


def _animated_alias():
    # second animation frames (tallgrass1, water1) paint as their first frame's letter
    TILES["animated_of"] = {v: k for k, v in TILES.get("animated", {}).items()}


def _normalise(d):
    return json.loads(json.dumps(d))


def main(argv):
    _animated_alias()
    cmd = argv[0] if argv else "check"
    args = [a for a in argv[1:] if not a.startswith("--")]
    OUT.mkdir(exist_ok=True)
    write_tileset()
    write_project()
    if cmd == "export":
        for f in sorted(MAPS.glob("*.json")):
            if args and f.stem not in args:
                continue
            dst = OUT / f"{f.stem}.tmj"
            if dst.exists() and "--force" not in argv:
                print(f"skip {dst.name} (exists; --force to overwrite)")
                continue
            dst.write_text(json.dumps(to_tiled(json.loads(f.read_text(encoding="utf-8"))), indent=1), encoding="utf-8")
            print(f"exported {f.stem} -> {dst.relative_to(ROOT)}")
    elif cmd == "import":
        for f in sorted(OUT.glob("*.tmj")):
            if args and f.stem not in args:
                continue
            d = from_tiled(json.loads(f.read_text(encoding="utf-8")), f.stem)
            (MAPS / f"{f.stem}.json").write_text(json.dumps(d, indent=1, ensure_ascii=False), encoding="utf-8")
            print(f"imported {f.name} -> game/world/maps/{f.stem}.json")
    elif cmd == "new":
        mid, w, h = args[0], int(args[1]), int(args[2])
        d = {"id": mid, "name": mid.replace("_", " ").title(), "w": w, "h": h, "objects": [], "warps": [], "npcs": [], "trainers": [], "triggers": [], "signs": [], "auto": [],
             "music": "music_route", "outdoor": True, "battle_bg": {"default": "route_grass"}, "region": "kindle",
             "tiles": ["h" * w] + ["h" + "." * (w - 2) + "h" for _ in range(h - 2)] + ["h" * w]}
        dst = OUT / f"{mid}.tmj"
        if dst.exists():
            sys.exit(f"{dst} already exists")
        dst.write_text(json.dumps(to_tiled(d), indent=1), encoding="utf-8")
        print(f"new map {dst.relative_to(ROOT)}: open it in Tiled, paint, save, then: tiled.py import {mid}")
    elif cmd == "check":
        bad = 0
        for f in sorted(MAPS.glob("*.json")):
            src = json.loads(f.read_text(encoding="utf-8"))
            back = from_tiled(_normalise(to_tiled(src)), f.stem)
            if back != src:
                bad += 1
                for k in set(src) | set(back):
                    if src.get(k) != back.get(k):
                        print(f"  {f.stem}.{k}:\n    was {json.dumps(src.get(k))[:300]}\n    now {json.dumps(back.get(k))[:300]}")
            print(f"{f.stem}: {'OK' if back == src else 'DIFFERS'}")
        print("ROUND TRIP OK" if not bad else f"{bad} map(s) differ")
    else:
        print(__doc__)


if __name__ == "__main__":
    main(sys.argv[1:])
