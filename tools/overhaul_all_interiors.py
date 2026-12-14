import json
import os
from PIL import Image, ImageDraw

ROOT = r"F:\CritterClash"
IF2_GEN = r"D:\InfiniteFusion2\Graphics\Tilesets\indoor_general.png"
OBJ_DIR = os.path.join(ROOT, "game", "art", "world")
MAPS_DIR = os.path.join(ROOT, "game", "world", "maps")

gen = Image.open(IF2_GEN).convert("RGBA")


def crop_trim(img, box):
    c = img.crop(box)
    bb = c.getbbox()
    return c.crop(bb) if bb else c


# 1) Fix tv.png (28x24): Classic cozy Pokemon house TV on a wooden stand (replaces futuristic arcade kiosk!)
tv = Image.new("RGBA", (28, 24), (0, 0, 0, 0))
d = ImageDraw.Draw(tv)
# Subtle floor shadow
d.rectangle([3, 21, 24, 23], fill=(20, 18, 24, 95))
# Wooden TV stand
d.rectangle([3, 15, 24, 21], fill=(120, 74, 42, 255), outline=(56, 32, 18, 255))
d.rectangle([5, 17, 12, 19], fill=(92, 54, 30, 255))
d.rectangle([15, 17, 22, 19], fill=(92, 54, 30, 255))
# TV body (classic dark charcoal bezel)
d.rectangle([2, 2, 25, 16], fill=(48, 54, 68, 255), outline=(24, 26, 34, 255))
# Top bezel highlight
d.line([(3, 3), (24, 3)], fill=(84, 94, 114, 255))
# Glowing cyan-blue TV screen with subtle broadcast scene
d.rectangle([4, 4, 21, 14], fill=(96, 178, 224, 255), outline=(28, 36, 52, 255))
d.rectangle([5, 5, 20, 9], fill=(142, 212, 246, 255))
d.rectangle([5, 10, 20, 13], fill=(78, 164, 104, 255))
# Screen specular diagonal glint
d.line([(6, 6), (9, 6)], fill=(235, 250, 255, 255))
d.point((6, 7), fill=(235, 250, 255, 255))
# Right-side power LED & speaker grille
d.point((23, 13), fill=(80, 232, 120, 255))
d.line([(23, 6), (23, 10)], fill=(30, 34, 44, 255))
# Tiny rabbit-ear antenna on top
d.line([(12, 2), (9, 0)], fill=(68, 74, 88, 255))
d.line([(15, 2), (18, 0)], fill=(68, 74, 88, 255))
tv.save(os.path.join(OBJ_DIR, "tv.png"))
print("Saved clean tv.png:", tv.size)

# 2) Fix crate.png (16x16): Clean IF2 wooden crate (removes stray gray pixel artifact!)
crate_src = crop_trim(gen, (0, 5440, 32, 5472))
crate_im = crate_src.resize((16, 16), Image.NEAREST)
crate_im.save(os.path.join(OBJ_DIR, "crate.png"))
print("Saved clean crate.png:", crate_im.size)

# 3) New authentic IF2 house props: fridge.png (16x26), study_desk.png (16x22)
fridge_src = crop_trim(gen, (192, 4992, 224, 5056))
fridge_im = fridge_src.resize((16, 26), Image.NEAREST)
fridge_im.save(os.path.join(OBJ_DIR, "fridge.png"))
print("Saved fridge.png:", fridge_im.size)

desk_src = crop_trim(gen, (192, 4544, 224, 4608))
desk_im = desk_src.resize((16, 22), Image.NEAREST)
desk_im.save(os.path.join(OBJ_DIR, "study_desk.png"))
print("Saved study_desk.png:", desk_im.size)


def load_map(name):
    p = os.path.join(MAPS_DIR, name + ".json")
    with open(p, "r", encoding="utf-8") as f:
        return p, json.load(f)


def save_map(p, m):
    with open(p, "w", encoding="utf-8") as f:
        json.dump(m, f, indent=1)


# 4) Restructure farmhouse_ground.json (Aunt Wren's Hearthstead, 12x9)
# Keep warps ([10,2] stairs, [5,8] door) and NPC wren ([3,4]) intact!
p, fg = load_map("farmhouse_ground")
fg["objects"] = [
    {"sprite": "stove", "at": [1, 1], "w": 2, "h": 1},
    {"sprite": "fridge", "at": [3, 1], "w": 1, "h": 1},
    {"sprite": "tv", "at": [5, 1], "w": 2, "h": 1, "interact": {"scene": "tv"}},
    {"sprite": "bookshelf", "at": [7, 1], "w": 2, "h": 1},
    {"sprite": "table", "at": [4, 4], "w": 2, "h": 1},
    {"sprite": "plant", "at": [1, 7], "w": 1, "h": 1},
    {"sprite": "plant", "at": [10, 7], "w": 1, "h": 1},
]
fg["tiles"] = [
    "TTTTTTTTTTTT",
    "T##########T",
    "TwwwwwwwwwST",
    "TwwwwwwwwwwT",
    "TwwwrrrrwwwT",
    "TwwwrrrrwwwT",
    "TwwwwwwwwwwT",
    "TwwwwwwwwwwT",
    "TTTTTmTTTTTT",
]
save_map(p, fg)
print("Updated farmhouse_ground.json")

