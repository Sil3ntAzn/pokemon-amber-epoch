"""
Fix every visual issue spotted in debug_loft.png, debug_ground.png, and debug_hearthmoor.png:
1. Replace broken 'rug' tile & sandy diagonal 'floor' tile in tiles.png with crisp Gen 4-5
   horizontal honey-oak wood floorboards and a seamless crimson-and-gold woven carpet!
2. Replace 'table.png' with a clean shaded Gen 4-5 wooden dining table (no floating pixels!).
3. Fit 'bookshelf.png' cleanly to 32x34 so it sits flush against the bedroom/house wall!
4. Replace harsh old 'windmill.png' with a clean Gen 4-5 / IF2-palette stone & timber windmill!
5. Resize 'farmhouse.png' (96px wide) and 'house.png' (80px wide) cleanly to fill their exact
   map footprints so doors align flush with the town paths!
"""
import json, os
import numpy as np
from PIL import Image, ImageDraw

ROOT = r"F:\CritterClash\game"
WORLD_DIR = os.path.join(ROOT, "art", "world")
TILES_PNG = os.path.join(WORLD_DIR, "tiles.png")
TOWN = Image.open(r"D:\InfiniteFusion2\Graphics\Tilesets\town_small.png").convert("RGBA")
INDOOR = Image.open(r"D:\InfiniteFusion2\Graphics\Tilesets\indoor_general.png").convert("RGBA")

# 1. Fix 'floor', 'rug', and 'mat' in tiles.png (clean Gen 4-5 horizontal oak planks + seamless crimson rug!)
td = json.load(open(os.path.join(ROOT, "world", "tiles.json"), encoding="utf-8"))
order = td["order"]
tiles_im = Image.open(TILES_PNG).convert("RGBA")

