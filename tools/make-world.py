"""Overworld art with MiniMax H3 in the local ComfyUI: characters (front/back/side), buildings, props,
plus battle backdrops for routes and Warden halls. Everything original.
  python make-world.py [group] [names...]      groups: chars, objects, backdrops
Writes game/art/world/<name>.png (pixelized) and game/art/arenas/<name>.png (backdrops)."""
import json, subprocess, sys, zlib
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import comfy  # noqa: E402
TOOLS = Path(__file__).resolve().parent
GAME = TOOLS.parent / "game"
RAW = TOOLS / "raw" / "world"
STYLE = "Hand-made 16-bit pixel art in a cosy top-down RPG style, crisp pixel clusters, limited palette, clean dark coloured outline, soft cel shading."
BG = "Plain flat light grey background, single subject centred, no shadow, no text, no frame."
PEOPLE = {
 "player_a": "a young trainer with messy dark hair, a blue zip-up jacket, fingerless gloves, dark trousers and red sneakers",
 "player_b": "a young trainer with an auburn ponytail, a green zip-up jacket, a white cap, shorts over leggings and yellow sneakers",
 "wren": "a cheerful sturdy farm woman in her forties with curly brown hair in a bun, a red bandana, a denim apron over a checked shirt and rubber boots",
 "professor": "a warm distracted woman in her late fifties with curly grey-streaked auburn hair tied up with a pencil stuck in it, round glasses, a patched green field coat over a cream sweater",
 "rowan": "a sharp confident teenage boy with spiky black hair, a white and red track jacket with a gold emblem, a headband and a glowing gold wristband",
 "ezra": "a freckled cheerful young scout leader with curly brown hair, a yellow bucket hat and a green scout neckerchief",
 "villager": "a friendly old farmer with a straw hat, white moustache, overalls and a pitchfork",
 "youngster": "a young boy in shorts with a cap on backwards holding a small charm",
 "lass": "a young girl with pigtails, a pink dress and a little bag",
 "merchant": "a plump market stall keeper with a striped apron and a moustache",
}
VIEWS = {"down": "facing the viewer, seen from slightly above", "up": "seen from behind, facing away from the viewer, seen from slightly above", "side": "side view facing right, mid-step"}
OBJECTS = {
 "farmhouse": (96, "a cosy two-storey farmhouse with a red tiled roof, white plaster walls, a wooden door with a lantern, flower boxes under the windows, seen from a top-down three-quarter RPG angle"),
 "barn_lab": (104, "a big red wooden barn converted into a science lab, a large door, a rooftop weather vane, solar panels and a satellite dish, seen from a top-down three-quarter RPG angle"),
 "house": (80, "a small cottage with a blue roof, stone walls and a round window, seen from a top-down three-quarter RPG angle"),
 "meadow_ring": (120, "a small open-air battle stadium with a green and gold banner gate, wooden stands and flags, seen from a top-down three-quarter RPG angle"),
 "market_stall": (64, "a small wooden market stall with a striped green and white awning and crates of vegetables, seen from a top-down three-quarter RPG angle"),
 "windmill": (96, "an old wooden windmill with four sails, seen from a top-down three-quarter RPG angle"),
 "tree": (56, "a round leafy green oak tree, seen from a top-down three-quarter RPG angle"),
 "pine": (60, "a tall dark green pine tree, seen from a top-down three-quarter RPG angle"),
 "bush": (24, "a small round green bush with tiny flowers"),
 "rock": (24, "a mossy grey boulder"),
 "sign": (22, "a small wooden signpost"),
 "crate": (22, "a wooden crate"),
 "bed": (40, "a single bed with a patchwork quilt, seen from above at a three-quarter angle"),
 "tv": (28, "a small old television on a low wooden cabinet"),
 "bookshelf": (44, "a tall wooden bookshelf full of colourful books"),
 "table": (40, "a round wooden table with two chairs, seen from above at a three-quarter angle"),
 "plant": (26, "a potted leafy house plant"),
 "stove": (36, "a black iron kitchen stove with a kettle"),
 "lab_table": (56, "a long white lab table with three round glowing charm capsules (orange, blue and green) resting on it"),
 "computer": (36, "a chunky retro computer terminal with a glowing green screen"),
 "machine": (44, "a humming lab machine with dials, tubes and blinking lights"),
}
BACKDROPS = {
 "route_grass": "a prehistoric jungle clearing seen from above, a flat open patch of short moss and soft red earth in the middle, giant tree ferns, cycads, tall fern fronds and fallen mossy logs around the edges, steam rising, warm humid light",
 "route_forest": "a forest clearing seen from above at a steep three-quarter angle, mossy ground, ferns, mushrooms and tree roots around the edges, dappled light, open flat ground in the middle",
 "town_edge": "the edge of a farm village seen from above at a steep three-quarter angle, a dirt path, wooden fences, hay bales and flower beds around the edges, open flat ground in the middle",
 "warden_meadow": "an open-air battle arena in a prehistoric jungle seen from above, a clean circular ring of packed red earth with painted white ring lines in the middle, tall carved wooden totems, green and gold banners, wooden stands with a crowd of small silhouettes and giant tree ferns around the edges",
 "route_path": "a jungle trail seen from above, a wide flat packed red-earth path filling the middle, giant ferns, cycad palms, mossy boulders, a few large fossil bones half buried and a small stream along the edges",
 "town_square": "a stilt village plaza on a black-sand beach at the edge of a prehistoric jungle seen from above, a flat open plaza of wooden boardwalk planks and sand in the middle, stilt huts with palm-leaf roofs, carved wooden totems, fishing nets and tree ferns around the edges",
 "barn_lab": "the inside of a field research station in an old wooden ranch barn seen from above, a wide flat wooden plank floor in the middle, a big dinosaur skeleton display, fossil crates, amber samples in jars, a retro computer with a green screen, lab tables and glowing machines around the edges, warm lamp light",
 "farmhouse_room": "the inside of a cosy jungle ranch house seen from above, a wide flat wooden plank floor with a round woven rug in the middle, a stone fireplace, shelves with dinosaur eggs and fossils, potted ferns, a kitchen stove and a wooden table around the edges, warm light",
 "lair_pyrrhosk":"a vast underground magma chamber seen from above at a steep three-quarter angle, a flat basalt floor in the middle, rivers of glowing lava and black rock pillars around the edges, heat shimmer, dramatic orange light",
 "sanctum_ember":"a colossal volcanic temple chamber seen from above, a wide flat obsidian floor in the middle carved with a huge glowing circular seal, rivers of lava, giant basalt pillars with carved dinosaur reliefs and braziers of fire around the edges, epic dramatic orange light",
 "sanctum_tide":"a vast sunken reef temple grotto seen from above, a wide flat pale nacre floor in the middle carved with a huge glowing spiral seal, giant pearl-white spiral shells, coral columns, shallow glowing pools and shafts of underwater light around the edges, epic dreamy teal and pink light",
 "sanctum_storm":"a huge stone platform on top of a mountain spire in a thunderstorm seen from above, a wide flat stone floor in the middle carved with a huge glowing circular seal, copper lightning rods, broken pillars, dark storm clouds and lightning bolts around the edges, epic dramatic yellow light",
 "sanctum_frost":"a vast ice cathedral seen from above, a wide flat polished ice floor in the middle carved with a huge glowing circular seal, towering ice crystal pillars, frozen giant fossils in the walls and snow drifts around the edges, epic cold blue light",
 "sanctum_stone":"a colossal ancient fossil temple seen from above, a wide flat sandstone floor in the middle carved with a huge glowing circular seal, giant amber crystals, enormous fossil skeletons in the walls, carved stone pillars around the edges, epic golden light",
 "sanctum_grove":"a vast ancient grove sanctuary seen from above, a wide flat mossy stone floor in the middle carved with a huge glowing circular seal, colossal ancient tree roots, giant ferns, glowing flowers and stone arches around the edges, epic green light",
 "sanctum_spirit":"a vast misty shrine seen from above, a wide flat dark stone floor in the middle carved with a huge glowing circular seal, ghostly blue lanterns, torii-like stone gates, purple fog and floating wisps around the edges, epic violet light",
 "sanctum_sky":"a huge meteor crater summit under a starry sky seen from above, a wide flat crystal-veined rock floor in the middle carved with a huge glowing circular seal, floating rock shards, glowing meteorite crystals and an aurora around the edges, epic cosmic pink and gold light",
 "talon_summit":"the rooftop of a dark fortress headquarters at night seen from above, a wide flat steel deck in the middle painted with a huge crimson claw emblem, red warning lights, antennae, crimson banners, a huge machine with glowing cables around the edges, epic dramatic red light",
 "council_hall":"a vast grand council hall seen from above, a wide flat polished marble floor in the middle inlaid with a huge circular gold seal, tall purple banners, marble columns, stained glass light and braziers around the edges, epic regal violet light",
 "champion_hall":"a magnificent champion's throne hall seen from above, a wide flat polished white marble floor in the middle inlaid with a huge golden crest, golden columns, red carpet edges, crystal chandeliers and huge windows of light around the edges, epic golden light",
 "tower_summit":"the open top of an ancient stone tower above the clouds seen from above, a wide flat layered-rock floor in the middle showing coloured rock strata in rings, broken columns, banners and a sea of clouds around the edges, epic sunrise light",
}
# Buildings in the classic handheld town style: clean orthographic three-quarter view, front wall square to the viewer,
# bold flat roof, tile-aligned edges, door bottom-centre. Original designs; prehistoric island flavour in the details.
BSTYLE = ("Clean 16-bit pixel art town building for a classic handheld monster-catching RPG, orthographic three-quarter top-down view: "
          "the roof seen from above at the top and the front wall facing the viewer straight on at the bottom, perfectly symmetrical, "
          "straight clean edges aligned to a 16 pixel grid, a bold flat-coloured roof with neat even tile rows and a light top edge, "
          "evenly spaced square windows with light reflections, a clear door at the bottom centre with a small step, "
          "bright cheerful saturated palette, crisp dark outline, flat shading with one highlight and one shadow tone, no dithering, no perspective distortion.")