# 5) Restructure farmhouse_loft.json (Player's Bedroom / Thatchbeam Loft, 10x8)
# Keep warp ([8,5] stairs) intact!
p, fl = load_map("farmhouse_loft")
fl["objects"] = [
    {"sprite": "bed", "at": [1, 2], "w": 2, "h": 2},
    {
        "sprite": "bookshelf",
        "at": [3, 1],
        "w": 2,
        "h": 1,
        "interact": {
            "text": "Books about Pokémon, weather and farming. One is called 'Resonance for Beginners'."
        },
    },
    {"sprite": "tv", "at": [5, 1], "w": 2, "h": 1, "interact": {"scene": "tv"}},
    {"sprite": "study_desk", "at": [7, 1], "w": 1, "h": 1},
    {"sprite": "plant", "at": [8, 2], "w": 1, "h": 1},
]
fl["tiles"] = [
    "TTTTTTTTTT",
    "T########T",
    "TwwwwwwwwT",
    "TwwwwwwwwT",
    "TwwrrrwwwT",
    "TwwrrrwwST",
    "TwwwwwwwwT",
    "TTTTTTTTTT",
]
save_map(p, fl)
print("Updated farmhouse_loft.json")

# 6) Restructure cottage.json (Fernthatch Hut, 8x7)
# Keep warp ([3,6]) and NPC granny ([5,3]) intact!
p, cot = load_map("cottage")
cot["objects"] = [
    {"sprite": "bookshelf", "at": [1, 1], "w": 2, "h": 1},
    {"sprite": "stove", "at": [5, 1], "w": 2, "h": 1},
    {"sprite": "table", "at": [3, 3], "w": 2, "h": 1},
    {"sprite": "plant", "at": [1, 5], "w": 1, "h": 1},
    {"sprite": "plant", "at": [6, 5], "w": 1, "h": 1},
]
cot["tiles"] = [
    "TTTTTTTT",
    "T######T",
    "TwwwwwwT",
    "TwrrrrwT",
    "TwrrrrwT",
    "TwwwwwwT",
    "TTTmTTTT",
]
save_map(p, cot)
print("Updated cottage.json")

# 7) Polish accord_archive.json (add symmetrical side bookshelves & plants without touching NPC/warps)
p, aa = load_map("accord_archive")
existing_at = {tuple(o["at"]) for o in aa["objects"]}
for extra in [
    {"sprite": "bookshelf", "at": [1, 5], "w": 2, "h": 1},
    {"sprite": "bookshelf", "at": [13, 5], "w": 2, "h": 1},
    {"sprite": "plant", "at": [1, 11], "w": 1, "h": 1},
    {"sprite": "plant", "at": [14, 11], "w": 1, "h": 1},
]:
    if tuple(extra["at"]) not in existing_at:
        aa["objects"].append(extra)
save_map(p, aa)
print("Updated accord_archive.json")

# 8) Add grand crimson carpet runner & symmetrical side plants to empty League/Gym halls
def add_hall_runner(name, runner_cols, y_start, y_end, plant_coords):
    p, m = load_map(name)
    rows = [list(r) for r in m["tiles"]]
    for y in range(y_start, y_end + 1):
        for x in runner_cols:
            if rows[y][x] in ("s", "b", "M", "p", "w"):
                rows[y][x] = "r"
    m["tiles"] = ["".join(r) for r in rows]
    existing_at = {tuple(o["at"]) for o in m.get("objects", [])}
    for px, py in plant_coords:
        if (px, py) not in existing_at:
            m.setdefault("objects", []).append({"sprite": "plant", "at": [px, py], "w": 1, "h": 1})
    save_map(p, m)
    print(f"Updated {name}.json")

add_hall_runner("champion_room", [7, 8], 4, 12, [(2, 3), (13, 3), (2, 8), (13, 8), (2, 12), (13, 12)])
add_hall_runner("council_hall", [9, 10], 3, 16, [(2, 3), (17, 3), (2, 16), (17, 16)])
add_hall_runner("summit_hall", [7, 8], 5, 16, [(2, 3), (13, 3), (2, 15), (13, 15)])
add_hall_runner("relic_hall", [7, 8], 5, 16, [(2, 3), (13, 3), (2, 15), (13, 15)])
add_hall_runner("turbine_hall_in", [7, 8], 4, 16, [(2, 3), (13, 3), (2, 15), (13, 15)])
