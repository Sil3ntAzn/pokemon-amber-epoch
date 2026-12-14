import json
import os
from PIL import Image, ImageDraw

ROOT = r"F:\CritterClash"
OBJ_DIR = os.path.join(ROOT, "game", "art", "world")
CRIT_DIR = os.path.join(ROOT, "game", "art", "critters")
MAPS_DIR = os.path.join(ROOT, "game", "world", "maps")
SCRIPTS_PATH = os.path.join(ROOT, "game", "world", "scripts.json")
TILES_JSON = os.path.join(ROOT, "game", "world", "tiles.json")
TILES_PNG = os.path.join(ROOT, "game", "art", "world", "tiles.png")


def make_monolith(base_col, hi_col, dark_col, glow_col, glow_hi, shape="pillar"):
    im = Image.new("RGBA", (32, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # Ground shadow
    d.ellipse([4, 40, 27, 47], fill=(12, 14, 20, 110))
    if shape == "crystal":
        # Jagged crystalline spire
        poly = [(16, 2), (24, 14), (26, 38), (22, 44), (10, 44), (6, 38), (8, 14)]
        d.polygon(poly, fill=base_col, outline=dark_col)
        d.polygon([(16, 4), (22, 15), (21, 38), (16, 42)], fill=hi_col)
        # Inner luminous core facet
        d.polygon([(16, 10), (20, 22), (16, 34), (12, 22)], fill=glow_col)
        d.polygon([(16, 14), (18, 22), (16, 28), (14, 22)], fill=glow_hi)
        # Side mini-crystals
        d.polygon([(5, 24), (10, 30), (9, 43), (4, 40)], fill=hi_col, outline=dark_col)
        d.polygon([(27, 24), (22, 30), (23, 43), (28, 40)], fill=base_col, outline=dark_col)
    else:
        # Carved ancient monolith / obelisk
        d.rectangle([7, 36, 24, 44], fill=dark_col, outline=(18, 18, 24, 255))
        d.rectangle([9, 10, 22, 37], fill=base_col, outline=dark_col)
        d.polygon([(16, 2), (23, 11), (8, 11)], fill=hi_col, outline=dark_col)
        # Left bevel highlight
        d.rectangle([10, 12, 13, 35], fill=hi_col)
        # Glowing carved runes / energy core
        d.rectangle([14, 14, 17, 32], fill=glow_col)
        d.rectangle([15, 16, 16, 28], fill=glow_hi)
        d.ellipse([12, 7, 19, 13], fill=glow_col, outline=dark_col)
        d.point((15, 9), fill=glow_hi)
    return im


def make_shrine(glow_col, glow_hi, stone_col, dark_col):
    im = Image.new("RGBA", (32, 36), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.ellipse([2, 26, 29, 35], fill=(12, 14, 22, 120))
    # Tiered ancient pedestal
    d.rectangle([4, 22, 27, 31], fill=stone_col, outline=dark_col)
    d.rectangle([7, 16, 24, 23], fill=stone_col, outline=dark_col)
    # Glowing relic crystal floating above pedestal
    d.ellipse([8, 4, 23, 19], fill=(glow_col[0], glow_col[1], glow_col[2], 120))
    d.polygon([(16, 3), (22, 11), (16, 19), (10, 11)], fill=glow_col, outline=dark_col)
    d.polygon([(16, 6), (19, 11), (16, 15), (13, 11)], fill=glow_hi)
    return im


def make_legend_shrine(crit_id, aura_col, pedestal_col):
    im = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    # Radiant ground altar ring
    d.ellipse([4, 32, 43, 46], fill=(aura_col[0], aura_col[1], aura_col[2], 95), outline=pedestal_col)
    d.ellipse([10, 35, 37, 44], fill=pedestal_col, outline=(28, 24, 34, 255))
    # First frame of the Legendary's idle sprite hovering above altar!
    sheet_p = os.path.join(CRIT_DIR, f"{crit_id}_idle.png")
    sh = Image.open(sheet_p).convert("RGBA")
    # Idle strips are horizontal frames (square cells)
    fw = sh.height
    fr = sh.crop((0, 0, fw, fw))
    bb = fr.getbbox()
    if bb:
        fr = fr.crop(bb)
    sc = min(40.0 / fr.width, 38.0 / fr.height)
    nw, nh = max(1, int(round(fr.width * sc))), max(1, int(round(fr.height * sc)))
    fr_s = fr.resize((nw, nh), Image.NEAREST)
    im.alpha_composite(fr_s, ((48 - nw) // 2, 40 - nh))
    return im


# 1) Save all 9 Legendary Sanctum sprites
make_monolith((92, 74, 62, 255), (132, 108, 86, 255), (44, 34, 28, 255), (242, 168, 44, 255), (255, 236, 152, 255), "pillar").save(os.path.join(OBJ_DIR, "amber_pillar_statue.png"))
make_monolith((96, 186, 224, 255), (164, 228, 252, 255), (42, 86, 124, 255), (180, 244, 255, 255), (255, 255, 255, 255), "crystal").save(os.path.join(OBJ_DIR, "glacial_spire.png"))
make_monolith((54, 60, 78, 255), (86, 94, 118, 255), (26, 28, 40, 255), (255, 212, 54, 255), (255, 250, 190, 255), "pillar").save(os.path.join(OBJ_DIR, "storm_obelisk.png"))
make_monolith((126, 96, 178, 255), (192, 156, 236, 255), (56, 38, 92, 255), (124, 246, 192, 255), (235, 255, 248, 255), "crystal").save(os.path.join(OBJ_DIR, "astral_crystal.png"))

make_shrine((245, 168, 42), (255, 242, 168), (112, 92, 74, 255), (48, 36, 28, 255)).save(os.path.join(OBJ_DIR, "fossil_shrine_amber.png"))
make_shrine((96, 216, 255), (235, 252, 255), (138, 174, 204, 255), (44, 72, 102, 255)).save(os.path.join(OBJ_DIR, "fossil_shrine_ice.png"))
make_shrine((255, 216, 56), (255, 252, 198), (74, 80, 102, 255), (30, 34, 48, 255)).save(os.path.join(OBJ_DIR, "fossil_shrine_storm.png"))

make_legend_shrine("amberquaza", (255, 184, 64), (218, 162, 56, 255)).save(os.path.join(OBJ_DIR, "solaryx_statue.png"))
make_legend_shrine("ambervoir", (125, 255, 178), (168, 142, 212, 255)).save(os.path.join(OBJ_DIR, "sylveris_statue.png"))
print("Created all 9 Legendary Sanctum sprites.")

# 2) Enhance the 3 Fossil Legendary Biomes (tunnel6_2, rime_bay, lightning_grove)
def enhance_fossil_map(map_name, old_script, new_shrine_sprite, pillar_sprite, pillar_coords):
    p = os.path.join(MAPS_DIR, map_name + ".json")
    m = json.load(open(p, encoding="utf-8"))
    for o in m.get("objects", []):
        if isinstance(o.get("interact"), dict) and o["interact"].get("script") == old_script:
            o["sprite"] = new_shrine_sprite
    existing = {tuple(o["at"]) for o in m.get("objects", [])}
    for px, py in pillar_coords:
        if (px, py) not in existing:
            m["objects"].append({"sprite": pillar_sprite, "at": [px, py], "w": 2, "h": 1})
    with open(p, "w", encoding="utf-8") as f:
        json.dump(m, f, indent=1)
    print(f"Enhanced {map_name}.json with {new_shrine_sprite} + {len(pillar_coords)}x {pillar_sprite}")

enhance_fossil_map("tunnel6_2", "legend_aeonyx", "fossil_shrine_amber", "amber_pillar_statue", [(9, 8), (14, 8), (9, 12), (14, 12)])
enhance_fossil_map("rime_bay", "legend_cryodon", "fossil_shrine_ice", "glacial_spire", [(7, 9), (12, 9), (7, 13), (12, 13)])
enhance_fossil_map("lightning_grove", "legend_voltaptera", "fossil_shrine_storm", "storm_obelisk", [(9, 5), (14, 5), (9, 9), (14, 9)])

# 3) Create 2 Brand-New Epic Playable Sanctum Biomes: sanctum_solaryx.json & sanctum_sylveris.json
sanctum_solaryx = {
    "id": "sanctum_solaryx",
    "name": "Worldhearth Sky Pillar",
    "w": 16,
    "h": 20,
    "outdoor": True,
    "music": "music_legend",
    "battle_bg": {"default": "amber_pillar"},
    "region": "kindle",
    "objects": [
        {"sprite": "solaryx_statue", "at": [7, 3], "w": 2, "h": 1, "interact": {"script": "legend_solaryx"}, "hide_flag": "caught_solaryx"},
        {"sprite": "amber_pillar_statue", "at": [3, 4], "w": 2, "h": 1},
        {"sprite": "amber_pillar_statue", "at": [11, 4], "w": 2, "h": 1},
        {"sprite": "amber_pillar_statue", "at": [4, 9], "w": 2, "h": 1},
        {"sprite": "amber_pillar_statue", "at": [10, 9], "w": 2, "h": 1},
        {"sprite": "amber_pillar_statue", "at": [4, 14], "w": 2, "h": 1},
        {"sprite": "amber_pillar_statue", "at": [10, 14], "w": 2, "h": 1},
    ],
    "warps": [
        {"at": [7, 19], "to": "hearthmoor", "pos": [14, 12], "facing": "down"},
        {"at": [8, 19], "to": "hearthmoor", "pos": [14, 12], "facing": "down"},
    ],
    "npcs": [],
    "trainers": [],
    "triggers": [],
    "signs": [],
    "auto": [],
    "tiles": [
        "LLLLLLLLLLLLLLLL",
        "LLbbbbbbbbbbbbLL",
        "LLbbssssssssbbLL",
        "LLbbsrrrrrrsbbLL",
        "LLbbsrrrrrrsbbLL",
        "LLbbsrrrrrrsbbLL",
        "LLbbssssssssbbLL",
        "LLLLbbsrrsbbLLLL",
        "LLLLbbsrrsbbLLLL",
        "LLLbbbsrrsbbbLLL",
        "LLLbbbsrrsbbbLLL",
        "LLLLbbsrrsbbLLLL",
        "LLLLbbsrrsbbLLLL",
        "LLLbbbsrrsbbbLLL",
        "LLLbbbsrrsbbbLLL",
        "LLLLbbsrrsbbLLLL",
        "LLLLbbsrrsbbLLLL",
        "LLLLbbsrrsbbLLLL",
        "LLLLbbssssbbLLLL",
        "LLLLLLbmmbLLLLLL",
    ],
}

sanctum_sylveris = {
    "id": "sanctum_sylveris",
    "name": "Primeval Astral Canopy",
    "w": 16,
    "h": 20,
    "outdoor": True,
    "music": "music_legend",
    "battle_bg": {"default": "amber_pillar"},
    "region": "kindle",
    "objects": [
        {"sprite": "sylveris_statue", "at": [7, 3], "w": 2, "h": 1, "interact": {"script": "legend_sylveris"}, "hide_flag": "caught_sylveris"},
        {"sprite": "astral_crystal", "at": [3, 4], "w": 2, "h": 1},
        {"sprite": "astral_crystal", "at": [11, 4], "w": 2, "h": 1},
        {"sprite": "astral_crystal", "at": [4, 9], "w": 2, "h": 1},
        {"sprite": "astral_crystal", "at": [10, 9], "w": 2, "h": 1},
        {"sprite": "astral_crystal", "at": [4, 14], "w": 2, "h": 1},
        {"sprite": "astral_crystal", "at": [10, 14], "w": 2, "h": 1},
    ],
    "warps": [
        {"at": [7, 19], "to": "hearthmoor", "pos": [14, 12], "facing": "down"},
        {"at": [8, 19], "to": "hearthmoor", "pos": [14, 12], "facing": "down"},
    ],
    "npcs": [],
    "trainers": [],
    "triggers": [],
    "signs": [],
    "auto": [],
    "tiles": [
        "~~~~~~~~~~~~~~~~",
        "~~..********..~~",
        "~~.*ssssssss*.~~",
        "~~.*s......s*.~~",
        "~~.*s.*..*.s*.~~",
        "~~.*s......s*.~~",
        "~~.*ssssssss*.~~",
        "~~~~.*s==s*.~~~~",
        "~~~~.*s==s*.~~~~",
        "~~~..*s==s*..~~~",
        "~~~..*s==s*..~~~",
        "~~~~.*s==s*.~~~~",
        "~~~~.*s==s*.~~~~",
        "~~~..*s==s*..~~~",
        "~~~..*s==s*..~~~",
        "~~~~.*s==s*.~~~~",
        "~~~~.*s==s*.~~~~",
        "~~~~.*s==s*.~~~~",
        "~~~~.*ssss*.~~~~",
        "~~~~~~.mm.~~~~~~",
    ],
}

for name, mdata in [("sanctum_solaryx", sanctum_solaryx), ("sanctum_sylveris", sanctum_sylveris)]:
    with open(os.path.join(MAPS_DIR, name + ".json"), "w", encoding="utf-8") as f:
        json.dump(mdata, f, indent=1)
    print(f"Created new Legendary Sanctum biome: {name}.json")

# 4) Add story-tied scripts for legend_solaryx and legend_sylveris in scripts.json
scripts = json.load(open(SCRIPTS_PATH, encoding="utf-8"))
scripts["legend_solaryx"] = [
    {"cmd": "say", "who": "narrator", "text": "The Worldhearth Sky Pillar trembles with solar heat. Ancient amber veins ignite along the monoliths!"},
    {"cmd": "say", "who": "narrator", "text": "Awakened by Team Talon's tampering with the Three Fossil Seals, SOLARYX — Dragon of the Amber Sky — descends to judge your Resonance!"},
    {"cmd": "battle", "wild": "amberquaza", "level": 68, "lose_ok": True},
    {"cmd": "if", "flag": "last_battle_caught", "then": [
        {"cmd": "flag", "set": "caught_solaryx"},
        {"cmd": "say", "who": "narrator", "text": "Solaryx acknowledges your bond! The skies over the Kindle Isles clear in a golden dawn."},
        {"cmd": "save"},
    ]},
]
scripts["legend_sylveris"] = [
    {"cmd": "say", "who": "narrator", "text": "Moonlight refracts through the astral crystal spires, humming with prehistoric Resonance."},
    {"cmd": "say", "who": "narrator", "text": "SYLVERIS — Guardian of the Amber Epoch's bond between Pokémon and Trainers — steps forward to test your heart!"},
    {"cmd": "battle", "wild": "ambervoir", "level": 66, "lose_ok": True},
    {"cmd": "if", "flag": "last_battle_caught", "then": [
        {"cmd": "flag", "set": "caught_sylveris"},
        {"cmd": "say", "who": "narrator", "text": "Sylveris joins your team! A gentle chime echoes across the Primeval Astral Canopy."},
        {"cmd": "save"},
    ]},
]
with open(SCRIPTS_PATH, "w", encoding="utf-8") as f:
    json.dump(scripts, f, indent=1, ensure_ascii=False)
print("Added legend_solaryx & legend_sylveris story scripts.")

# 5) Render preview contact sheet of the 2 new sanctums + 3 enhanced fossil shrines
tj = json.load(open(TILES_JSON, encoding="utf-8"))
tiles_im = Image.open(TILES_PNG).convert("RGBA")
order, legend = tj["order"], tj["legend"]


def render_map(m, scale=2):
    W, H = m["w"], m["h"]
    c = Image.new("RGBA", (W * 16, H * 16), (18, 20, 28, 255))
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
    draws.sort(key=lambda it: it[0])
    for _, px, py, sp in draws:
        c.alpha_composite(sp, (px, py))
    return c.resize((W * 16 * scale, H * 16 * scale), Image.NEAREST)


sheet = Image.new("RGBA", (1100, 700), (22, 24, 34, 255))
dr = ImageDraw.Draw(sheet)
im1 = render_map(sanctum_solaryx, scale=2)
im2 = render_map(sanctum_sylveris, scale=2)
dr.text((24, 12), "WORLDHEARTH SKY PILLAR (SOLARYX)", fill=(255, 210, 100, 255))
dr.text((570, 12), "PRIMEVAL ASTRAL CANOPY (SYLVERIS)", fill=(150, 255, 200, 255))
sheet.alpha_composite(im1, (20, 36))
sheet.alpha_composite(im2, (566, 36))
out_p = os.path.join(ROOT, "docs", "art_tests", "legendary_biomes_sheet.png")
sheet.save(out_p)
print("Saved preview:", out_p)
