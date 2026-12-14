import json
import os
from PIL import Image, ImageDraw

ROOT = r"F:\CritterClash"
IF2_LAB = r"D:\InfiniteFusion2\Graphics\Tilesets\indoor_lab.png"
TILES_PNG = os.path.join(ROOT, "game", "art", "world", "tiles.png")
TILES_JSON = os.path.join(ROOT, "game", "world", "tiles.json")
OBJ_DIR = os.path.join(ROOT, "game", "art", "world")
LAB_JSON = os.path.join(ROOT, "game", "world", "maps", "lab.json")
OUT_IMG = os.path.join(ROOT, "docs", "art_tests", "debug_lab.png")

lab_ts = Image.open(IF2_LAB).convert("RGBA")


def crop_trim(img, box):
    c = img.crop(box)
    bb = c.getbbox()
    return c.crop(bb) if bb else c


def draw_pokeball(draw, cx, cy, r=4):
    # Outer dark ring
    draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(28, 30, 38, 255))
    # Top red hemisphere
    draw.pieslice([cx - r + 1, cy - r + 1, cx + r - 1, cy + r - 1], 180, 360, fill=(228, 52, 52, 255))
    # Bottom white hemisphere
    draw.pieslice([cx - r + 1, cy - r + 1, cx + r - 1, cy + r - 1], 0, 180, fill=(244, 246, 252, 255))
    # Specular dot
    draw.point((cx - 1, cy - 2), fill=(255, 210, 210, 255))
    # Center black band
    draw.line([(cx - r + 1, cy), (cx + r - 1, cy)], fill=(28, 30, 38, 255), width=1)
    # Center white button
    draw.rectangle([cx - 1, cy - 1, cx + 1, cy + 1], fill=(28, 30, 38, 255))
    draw.point((cx, cy), fill=(255, 255, 255, 255))


# 1) Add lab_floor ('q') and lab_wall ('W') to tiles.png & tiles.json
with open(TILES_JSON, "r", encoding="utf-8") as f:
    tj = json.load(f)

tiles_im = Image.open(TILES_PNG).convert("RGBA")
tile_sz = int(tj.get("size", 16))

# Crisp white-and-blue tiled lab floor (indoor_lab.png y=64..96, x=192..224 -> 16x16)
lab_floor_tile = lab_ts.crop((192, 64, 224, 96)).resize((tile_sz, tile_sz), Image.NEAREST)
# Crisp white/silver lab wall panel (indoor_lab.png y=2624..2656, x=64..96 -> 16x16)
lab_wall_tile = lab_ts.crop((64, 2624, 96, 2656)).resize((tile_sz, tile_sz), Image.NEAREST)

def ensure_tile(name, ch, solid, tile_img):
    global tiles_im
    if name in tj["order"]:
        idx = tj["order"].index(name)
        tiles_im.paste(tile_img, (idx * tile_sz, 0))
    else:
        idx = len(tj["order"])
        tj["order"].append(name)
        new_im = Image.new("RGBA", ((idx + 1) * tile_sz, tile_sz), (0, 0, 0, 0))
        new_im.paste(tiles_im, (0, 0))
        new_im.paste(tile_img, (idx * tile_sz, 0))
        tiles_im = new_im
    tj["legend"][ch] = [name, solid]

ensure_tile("lab_floor", "q", False, lab_floor_tile)
ensure_tile("lab_wall", "W", True, lab_wall_tile)

tiles_im.save(TILES_PNG)
with open(TILES_JSON, "w", encoding="utf-8") as f:
    json.dump(tj, f, indent=1)
print("Updated tiles.png:", tiles_im.size, "total tiles:", len(tj["order"]))

# 2) Build authentic IF2 Lab Objects
# 2a) lab_table.png (64x22): Blue-and-white Pokemon Lab Starter Counter + 3 Poke Balls!
counter_src = crop_trim(lab_ts, (128, 6848, 224, 6912))  # sleek blue-and-white counter
lab_table = counter_src.resize((64, 20), Image.NEAREST)
canvas_tbl = Image.new("RGBA", (64, 22), (0, 0, 0, 0))
canvas_tbl.alpha_composite(lab_table, (0, 2))
d_tbl = ImageDraw.Draw(canvas_tbl)
# Subtle drop shadow under each Poke Ball + 3 iconic Starter Poke Balls neatly spaced
for bx in (18, 32, 46):
    d_tbl.ellipse([bx - 4, 9, bx + 4, 12], fill=(24, 48, 96, 110))
    draw_pokeball(d_tbl, bx, 7, r=4)
canvas_tbl.save(os.path.join(OBJ_DIR, "lab_table.png"))
print("Saved lab_table.png:", canvas_tbl.size)

# 2b) computer.png (32x28): Twin IF2 Research PCs (sized cleanly so never clipped at y=1!)
pc1 = crop_trim(lab_ts, (160, 5120, 192, 5184))
pc2 = crop_trim(lab_ts, (224, 5120, 256, 5184))
pc1_s = pc1.resize((15, 28), Image.NEAREST)
pc2_s = pc2.resize((15, 28), Image.NEAREST)
comp = Image.new("RGBA", (32, 28), (0, 0, 0, 0))
comp.alpha_composite(pc1_s, (0, 0))
comp.alpha_composite(pc2_s, (17, 0))
comp.save(os.path.join(OBJ_DIR, "computer.png"))
print("Saved computer.png:", comp.size)

