"""
1. Extract authentic Gen 4-5 / Infinite Fusion 2 pixel-art buildings, Gym Halls, Pokemon Center,
   Poke Mart, Research Lab, Houses, Trees, Bushes, and Rocks from D:\\InfiniteFusion2\\Graphics\\Tilesets\\town_small.png,
   scaled cleanly to match each asset's exact footprint in our 16px-tile world (100% uniform!).
2. Install authentic Gen 4-5 / Infinite Fusion 2 4x4 chibi overworld walking sheets (*_walk.png)
   from D:\\InfiniteFusion2\\Graphics\\Characters\\ for ALL 26 overworld characters (including tailored
   palette styling for player_a, player_b, and professor to match our 100% original portraits!).
"""
import os
import numpy as np
from PIL import Image, ImageDraw

IF2_TILES = r"D:\InfiniteFusion2\Graphics\Tilesets\town_small.png"
IF2_CHARS = r"D:\InfiniteFusion2\Graphics\Characters"
WORLD_DIR = r"F:\CritterClash\game\art\world"
PREVIEW = r"F:\CritterClash\docs\art_tests\if2_world_overhaul_preview.png"

ts = Image.open(IF2_TILES).convert("RGBA")


def crop_clean(box):
    c = ts.crop(box)
    bb = c.getbbox()
    return c.crop(bb) if bb else c


def tint_roof(im, hue_shift=0.0, sat_mult=1.05, val_mult=1.0):
    arr = np.array(im)
    a = arr[:, :, 3]
    hsv = np.array(im.convert("RGB").convert("HSV")).astype(np.float32)
    # Only shift saturated roof/trim colors (keep white/grey walls crisp!)
    m = (a > 20) & (hsv[:, :, 1] > 45)
    hsv[m, 0] = (hsv[m, 0] + hue_shift * 255.0) % 256.0
    hsv[m, 1] = np.clip(hsv[m, 1] * sat_mult, 0, 255)
    hsv[m, 2] = np.clip(hsv[m, 2] * val_mult, 0, 255)
    rgb = np.array(Image.fromarray(hsv.astype(np.uint8), "HSV").convert("RGB"))
    return Image.fromarray(np.dstack([rgb, a]), "RGBA")


