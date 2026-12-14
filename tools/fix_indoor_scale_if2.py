import json
import os
from PIL import Image, ImageDraw

ROOT = r"F:\CritterClash"
IF2_GEN = r"D:\InfiniteFusion2\Graphics\Tilesets\indoor_general.png"
IF2_LAB = r"D:\InfiniteFusion2\Graphics\Tilesets\indoor_lab.png"
TILES_PNG = os.path.join(ROOT, "game", "art", "world", "tiles.png")
TILES_JSON = os.path.join(ROOT, "game", "world", "tiles.json")
OBJ_DIR = os.path.join(ROOT, "game", "art", "world")
MAPS_DIR = os.path.join(ROOT, "game", "world", "maps")

gen = Image.open(IF2_GEN).convert("RGBA")
lab_ts = Image.open(IF2_LAB).convert("RGBA")


def crop_trim(img, box):
    c = img.crop(box)
    bb = c.getbbox()
    return c.crop(bb) if bb else c


# 1) Update tiles.png & tiles.json:
#    - 2-tile house wall: house_wall_top ('U') + wall ('#')
#    - 2-tile lab wall:   lab_wall_top ('V') + lab_wall ('W')
#    - Seamless plush crimson carpet ('r' = rug) - NO boxy tile grid lines!
#    - Classic Pokemon red welcome mat ('m' = mat)
with open(TILES_JSON, "r", encoding="utf-8") as f:
    tj = json.load(f)
tiles_im = Image.open(TILES_PNG).convert("RGBA")
ts = int(tj.get("size", 16))

# Authentic IF2 2-tile house wall (smooth warm cream plaster upper + clean oak baseboard lower, no vertical stripe seam!)
house_wall_top = gen.crop((128, 2688, 160, 2720)).resize((ts, ts), Image.NEAREST)
house_wall_bot = gen.crop((128, 2720, 160, 2752)).resize((ts, ts), Image.NEAREST)
# Authentic IF2 2-tile lab wall (clean white upper + silver-gray lower trim)
lab_wall_top = lab_ts.crop((64, 2624, 96, 2656)).resize((ts, ts), Image.NEAREST)
lab_wall_bot = lab_ts.crop((64, 2656, 96, 2688)).resize((ts, ts), Image.NEAREST)

# Seamless plush crimson woven carpet (no jarring square borders on every 16x16 cell!)
rug_tile = Image.new("RGBA", (ts, ts), (164, 48, 56, 255))
dr = ImageDraw.Draw(rug_tile)
for y in range(ts):
    for x in range(ts):
        if (x + y) % 4 == 0:
            dr.point((x, y), fill=(178, 58, 66, 255))
        elif (x - y) % 4 == 0:
            dr.point((x, y), fill=(150, 42, 50, 255))

# Classic Pokemon red-and-cream welcome mat on neutral floor
mat_tile = gen.crop((32, 2304, 64, 2336)).resize((ts, ts), Image.NEAREST)


def set_tile(name, ch, solid, img):
    global tiles_im
    if name in tj["order"]:
        idx = tj["order"].index(name)
        tiles_im.paste(img, (idx * ts, 0))
    else:
        idx = len(tj["order"])
        tj["order"].append(name)
        new_im = Image.new("RGBA", ((idx + 1) * ts, ts), (0, 0, 0, 0))
        new_im.paste(tiles_im, (0, 0))
        new_im.paste(img, (idx * ts, 0))
        tiles_im = new_im
    if ch is not None:
        tj["legend"][ch] = [name, solid]


set_tile("wall", "#", True, house_wall_bot)
set_tile("house_wall_top", "U", True, house_wall_top)
set_tile("lab_wall", "W", True, lab_wall_bot)
set_tile("lab_wall_top", "V", True, lab_wall_top)
set_tile("rug", "r", False, rug_tile)
set_tile("mat", "m", False, mat_tile)

tiles_im.save(TILES_PNG)
with open(TILES_JSON, "w", encoding="utf-8") as f:
    json.dump(tj, f, indent=1)
print("Updated tiles.png (2-tile walls + seamless rug + classic mat):", tiles_im.size)

# 2) Proportional IF2 Indoor Furniture (calibrated directly to 19px player height & 16px tiles!)
# 2a) Classic Pokemon red twin bed (18x32 -> w=1, h=2)
bed_src = crop_trim(gen, (192, 6080, 256, 6176))
bed_im = bed_src.resize((18, 32), Image.NEAREST)
bed_im.save(os.path.join(OBJ_DIR, "bed.png"))

# 2b) Bookshelf (28x26 -> w=2, h=1, fits 100% inside the 32px 2-tile wall!)
bs_src = crop_trim(gen, (64, 4832, 128, 4896))
bs_im = bs_src.resize((28, 26), Image.NEAREST)
bs_im.save(os.path.join(OBJ_DIR, "bookshelf.png"))