BUILDINGS = {
 "farmhouse": (96, "a cosy two-storey ranch house with a red roof, cream plaster walls, a wooden door with a lantern and flower boxes under the windows"),
 "barn_lab": (112, "a big red barn turned field research lab with a wide white-framed door, a weather vane, a satellite dish on the roof and a small fossil emblem sign above the door"),
 "house": (80, "a small cottage with a blue roof, warm stone walls and a round window above the door"),
 "meadow_ring": (128, "a Warden battle hall: a wide building with a green roof, a gold leaf crest over the big double doors, banners on both sides and stone steps"),
 "market_stall": (64, "a small wooden market stall with a striped green and white awning and crates of fruit"),
 "windmill": (96, "an old wooden windmill on a stone base with four sails"),
 "heal_lodge": (96, "a critter healing lodge with a bright red-orange roof, white walls, a big glowing green leaf-and-heart sign over automatic glass double doors"),
 "outfitter": (80, "a trainer supply shop with a teal roof, white walls, a big shop sign with a backpack symbol and glass double doors"),
 "strata_tower": (128, "a tall battle tower made of stacked rock layers in different colours like strata, each floor a different stone band, a lightning rod and gold crest on top, big glass doors at the bottom"),
 # island buildings (2026-12-12)
 "ember_ring": (128, "a Warden battle hall built into red volcanic rock, a dark basalt roof with glowing orange lava-crack lines, a flame crest over big iron double doors, two braziers on either side and stone steps"),
 "lantern_hall": (128, "a Warden battle hall on wooden stilts over a misty swamp, a dark green curved roof hung with glowing paper lanterns, a crescent moon crest over the double doors and a boardwalk ramp up to them"),
 "turbine_hall": (128, "a modern Warden battle hall with a steel and glass front, a roof with three small wind turbines and a copper lightning rod, a lightning bolt crest over sliding glass doors, neon blue trim"),
 "accord_tower": (128, "a tall gleaming corporate skyscraper with gold-tinted glass, gold trim and a big gold crest emblem near the top, a revolving glass door at the bottom, cold and grand"),
 "fossil_museum": (112, "a natural history museum with a sandy stone front, tall columns, a big dinosaur skull carving over the wide entrance and a banner with a spiral fossil symbol"),
 "stilt_house": (80, "a small wooden house on stilts over swamp water with a palm-leaf roof, a round lantern hanging by the door and a little ladder"),
 "city_house": (80, "a narrow city apartment building with a flat roof, a small wind turbine on top, blue walls, neat windows and a glass door"),
 "desert_palace": (128, "the front of an ancient desert palace of golden sandstone, a wide stepped entrance between two seated stone guardian statues, a great carved arch with a sun disc, half buried in sand dunes, small palm trees"),
 "relic_hall": (128, "a Warden battle hall built like an old museum carved into black mountain stone, a curved dragon skull carving over tall bronze doors, teal banners with gold dragon scales, stone steps"),
 "tide_hall": (128, "a Warden battle hall of pale blue ice and white stone beside a frozen bay, a domed roof like a breaking wave, a wave crest over glass doors, icicles along the eaves"),
 "summit_hall": (128, "a Warden battle hall of grey granite and riveted steel high on a mountain, a heavy iron door with a clenched fist crest, steel pillars, snow on the roof edges"),
 "drill_rig": (72, "a rusty black and crimson industrial drilling rig on caterpillar tracks with a tall drill tower, warning stripes and a small claw-shaped emblem"),
}
def buildings(only):
    for key, (px, look) in BUILDINGS.items():
        if only and key not in only:
            continue
        raw = RAW / f"bld_{key}.png"
        if not raw.exists():
            comfy.h3(f"{look}. {BSTYLE} {BG}", [], raw, width=1024, height=1024, seed=zlib.crc32(key.encode()) % 9999 + 5, prefix=f"cc_bld_{key}")
        run(TOOLS / "pixelize.py", raw, GAME / "art" / "world" / f"{key}.png", "--box", px, "--colors", 28, "--outline", "dark")
        print(f"  building {key}", flush=True)