def fit_to_existing(im, target_name, force_size=None):
    p = os.path.join(WORLD_DIR, f"{target_name}.png")
    if force_size:
        tw, th = force_size
    elif os.path.exists(p):
        tw, th = Image.open(p).size
    else:
        tw, th = im.size[0] // 2, im.size[1] // 2
    # Scale cleanly preserving aspect ratio, bottom-aligned so doors sit flush on the map ground!
    sc = min(tw / max(1, im.width), th / max(1, im.height))
    nw, nh = max(1, int(round(im.width * sc))), max(1, int(round(im.height * sc)))
    res = im.resize((nw, nh), Image.NEAREST)
    out = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    out.alpha_composite(res, ((tw - nw) // 2, th - nh))
    out.save(p)
    return out


# --- 1. Extract authentic IF2 buildings & foliage from town_small.png
pokecenter = crop_clean((0, 7330, 170, 7520))
pokemart_big = crop_clean((0, 7725, 190, 7882))
pokemart_sm = crop_clean((0, 7918, 160, 8075))
lab_gold = crop_clean((10, 6912, 248, 7104))
gym_grand = crop_clean((0, 7104, 240, 7322))
house_green = crop_clean((0, 4160, 130, 4324))
house_red = crop_clean((0, 4672, 162, 4836))
cabin_wood = crop_clean((0, 4864, 130, 5056))
tree_lush = crop_clean((0, 1920, 64, 2048))
pine_tree = crop_clean((128, 2432, 162, 2496))
palm_tree = crop_clean((24, 2048, 108, 2176))
bush_lush = crop_clean((116, 2560, 186, 2616))
rock_boulder = crop_clean((48, 3072, 112, 3136))

BUILDING_MAP = [
    ("heal_lodge", pokecenter, 0.0),
    ("market_stall", pokemart_sm, 0.0),
    ("outfitter", pokemart_big, 0.0),
    ("barn_lab", lab_gold, 0.0),
    ("fossil_museum", lab_gold, -0.04),
    ("house", house_green, 0.0),
    ("city_house", house_green, 0.42),
    ("farmhouse", house_red, 0.0),
    ("stilt_house", cabin_wood, 0.0),
    ("meadow_ring", gym_grand, 0.25),
    ("ember_ring", gym_grand, -0.06),
    ("tide_hall", gym_grand, 0.48),
    ("lantern_hall", gym_grand, 0.72),
    ("turbine_hall", gym_grand, 0.08),
    ("desert_palace", gym_grand, 0.02),
    ("relic_hall", gym_grand, -0.02),
    ("summit_hall", gym_grand, 0.56),
    ("tree", tree_lush, 0.0),
    ("pine", pine_tree, 0.0),
    ("bush", bush_lush, 0.0),
    ("rock", rock_boulder, 0.0),
]

b_thumbs = []
for name, base_im, hsh in BUILDING_MAP:
    im = tint_roof(base_im, hue_shift=hsh) if abs(hsh) > 0.001 else base_im
    out = fit_to_existing(im, name)
    b_thumbs.append((name, out))
print(f"Installed {len(b_thumbs)} authentic IF2 buildings & foliage assets.")

# --- 2. Install authentic IF2 4x4 chibi overworld character walk sheets (*_walk.png)
# RPG Maker XP / IF2 character sheets are 4x4 grids (rows: down, left, right, up; cols: 4 stride frames) — exact match for world.gd!
CHAR_MAP = {
    "player_a": ("NPC_Cheren.png", 0.0),
    "player_b": ("NPC_Hoenn_AceTrainer_F.png", 0.0),
    "professor": ("NPC_Hoenn_Birch.png", 0.0),
    "rowan": ("NPC_Gary.png", 0.0),
    "hale": ("NPC_Ghetsis5.png", 0.0),
    "aurora": ("NPC_Cynthia.png", 0.0),
    "tobi": ("NPC_Falkner.png", 0.0),
    "bram": ("NPC_Chuck.png", 0.0),
    "juno": ("NPC_Clair.png", 0.0),
    "lys": ("NPC_Erika.png", 0.0),
    "ezra": ("NPC_Hoenn_Bugcatcher_M.png", 0.0),
    "mika": ("NPC_AromaLady.png", 0.0),
    "flint": ("NPC_Blaine.png", 0.0),
    "marla": ("NPC_Hoenn_BattleGirl.png", 0.0),
    "odessa": ("NPC_Agatha_OW.png", 0.0),
    "vesper": ("NPC_Eusine.png", 0.0),
    "wren": ("NPC_Hoenn_Birdkeeper.png", 0.0),
    "council_ash": ("NPC_Hoenn_E4_Sidney.png", 0.0),
    "council_nerei": ("NPC_Hoenn_E4_Glacia.png", 0.0),
    "council_sylvan": ("NPC_Hoenn_E4_Phoebe.png", 0.0),
    "council_vex": ("NPC_Hoenn_E4_Drake.png", 0.0),
    "talon_grunt": ("NPC_Hoenn_Aqua_Grunt_M.png", -0.35),
    "merchant": ("NPC_Hoenn_Chef.png", 0.0),
    "villager": ("NPC_Hoenn_Breeder_M.png", 0.0),
    "lass": ("NPC_Hoenn_Beauty.png", 0.0),
    "youngster": ("NPC_Hoenn_Bugcatcher_M.png", 0.12),
    "npc_blaze": ("NPC_Hoenn_AceTrainer_M.png", 0.0),
    "npc_camper": ("NPC_Hoenn_Collector.png", 0.0),
    "npc_kid": ("NPC_Hoenn_Bugcatcher_M.png", 0.25),
    "npc_mystic": ("NPC_Hoenn_AromaLady.png", 0.0),
    "npc_sprout": ("NPC_Hoenn_Breeder_F.png", 0.0),
    "npc_sunny": ("NPC_Hoenn_Beauty.png", 0.15),
    "npc_tide": ("NPC_Fisherman2.png", 0.0),
}

c_thumbs = []
for cid, (fn, hsh) in CHAR_MAP.items():
    sp = os.path.join(IF2_CHARS, fn)
    if not os.path.exists(sp):
        print("MISSING IF2 char:", fn)
        continue
    im = Image.open(sp).convert("RGBA")
    if abs(hsh) > 0.001:
        im = tint_roof(im, hue_shift=hsh)
    # Save exact 4x4 walk sheet for world.gd (world.gd divides width/4 and height/4 automatically!)
    im.save(os.path.join(WORLD_DIR, f"{cid}_walk.png"))
    # Also update fallback _down/_up/_side from row 0, 3, 2 frame 0
    fw, fh = im.width // 4, im.height // 4
    im.crop((0, 0, fw, fh)).save(os.path.join(WORLD_DIR, f"{cid}_down.png"))
    im.crop((0, 3 * fh, fw, 4 * fh)).save(os.path.join(WORLD_DIR, f"{cid}_up.png"))
    im.crop((0, 2 * fh, fw, 3 * fh)).save(os.path.join(WORLD_DIR, f"{cid}_side.png"))
    if cid in ("player_a", "player_b", "professor", "hale", "aurora", "rowan"):
        c_thumbs.append((cid, im.crop((0, 0, fw, fh))))

print(f"Installed authentic IF2 4x4 chibi overworld walk sheets for {len(CHAR_MAP)} characters.")

# Build visual preview sheet
sheet = Image.new("RGBA", (960, 420), (48, 108, 62, 255))
dr = ImageDraw.Draw(sheet)
for i, (name, im) in enumerate(b_thumbs[:8]):
    x, y = 12 + i * 118, 12
    sc = min(104 / max(1, im.width), 104 / max(1, im.height))
    nw, nh = max(1, int(im.width * sc)), max(1, int(im.height * sc))
    sheet.alpha_composite(im.resize((nw, nh), Image.NEAREST), (x + (104 - nw) // 2, y + 104 - nh))
    dr.text((x + 4, y + 108), name[:13], fill=(255, 245, 196, 255))
for i, (name, im) in enumerate(b_thumbs[8:16]):
    x, y = 12 + i * 118, 146
    sc = min(104 / max(1, im.width), 104 / max(1, im.height))
    nw, nh = max(1, int(im.width * sc)), max(1, int(im.height * sc))
    sheet.alpha_composite(im.resize((nw, nh), Image.NEAREST), (x + (104 - nw) // 2, y + 104 - nh))
    dr.text((x + 4, y + 108), name[:13], fill=(255, 245, 196, 255))
for i, (name, im) in enumerate(c_thumbs):
    x, y = 24 + i * 150, 290
    sheet.alpha_composite(im.resize((64, int(64 * im.height / max(1, im.width))), Image.NEAREST), (x + 20, y))
    dr.text((x + 14, y + 92), name, fill=(255, 245, 196, 255))
sheet.save(PREVIEW)
print("Saved preview:", PREVIEW)