# 2c) TV (24x22 -> w=2, h=1)
tv_im = Image.open(os.path.join(OBJ_DIR, "tv.png")).convert("RGBA").resize((24, 22), Image.NEAREST)
tv_im.save(os.path.join(OBJ_DIR, "tv.png"))

# 2d) Stove (26x24 -> w=2, h=1)
st_src = crop_trim(gen, (64, 4992, 128, 5056))
st_im = st_src.resize((26, 24), Image.NEAREST)
st_im.save(os.path.join(OBJ_DIR, "stove.png"))

# 2e) Fridge (16x24 -> w=1, h=1)
fr_src = crop_trim(gen, (192, 4992, 224, 5056))
fr_im = fr_src.resize((16, 24), Image.NEAREST)
fr_im.save(os.path.join(OBJ_DIR, "fridge.png"))

# 2f) Study desk (16x20 -> w=1, h=1)
dk_src = crop_trim(gen, (192, 4544, 224, 4608))
dk_im = dk_src.resize((16, 20), Image.NEAREST)
dk_im.save(os.path.join(OBJ_DIR, "study_desk.png"))

# 2g) Potted plant (14x20 -> w=1, h=1, matches 19px player!)
pl_src = crop_trim(gen, (64, 5184, 96, 5248))
pl_im = pl_src.resize((14, 20), Image.NEAREST)
pl_im.save(os.path.join(OBJ_DIR, "plant.png"))

# 2h) Sunlit Wall Window (16x16 -> w=1, h=1, sits cleanly on the 2-tile back wall!)
win_src = crop_trim(gen, (64, 3392, 96, 3424))
win_im = win_src.resize((16, 16), Image.NEAREST)
win_im.save(os.path.join(OBJ_DIR, "wall_window.png"))

print("Calibrated all indoor furniture to 19px player proportions.")


def load_map(name):
    p = os.path.join(MAPS_DIR, name + ".json")
    return p, json.load(open(p, encoding="utf-8"))


def save_map(p, m):
    with open(p, "w", encoding="utf-8") as f:
        json.dump(m, f, indent=1)


# 3) Apply 2-tile walls + clean Infinite Fusion layouts (preserving EVERY warp & NPC coordinate!)
# 3a) Player's Bedroom (farmhouse_loft.json, 10x8)
p, fl = load_map("farmhouse_loft")
fl["tiles"] = [
    "TUUUUUUUUT",
    "T########T",
    "TwwwwwwwwT",
    "TwwwwwwwwT",
    "TwwrrrrwwT",
    "TwwrrrrwST",
    "TwwwwwwwwT",
    "TTTTTTTTTT",
]
fl["objects"] = [
    {"sprite": "bed", "at": [1, 2], "w": 1, "h": 2},
    {
        "sprite": "bookshelf",
        "at": [2, 1],
        "w": 2,
        "h": 1,
        "interact": {
            "text": "Books about Pokémon, weather and farming. One is called 'Resonance for Beginners'."
        },
    },
    {"sprite": "tv", "at": [4, 1], "w": 2, "h": 1, "interact": {"scene": "tv"}},
    {"sprite": "study_desk", "at": [6, 1], "w": 1, "h": 1},
    {"sprite": "wall_window", "at": [8, 0], "w": 1, "h": 1},
    {"sprite": "plant", "at": [8, 2], "w": 1, "h": 1},
]
save_map(p, fl)

# 3b) Aunt Wren's Hearthstead (farmhouse_ground.json, 12x9)
p, fg = load_map("farmhouse_ground")
fg["tiles"] = [
    "TUUUUUUUUUUT",
    "T##########T",
    "TwwwwwwwwwST",
    "TwwwwwwwwwwT",
    "TwwwrrrrwwwT",
    "TwwwrrrrwwwT",
    "TwwwwwwwwwwT",
    "TwwwwwwwwwwT",
    "TTTTTmTTTTTT",
]
fg["objects"] = [
    {"sprite": "stove", "at": [1, 1], "w": 2, "h": 1},
    {"sprite": "fridge", "at": [3, 1], "w": 1, "h": 1},
    {"sprite": "tv", "at": [5, 1], "w": 2, "h": 1, "interact": {"scene": "tv"}},
    {"sprite": "bookshelf", "at": [7, 1], "w": 2, "h": 1},
    {"sprite": "wall_window", "at": [9, 0], "w": 1, "h": 1},
    {"sprite": "table", "at": [4, 4], "w": 2, "h": 1},
    {"sprite": "plant", "at": [1, 7], "w": 1, "h": 1},
    {"sprite": "plant", "at": [10, 7], "w": 1, "h": 1},
]
save_map(p, fg)

