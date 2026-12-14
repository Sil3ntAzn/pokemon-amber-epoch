import glob
import json
import os
from PIL import Image, ImageDraw

ROOT = r"F:\CritterClash"
MAPS_DIR = os.path.join(ROOT, "game", "world", "maps")
TILES_JSON = os.path.join(ROOT, "game", "world", "tiles.json")
TILES_PNG = os.path.join(ROOT, "game", "art", "world", "tiles.png")
OBJ_DIR = os.path.join(ROOT, "game", "art", "world")
OUT_DIR = os.path.join(ROOT, "docs", "art_tests")

tj = json.load(open(TILES_JSON, encoding="utf-8"))
tiles_im = Image.open(TILES_PNG).convert("RGBA")
order = tj["order"]
legend = tj["legend"]

indoors = []
for p in sorted(glob.glob(os.path.join(MAPS_DIR, "*.json"))):
    m = json.load(open(p, encoding="utf-8"))
    if not m.get("outdoor", True):
        # Skip caves/ruins/dungeons? Let's inspect ALL non-outdoor maps first and tag houses/buildings vs caves!
        indoors.append((os.path.basename(p), m))

print(f"Total indoor maps: {len(indoors)}")

# Separate buildings/houses/rooms from caves/caverns
buildings = []
for fn, m in indoors:
    tiles_str = "".join(m.get("tiles", []))
    is_cave = ("X" in tiles_str and "#" not in tiles_str and "W" not in tiles_str)
    tag = "CAVE" if is_cave else "BLDG"
    objs = sorted(set(o["sprite"] for o in m.get("objects", [])))
    # Check clipping
    clips = []
    for o in m.get("objects", []):
        sp_path = os.path.join(OBJ_DIR, o["sprite"] + ".png")
        if os.path.exists(sp_path):
            sp = Image.open(sp_path)
            py = (o["at"][1] + o["h"]) * 16 - sp.height
            if py < 0:
                clips.append(f"{o['sprite']}@{o['at']}(py={py})")
    print(f"[{tag}] {fn:26s} {m['w']:2d}x{m['h']:2d} | {m.get('name',''):32s} | clips={clips} | objs={objs}")
    if not is_cave:
        buildings.append((fn, m))

print(f"\nRendering {len(buildings)} building interiors to contact sheets...")


def render_map(m, scale=2):
    W, H = m["w"], m["h"]
    c = Image.new("RGBA", (W * 16, H * 16), (20, 22, 28, 255))
    for y, row in enumerate(m.get("tiles", [])):
        for x, ch in enumerate(row):
            if ch in legend:
                tname = legend[ch][0]
                if tname in order:
                    idx = order.index(tname)
                    c.paste(tiles_im.crop((idx * 16, 0, (idx + 1) * 16, 16)), (x * 16, y * 16))
    draws = []
    for o in m.get("objects", []):
        sp_path = os.path.join(OBJ_DIR, o["sprite"] + ".png")
        if not os.path.exists(sp_path):
            continue
        sp = Image.open(sp_path).convert("RGBA")
        ox, oy = o["at"]
        ow, oh = o["w"], o["h"]
        px = ox * 16 + (ow * 16 - sp.width) // 2
        py = (oy + oh) * 16 - sp.height
        draws.append(((oy + oh) * 16, px, py, sp))
    for npc in m.get("npcs", []):
        if npc.get("hidden", False):
            continue
        sp_name = npc.get("sprite", "")
        sp_path = os.path.join(OBJ_DIR, sp_name + "_walk.png")
        if not os.path.exists(sp_path):
            sp_path = os.path.join(OBJ_DIR, sp_name + ".png")
        if os.path.exists(sp_path):
            sh = Image.open(sp_path).convert("RGBA")
            if "_walk" in sp_path:
                fw, fh = sh.width // 4, sh.height // 4
                fr = sh.crop((0, 0, fw, fh))
            else:
                fr = sh
            sc = 22.0 / float(max(1, fr.height))
            fr = fr.resize((max(1, int(round(fr.width * sc))), max(1, int(round(fr.height * sc)))), Image.NEAREST)
            nx, ny = npc["at"]
            draws.append(((ny + 1) * 16, nx * 16 + (16 - fr.width) // 2, (ny + 1) * 16 - fr.height, fr))
    draws.sort(key=lambda it: it[0])
    for _, px, py, sp in draws:
        c.alpha_composite(sp, (px, py))
    return c.resize((W * 16 * scale, H * 16 * scale), Image.NEAREST)


# Save sheets of 6 maps each (2 cols x 3 rows)
per_sheet = 6
for si in range(0, len(buildings), per_sheet):
    chunk = buildings[si:si + per_sheet]
    cell_w, cell_h = 540, 380
    cols = 2
    rows = (len(chunk) + 1) // 2
    sheet = Image.new("RGBA", (cols * cell_w, rows * cell_h), (24, 26, 34, 255))
    dr = ImageDraw.Draw(sheet)
    for idx, (fn, m) in enumerate(chunk):
        r, c_i = divmod(idx, cols)
        x0, y0 = c_i * cell_w, r * cell_h
        im = render_map(m, scale=2)
        # Fit into cell_w-16 x cell_h-36
        if im.width > cell_w - 16 or im.height > cell_h - 36:
            ratio = min((cell_w - 16) / im.width, (cell_h - 36) / im.height)
            im = im.resize((int(im.width * ratio), int(im.height * ratio)), Image.NEAREST)
        dr.rectangle([x0 + 4, y0 + 4, x0 + cell_w - 5, y0 + cell_h - 5], outline=(80, 90, 110, 255))
        dr.text((x0 + 10, y0 + 8), f"{fn} ({m['w']}x{m['h']}) - {m.get('name','')}", fill=(255, 224, 120, 255))
        sheet.alpha_composite(im, (x0 + (cell_w - im.width) // 2, y0 + 28 + (cell_h - 36 - im.height) // 2))
    out_p = os.path.join(OUT_DIR, f"audit_indoors_{si // per_sheet + 1}.png")
    sheet.save(out_p)
    print("Saved:", out_p)