def run(*a):
    subprocess.run([sys.executable, "-I", *map(str, a)], check=True)
def chars(only):
    for key, look in PEOPLE.items():
        for v, vd in VIEWS.items():
            name = f"{key}_{v}"
            if only and key not in only and name not in only:
                continue
            out = GAME / "art" / "world" / f"{name}.png"
            if out.exists():
                continue
            prompt = f"A tiny chibi overworld character sprite for a top-down RPG: {look}. Full body, {vd}, standing. {STYLE} {BG}"
            raw = RAW / f"{name}.png"
            secs = comfy.h3(prompt, [], raw, width=768, height=768, seed=zlib.crc32(key.encode()) % 9999, prefix=f"cc_world_{name}")
            run(TOOLS / "pixelize.py", raw, out, "--height", 30, "--colors", 20, "--outline", "soft")
            print(f"  {name}: {secs:.0f}s", flush=True)
def objects(only):
    for key, (px, look) in OBJECTS.items():
        if only and key not in only:
            continue
        out = GAME / "art" / "world" / f"{key}.png"
        if out.exists():
            continue
        prompt = f"A pixel art game prop for a top-down RPG: {look}. {STYLE} {BG}"
        raw = RAW / f"{key}.png"
        secs = comfy.h3(prompt, [], raw, width=768, height=768, seed=zlib.crc32(key.encode()) % 9999, prefix=f"cc_world_{key}")
        run(TOOLS / "pixelize.py", raw, out, "--box", px, "--colors", 32, "--outline", "soft")
        print(f"  {key}: {secs:.0f}s", flush=True)