# 3c) Fernthatch Hut (cottage.json, 8x7)
p, cot = load_map("cottage")
cot["tiles"] = [
    "TUUUUUUT",
    "T######T",
    "TwwwwwwT",
    "TwrrrrwT",
    "TwrrrrwT",
    "TwwwwwwT",
    "TTTmTTTT",
]
cot["objects"] = [
    {"sprite": "bookshelf", "at": [1, 1], "w": 2, "h": 1},
    {"sprite": "wall_window", "at": [3, 0], "w": 1, "h": 1},
    {"sprite": "stove", "at": [5, 1], "w": 2, "h": 1},
    {"sprite": "table", "at": [3, 3], "w": 2, "h": 1},
    {"sprite": "plant", "at": [1, 5], "w": 1, "h": 1},
    {"sprite": "plant", "at": [6, 5], "w": 1, "h": 1},
]
save_map(p, cot)

# 3d) Prof. Valencius's Research Lab (lab.json, 14x10)
p, lab = load_map("lab")
lab["tiles"] = [
    "TVVVVVVVVVVVVT",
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
save_map(p, lab)
print("Updated farmhouse_loft, farmhouse_ground, cottage, and lab with 2-tile walls!")

# 4) Render 1:1 Scale Preview with the 19px Player standing inside all 4 rooms!
order, legend = tj["order"], tj["legend"]
pl_sheet = Image.open(os.path.join(OBJ_DIR, "player_a_walk.png")).convert("RGBA")
fw, fh = pl_sheet.width // 4, pl_sheet.height // 4
pl_fr = pl_sheet.crop((0, 0, fw, fh))
sc_p = 19.0 / float(fh)
pl_19 = pl_fr.resize((int(round(fw * sc_p)), int(round(fh * sc_p))), Image.NEAREST)


def render_with_player(m, player_tile, scale=3):
    W, H = m["w"], m["h"]
    c = Image.new("RGBA", (W * 16, H * 16), (20, 22, 28, 255))
    for y, row in enumerate(m["tiles"]):
        for x, ch in enumerate(row):
            if ch in legend:
                tn = legend[ch][0]
                if tn in order:
                    idx = order.index(tn)
                    c.paste(tiles_im.crop((idx * 16, 0, (idx + 1) * 16, 16)), (x * 16, y * 16))
    draws = []
    for o in m.get("objects", []):
        sp = Image.open(os.path.join(OBJ_DIR, o["sprite"] + ".png")).convert("RGBA")
        ox, oy = o["at"]
        ow, oh = o["w"], o["h"]
        draws.append(((oy + oh) * 16, ox * 16 + (ow * 16 - sp.width) // 2, (oy + oh) * 16 - sp.height, sp))
    for npc in m.get("npcs", []):
        if npc.get("hidden", False):
            continue
        sh = Image.open(os.path.join(OBJ_DIR, npc["sprite"] + "_walk.png")).convert("RGBA")
        nfw, nfh = sh.width // 4, sh.height // 4
        nfr = sh.crop((0, 0, nfw, nfh))
        nsc = 19.0 / float(nfh)
        nfr = nfr.resize((int(round(nfw * nsc)), int(round(nfh * nsc))), Image.NEAREST)
        nx, ny = npc["at"]
        draws.append(((ny + 1) * 16, nx * 16 + (16 - nfr.width) // 2, (ny + 1) * 16 - nfr.height, nfr))
    px, py = player_tile
    draws.append(((py + 1) * 16, px * 16 + (16 - pl_19.width) // 2, (py + 1) * 16 - pl_19.height, pl_19))
    draws.sort(key=lambda it: it[0])
    for _, x, y, sp in draws:
        c.alpha_composite(sp, (x, y))
    return c.resize((W * 16 * scale, H * 16 * scale), Image.NEAREST)


sheet = Image.new("RGBA", (1340, 1020), (24, 26, 34, 255))
dr = ImageDraw.Draw(sheet)
cells = [
    ("PLAYER BEDROOM (19px player vs 1x2 bed & 2-tile wall)", fl, (4, 3), (20, 36)),
    ("AUNT WREN'S HOUSE (19px player vs kitchen & table)", fg, (6, 5), (620, 36)),
    ("FERNTHATCH HUT (19px player)", cot, (3, 4), (20, 520)),
    ("PROF. VALENCIUS'S LAB (19px player vs starter counter)", lab, (7, 5), (620, 520)),
]
for title, md, pt, (x0, y0) in cells:
    dr.text((x0, y0 - 20), title, fill=(255, 224, 120, 255))
    im = render_with_player(md, pt, scale=3)
    if im.width > 680:
        im = render_with_player(md, pt, scale=2)
    sheet.alpha_composite(im, (x0, y0))

out_p = os.path.join(ROOT, "docs", "art_tests", "debug_interiors_scale.png")
sheet.save(out_p)
print("Saved 1:1 scale preview:", out_p)