# Clean Gen 4-5 honey-oak horizontal wood floorboards (16x16)
floor = Image.new("RGBA", (16, 16), (218, 178, 122, 255))
fd = ImageDraw.Draw(floor)
for y in range(0, 16, 4):
    fd.line([(0, y), (15, y)], fill=(172, 130, 82, 255))       # plank seam
    fd.line([(0, y + 1), (15, y + 1)], fill=(232, 196, 142, 255))  # top highlight
    fd.line([(0, y + 3), (15, y + 3)], fill=(202, 162, 108, 255))  # lower tone
    # Staggered vertical plank joints
    jx = 5 if (y // 4) % 2 == 0 else 12
    fd.line([(jx, y + 1), (jx, y + 3)], fill=(178, 136, 88, 255))
if "floor" in order:
    tiles_im.paste(floor, (order.index("floor") * 16, 0))

# Seamless rich crimson & warm-gold Pokémon bedroom rug (16x16, zero glitch edges!)
rug = Image.new("RGBA", (16, 16), (178, 56, 62, 255))
rd = ImageDraw.Draw(rug)
rd.rectangle([0, 0, 15, 15], outline=(138, 38, 46, 255))
rd.rectangle([1, 1, 14, 14], outline=(228, 186, 98, 255))
rd.rectangle([3, 3, 12, 12], fill=(192, 68, 72, 255))
rd.point((7, 7), fill=(242, 206, 122, 255))
rd.point((8, 7), fill=(242, 206, 122, 255))
rd.point((7, 8), fill=(242, 206, 122, 255))
rd.point((8, 8), fill=(242, 206, 122, 255))
if "rug" in order:
    tiles_im.paste(rug, (order.index("rug") * 16, 0))

# Clean warm welcome mat on oak floor
mat = floor.copy()
md = ImageDraw.Draw(mat)
md.rectangle([2, 4, 13, 12], fill=(64, 118, 186, 255), outline=(36, 64, 112, 255))
md.rectangle([3, 5, 12, 11], outline=(126, 178, 232, 255))
if "mat" in order:
    tiles_im.paste(mat, (order.index("mat") * 16, 0))

tiles_im.save(TILES_PNG)
print("Fixed floor, rug, and mat tiles in tiles.png.")

# 2. Clean Gen 4-5 wooden dining table (34x26, zero floating artifacts!)
tbl = Image.new("RGBA", (34, 26), (0, 0, 0, 0))
d = ImageDraw.Draw(tbl)
# Cast shadow
d.rectangle([2, 21, 32, 25], fill=(24, 18, 16, 90))
# Four table legs
for lx in [4, 27]:
    d.rectangle([lx, 15, lx + 3, 23], fill=(124, 82, 48, 255), outline=(42, 26, 18, 255))
# Tabletop with clean oak bevel & white table runner
d.rectangle([1, 3, 32, 17], fill=(178, 128, 74, 255), outline=(42, 26, 18, 255))
d.rectangle([2, 4, 31, 14], fill=(208, 158, 98, 255))
d.rectangle([3, 5, 30, 7], fill=(228, 184, 124, 255))
# Cozy cream cloth runner & teacup
d.rectangle([12, 4, 21, 16], fill=(242, 234, 214, 255))
d.line([(12, 4), (12, 16)], fill=(198, 184, 156, 255))
d.line([(21, 4), (21, 16)], fill=(198, 184, 156, 255))
d.rectangle([15, 8, 18, 11], fill=(232, 92, 82, 255), outline=(64, 32, 28, 255))
tbl.save(os.path.join(WORLD_DIR, "table.png"))

# 3. Clean bookshelf height (32x34 so it sits neatly against the wall!)
bs = INDOOR.crop((64, 4800, 128, 4928))
bb = bs.getbbox()
if bb:
    bs = bs.crop(bb)
bs_fit = bs.resize((30, 34), Image.NEAREST)
bs_fit.save(os.path.join(WORLD_DIR, "bookshelf.png"))

# 4. Crisp Gen 4-5 / IF2-palette Stone & Timber Windmill (68x86, soft clean shading matching Fernhollow!)
wm = Image.new("RGBA", (68, 86), (0, 0, 0, 0))
d = ImageDraw.Draw(wm)
# Soft ground shadow
d.ellipse([10, 76, 58, 85], fill=(20, 32, 24, 95))
# Tapered stone & cream-plaster tower body
d.polygon([(14, 80), (20, 26), (48, 26), (54, 80)], fill=(228, 218, 196, 255), outline=(44, 36, 34, 255))
# Stone foundation band
d.polygon([(14, 80), (16, 66), (52, 66), (54, 80)], fill=(158, 154, 148, 255), outline=(44, 36, 34, 255))
d.line([(16, 73), (52, 73)], fill=(116, 112, 108, 255))
# Timber crossbeams
d.line([(18, 46), (50, 46)], fill=(138, 94, 58, 255), width=2)
# Terracotta shingled conical roof (matching farmhouse!)
d.polygon([(16, 30), (34, 10), (52, 30)], fill=(196, 86, 62, 255), outline=(44, 28, 26, 255))
d.polygon([(20, 28), (34, 14), (48, 28)], fill=(218, 112, 82, 255))
# Door & cozy blue-paned window
d.rectangle([28, 66, 40, 80], fill=(124, 78, 48, 255), outline=(44, 28, 24, 255))
d.rectangle([30, 50, 38, 58], fill=(136, 198, 232, 255), outline=(44, 36, 34, 255))
d.line([(34, 50), (34, 58)], fill=(228, 224, 214, 255))
# 4 crisp timber & cream-canvas windmill sails (diagonal X centered at 34, 30)
cx, cy = 34, 30
for sx, sy in [(-1, -1), (1, -1), (1, 1), (-1, 1)]:
    ex, ey = cx + sx * 24, cy + sy * 22
    # Cream canvas sail blade
    px, py = -sy * 6, sx * 6
    poly = [(cx + sx * 5, cy + sy * 5), (ex, ey), (ex + px, ey + py), (cx + sx * 5 + px, cy + sy * 5 + py)]
    d.polygon(poly, fill=(244, 236, 214, 255), outline=(74, 54, 42, 255))
    # Wooden spar
    d.line([(cx, cy), (ex, ey)], fill=(132, 86, 52, 255), width=3)
# Central wooden hub
d.ellipse([cx - 5, cy - 5, cx + 5, cy + 5], fill=(164, 112, 66, 255), outline=(44, 28, 24, 255))
wm.save(os.path.join(WORLD_DIR, "windmill.png"))

# 5. Resize farmhouse (96px wide) & house (80px wide) to fill their exact map footprints cleanly!
fh = TOWN.crop((0, 4672, 162, 4836))
fh = fh.crop(fh.getbbox())
fh_fit = fh.resize((96, int(round(96 * fh.height / fh.width))), Image.NEAREST)
fh_fit.save(os.path.join(WORLD_DIR, "farmhouse.png"))

hs = TOWN.crop((0, 4160, 130, 4324))
hs = hs.crop(hs.getbbox())
hs_fit = hs.resize((80, int(round(80 * hs.height / hs.width))), Image.NEAREST)
hs_fit.save(os.path.join(WORLD_DIR, "house.png"))

print("Fixed table, bookshelf, windmill, farmhouse (96w), and house (80w).")