def backdrops(only):
    for key, look in BACKDROPS.items():
        if only and key not in only:
            continue
        out = GAME / "art" / "arenas" / f"{key}.png"
        if out.exists():
            continue
        prompt = (f"An empty pixel art top-down game map background, a battle field with nobody in it: {look}. "
                  "Seen almost straight from above, the whole arena fits the wide frame. A large open flat floor fills the centre two thirds, "
                  "detailed but low contrast and slightly muted so small characters and bright effects stand out on it; subtle cracks and texture only. "
                  "All decoration, walls and props are kept to the outer border. Soft even lighting with a gentle dark vignette at the edges. "
                  f"{STYLE} Completely empty of characters: no creatures, no animals, no people, no figures, no statues, no text, no user interface, no frame.")
        raw = RAW / f"bd_{key}.png"
        secs = comfy.h3(prompt, [], raw, width=1280, height=704, seed=zlib.crc32(key.encode()) % 9999, prefix=f"cc_bd_{key}")
        run(TOOLS / "pixelize_bg.py", raw, out, "--factor", 2, "--colors", 64)
        print(f"  backdrop {key}: {secs:.0f}s", flush=True)
if __name__ == "__main__":
    (GAME / "art" / "world").mkdir(parents=True, exist_ok=True)
    RAW.mkdir(parents=True, exist_ok=True)
    grp = sys.argv[1] if len(sys.argv) > 1 else "all"
    only = sys.argv[2:]
    if grp in ("chars", "all"): chars(only)
    if grp in ("objects", "all"): objects(only)
    if grp in ("backdrops", "all"): backdrops(only)
    if grp == "buildings": buildings(only)