# 2c) machine.png (48x36): Fossil / Amber DNA Chamber (cleanly scaled, unclipped!)
mach_src = crop_trim(lab_ts, (0, 5248, 64, 5344))
mach_s = mach_src.resize((36, 36), Image.NEAREST)
mach = Image.new("RGBA", (48, 36), (0, 0, 0, 0))
mach.alpha_composite(mach_s, (6, 0))
mach.save(os.path.join(OBJ_DIR, "machine.png"))
print("Saved machine.png:", mach.size)

# 2d) lab_terrarium.png (32x24): Glass Fossil/Plant Specimen Terrarium (replaces ugly crates!)
terr_src = crop_trim(lab_ts, (160, 5440, 256, 5504))
terr = terr_src.resize((32, 24), Image.NEAREST)
terr.save(os.path.join(OBJ_DIR, "lab_terrarium.png"))
print("Saved lab_terrarium.png:", terr.size)

# 3) Restructure lab.json into a clean, symmetrical Infinite Fusion-style Research Lab
with open(LAB_JSON, "r", encoding="utf-8") as f:
    lab = json.load(f)

lab["name"] = "Prof. Valencius's Research Lab"
lab["tiles"] = [
    "TTTTTTTTTTTTTT",
    "TWWWWWWWWWWWWT",
    "TqqqqqqqqqqqqT",
    "TqqqqqqqqqqqqT",
    "TqqqqqqqqqqqqT",
    "TqqqqqqqqqqqqT",
    "TqqqqqqqqqqqqT",
    "TqqqqqqqqqqqqT",
    "TqqqqqqqqqqqqT",
    "TTTTTTmmTTTTTT",
]
lab["objects"] = [
    # Back wall left: Research Bookshelves
    {"sprite": "bookshelf", "at": [1, 1], "w": 2, "h": 1},
    {"sprite": "bookshelf", "at": [3, 1], "w": 2, "h": 1},
    # Back wall center-right: Twin Research PC Terminals
    {"sprite": "computer", "at": [6, 1], "w": 2, "h": 1},
    # Back wall far-right: Fossil & Amber DNA Machine (placed at y=2 so full chamber is visible!)
    {"sprite": "machine", "at": [10, 2], "w": 3, "h": 1},
    # Center focal point: Blue-and-white Starter Table with 3 Poke Balls!
    {"sprite": "lab_table", "at": [5, 4], "w": 4, "h": 1, "interact": {"script": "lab_table"}},
    # Lower-left alcove: Glass Fossil/Specimen Terrarium + Potted Plant
    {"sprite": "lab_terrarium", "at": [1, 7], "w": 2, "h": 1},
    {"sprite": "plant", "at": [1, 5], "w": 1, "h": 1},
    # Lower-right alcove: Bookshelf + Potted Plant (symmetrical with left!)
    {"sprite": "bookshelf", "at": [11, 7], "w": 2, "h": 1},
    {"sprite": "plant", "at": [12, 5], "w": 1, "h": 1},
]

with open(LAB_JSON, "w", encoding="utf-8") as f:
    json.dump(lab, f, indent=1)
print("Updated lab.json successfully.")

# 4) Render debug_lab.png (4x zoom) including Professor Von Valencius to verify visually
W, H = lab["w"], lab["h"]
canvas = Image.new("RGBA", (W * 16, H * 16), (0, 0, 0, 255))
order = tj["order"]
legend = tj["legend"]

for y, row in enumerate(lab["tiles"]):
    for x, ch in enumerate(row):
        tname = legend[ch][0]
        idx = order.index(tname)
        tile = tiles_im.crop((idx * 16, 0, (idx + 1) * 16, 16))
        canvas.paste(tile, (x * 16, y * 16))

# Sort objects + NPCs by bottom-Y just like world.gd
draw_list = []
for obj in lab["objects"]:
    ox, oy = obj["at"]
    ow, oh = obj["w"], obj["h"]
    sp = Image.open(os.path.join(OBJ_DIR, obj["sprite"] + ".png")).convert("RGBA")
    px = ox * 16 + (ow * 16 - sp.width) // 2
    py = (oy + oh) * 16 - sp.height
    draw_list.append(((oy + oh) * 16, px, py, sp))

# Include Professor sprite at [7, 3]
prof_sheet = Image.open(os.path.join(ROOT, "game", "art", "world", "professor_walk.png")).convert("RGBA")
fw, fh = prof_sheet.width // 4, prof_sheet.height // 4
prof_frame = prof_sheet.crop((0, 0, fw, fh))
# Scale to ~22px tall as world.gd does
sc = 22.0 / float(fh)
prof_s = prof_frame.resize((int(round(fw * sc)), int(round(fh * sc))), Image.NEAREST)
draw_list.append((4 * 16, 7 * 16 + (16 - prof_s.width) // 2, 4 * 16 - prof_s.height, prof_s))

draw_list.sort(key=lambda it: it[0])
for _, px, py, sp in draw_list:
    canvas.alpha_composite(sp, (px, py))

canvas.resize((W * 16 * 4, H * 16 * 4), Image.NEAREST).save(OUT_IMG)
print("Rendered debug_lab.png:", (W * 16 * 4, H * 16 * 4))
