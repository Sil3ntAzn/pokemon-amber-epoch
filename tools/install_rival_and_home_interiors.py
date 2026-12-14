"""
1. Install 100% original Rival Rowan across showdown, portraits, and battle trainers.
2. Replace ALL 11 home & lab interior objects (bed, tv, bookshelf, plant, stove, table,
   lab_table, computer, machine, crate, sign) with authentic Infinite Fusion 2 pixel art,
   plus upgrade indoor floor & rug tiles in game/art/world/tiles.png!
"""
import glob, json, os
import numpy as np
from PIL import Image, ImageDraw
import sys
sys.path.insert(0, r"F:\CritterClash\tools")
from install_original_hero_art import remove_magenta_bg, crisp_fit, BRAIN_DIR, SHOW_DIR, PORT_DIR, TR_DIR, WORLD_DIR

INDOOR = Image.open(r"D:\InfiniteFusion2\Graphics\Tilesets\indoor_general.png").convert("RGBA")
TOWN = Image.open(r"D:\InfiniteFusion2\Graphics\Tilesets\town_small.png").convert("RGBA")
PREVIEW = r"F:\CritterClash\docs\art_tests\rival_and_home_interiors.png"


def crop_clean(src, box):
    c = src.crop(box)
    bb = c.getbbox()
    return c.crop(bb) if bb else c


def fit_world_prop(im, name):
    p = os.path.join(WORLD_DIR, f"{name}.png")
    tw, th = Image.open(p).size if os.path.exists(p) else (im.width // 2, im.height // 2)
    sc = min(tw / max(1, im.width), th / max(1, im.height))
    nw, nh = max(1, int(round(im.width * sc))), max(1, int(round(im.height * sc)))
    res = im.resize((nw, nh), Image.NEAREST)
    out = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    out.alpha_composite(res, ((tw - nw) // 2, th - nh))
    out.save(p)
    return out


# 1. Install 100% original Rival Rowan!
hits = sorted(glob.glob(os.path.join(BRAIN_DIR, "orig_rival_rowan*.jpg")) + glob.glob(os.path.join(BRAIN_DIR, "orig_rival_rowan*.png")))
rowan_show = None
if hits:
    clean = remove_magenta_bg(hits[-1])
    rowan_show = crisp_fit(clean, (180, 180), pad=6, crisp_outline=True)
    rowan_port = crisp_fit(clean, (144, 144), pad=4, crisp_outline=True)
    rowan_tr = crisp_fit(clean, (74, 74), pad=2, crisp_outline=True)
    rowan_show.save(os.path.join(SHOW_DIR, "rowan.png"))
    rowan_port.save(os.path.join(PORT_DIR, "rowan.png"))
    rowan_tr.save(os.path.join(TR_DIR, "rowan.png"))
    print("Installed 100% original Rival Rowan from", os.path.basename(hits[-1]))

# 2. Replace all 11 home & lab furniture sprites with authentic IF2 interior art!
PROPS = [
    ("bed",       INDOOR, (204, 5792, 256, 5888)),
    ("tv",        INDOOR, (160, 5120, 192, 5184)),
    ("bookshelf", INDOOR, (64,  4800, 128, 4928)),
    ("plant",     INDOOR, (64,  5184, 96,  5248)),
    ("stove",     INDOOR, (64,  4992, 128, 5056)),
    ("table",     INDOOR, (100, 6528, 190, 6624)),
    ("lab_table", INDOOR, (0,   6464, 124, 6528)),
    ("computer",  INDOOR, (128, 5312, 192, 5376)),
    ("machine",   INDOOR, (0,   5248, 64,  5344)),
    ("crate",     INDOOR, (0,   5440, 64,  5504)),
    ("sign",      TOWN,   (224, 5824, 256, 5888)),
]
p_thumbs = []
for name, src, box in PROPS:
    im = crop_clean(src, box)
    out = fit_world_prop(im, name)
    p_thumbs.append((name, out))
print(f"Installed {len(p_thumbs)} authentic IF2 home & lab interior props.")

# 3. Upgrade indoor 'floor' & 'rug' tiles directly inside game/art/world/tiles.png!
tiles_json = json.load(open(r"F:\CritterClash\game\world\tiles.json", encoding="utf-8"))
order = tiles_json["order"]
tiles_im = Image.open(r"F:\CritterClash\game\art\world\tiles.png").convert("RGBA")
if "floor" in order:
    idx = order.index("floor")
    wood = INDOOR.crop((64, 576, 96, 608)).resize((16, 16), Image.NEAREST)
    tiles_im.paste(wood, (idx * 16, 0))
if "rug" in order:
    idx = order.index("rug")
    rug = INDOOR.crop((144, 2200, 176, 2232)).resize((16, 16), Image.NEAREST)
    tiles_im.paste(rug, (idx * 16, 0))
tiles_im.save(r"F:\CritterClash\game\art\world\tiles.png")
print("Upgraded indoor floor & rug tiles in tiles.png.")

# 4. Preview contact sheet
sheet = Image.new("RGBA", (880, 260), (26, 28, 42, 255))
dr = ImageDraw.Draw(sheet)
if rowan_show:
    dr.rectangle([10, 10, 210, 250], fill=(34, 38, 54, 255), outline=(224, 178, 72, 255))
    sheet.alpha_composite(rowan_show, (20, 20))
    dr.text((34, 216), "Rival Rowan (original)", fill=(255, 228, 146, 255))
for i, (name, im) in enumerate(p_thumbs):
    x = 230 + (i % 6) * 106
    y = 14 + (i // 6) * 120
    dr.rectangle([x, y, x + 98, y + 110], fill=(40, 44, 62, 255), outline=(112, 118, 152, 255))
    sc = min(76 / max(1, im.width), 76 / max(1, im.height))
    nw, nh = max(1, int(im.width * sc)), max(1, int(im.height * sc))
    sheet.alpha_composite(im.resize((nw, nh), Image.NEAREST), (x + (98 - nw) // 2, y + 84 - nh))
    dr.text((x + 8, y + 90), name, fill=(235, 238, 252, 255))
sheet.save(PREVIEW)
print("Saved preview:", PREVIEW)
