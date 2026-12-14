"""Renders a world map to a PNG the way world.gd draws it (tiles, objects, NPCs, trainers), for checking layouts.
    python -I tools/render-map.py <map_id> [<map_id>...]   -> tools/raw/map_renders/<map_id>.png"""
import json, sys
from pathlib import Path
from PIL import Image, ImageDraw
ROOT = Path(__file__).resolve().parent.parent
G = ROOT / "game"
TD = json.loads((G / "world" / "tiles.json").read_text(encoding="utf-8"))
TILES = Image.open(G / "art" / "world" / "tiles.png").convert("RGBA")
ORDER = {n: i for i, n in enumerate(TD["order"])}
S = 16
def sprite(name, view="down"):
    w = G / "art" / "world" / f"{name}_walk.png"
    if w.exists():
        im = Image.open(w).convert("RGBA"); fw, fh = im.width // 4, im.height // 4
        return im.crop((0, 0, fw, fh))
    for n in (f"{name}_{view}", name):
        p = G / "art" / "world" / f"{n}.png"
        if p.exists():
            return Image.open(p).convert("RGBA")
    return None
for mid in sys.argv[1:]:
    M = json.loads((G / "world" / "maps" / f"{mid}.json").read_text(encoding="utf-8"))
    img = Image.new("RGBA", (M["w"] * S, M["h"] * S))
    for y, row in enumerate(M["tiles"]):
        for x, ch in enumerate(row):
            n = TD["legend"].get(ch, ["void"])[0]
            i = ORDER.get(n, 0)
            img.paste(TILES.crop((i * S, 0, i * S + S, S)), (x * S, y * S))
    items = []
    for o in M["objects"]:
        items.append(((o["at"][1] + o["h"]) * S, "o", o))
    for n in M["npcs"] + M["trainers"]:
        items.append(((n["at"][1] + 1) * S, "n", n))
    d = ImageDraw.Draw(img)
    for _, k, o in sorted(items, key=lambda t: t[0]):
        if k == "o":
            sp = sprite(o["sprite"])
            cx = (o["at"][0] + o["w"] / 2) * S; bottom = (o["at"][1] + o["h"]) * S
            if sp:
                img.alpha_composite(sp, (int(cx - sp.width / 2), int(bottom - sp.height)))
            else:
                d.rectangle([o["at"][0] * S, o["at"][1] * S, (o["at"][0] + o["w"]) * S, (o["at"][1] + o["h"]) * S], outline="red")
        else:
            sp = sprite(o["sprite"])
            x, y = o["at"]
            if sp:
                img.alpha_composite(sp, (int(x * S + S / 2 - sp.width / 2), int((y + 1) * S - sp.height)))
            if o.get("hidden"):
                d.rectangle([x * S, y * S, x * S + S, y * S + S], outline="cyan")
    for w in M["warps"]:
        x, y = w["at"]; d.rectangle([x * S + 2, y * S + 2, x * S + S - 3, y * S + S - 3], outline="yellow")
    for t in M["triggers"]:
        x, y, w, h = t["rect"]; d.rectangle([x * S, y * S, (x + w) * S - 1, (y + h) * S - 1], outline="magenta")
    out = ROOT / "tools" / "raw" / "map_renders" / f"{mid}.png"
    img.resize((img.width * 2, img.height * 2), Image.NEAREST).save(out)
    print(out)
