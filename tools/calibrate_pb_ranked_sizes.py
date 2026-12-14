"""
Calibrate PB Ranked proportional sprite sizes in game/data/critters.json
and generate a side-by-side scale comparison sheet in docs/art_tests/pb_ranked_size_scale.png.
"""
import json, math, os
from PIL import Image, ImageDraw

ROOT = r"F:\CritterClash"
CRITTERS_PATH = os.path.join(ROOT, "game", "data", "critters.json")
ART_DIR = os.path.join(ROOT, "game", "art", "critters")
OUT_IMG = os.path.join(ROOT, "docs", "art_tests", "pb_ranked_size_scale.png")

# Canonical PB Ranked stature targets (1.0 = ~1.3-1.5m human-sized medium fighter)
CANON_SIZE = {
    # Tiny / Small Pokemon (0.3m - 0.7m)
    "pikachu": 0.54,
    "eevee": 0.50,
    "charmander": 0.58,
    "bulbasaur": 0.58,
    "squirtle": 0.56,
    "omanyte": 0.54,
    "kabuto": 0.56,
    "lileep": 0.66,
    "anorith": 0.62,
    "cranidos": 0.68,
    "shieldon": 0.62,
    "tirtouga": 0.62,
    "archen": 0.58,
    "tyrunt": 0.72,
    "amaura": 0.78,
    "gible": 0.60,
    "larvitar": 0.60,
    "dratini": 0.66,
    "bagon": 0.60,
    "beldum": 0.56,
    "riolu": 0.62,
    "ralts": 0.54,
    "torchic": 0.52,
    "treecko": 0.56,
    "mudkip": 0.54,
    "gastly": 0.68,
    # Mid-size Pokemon (0.9m - 1.6m)
    "raichu": 0.76,
    "charmeleon": 0.88,
    "ivysaur": 0.86,
    "wartortle": 0.86,
    "gabite": 0.96,
    "pupitar": 0.88,
    "dragonair": 1.08,
    "omastar": 0.94,
    "kabutops": 1.08,
    "cradily": 1.14,
    "armaldo": 1.18,
    "rampardos": 1.20,
    "bastiodon": 1.18,
    "carracosta": 1.10,
    "archeops": 1.12,
    "lucario": 1.02,
    "gardevoir": 1.12,
    "gengar": 1.06,
    "scizor": 1.14,
    "blaziken": 1.18,
    "sceptile": 1.16,
    "swampert": 1.16,
    "snorlax": 1.38,
    "lapras": 1.32,
    "gyarados": 1.48,
    "aerodactyl": 1.26,
    # Large Predators / Dinosaurs / Pseudo-Legends (1.7m - 2.7m)
    "venusaur": 1.28,
    "charizard": 1.32,
    "blastoise": 1.26,
    "dragonite": 1.36,
    "tyranitar": 1.40,
    "salamence": 1.38,
    "metagross": 1.34,
    "garchomp": 1.36,
    "tyrantrum": 1.46,
    "aurorus": 1.48,
    "haxorus": 1.34,
    "hydreigon": 1.38,
    "volcarona": 1.26,
    # Megas (bigger & more imposing than base)
    "mega_charizard_x": 1.44,
    "mega_charizard_y": 1.44,
    "mega_venusaur": 1.40,
    "mega_blastoise": 1.38,
    "mega_aerodactyl": 1.38,
    "mega_tyranitar": 1.54,
    "mega_garchomp": 1.50,
    "mega_lucario": 1.14,
    "mega_gardevoir": 1.24,
    "mega_gengar": 1.20,
    "mega_salamence": 1.50,
    "mega_metagross": 1.46,
    "mega_rayquaza": 1.82,
    # Legendaries, Primals & Epoch Legends
    "mewtwo": 1.36,
    "lugia": 1.62,
    "ho_oh": 1.58,
    "groudon": 1.66,
    "kyogre": 1.66,
    "rayquaza": 1.72,
    "primal_groudon": 1.80,
    "primal_kyogre": 1.80,
    "amberquaza": 1.74,
    "ambervoir": 1.18,
    # 3 Legendary Fossils & Original Colossi
    "aeonyx": 1.68,
    "cryodon": 1.68,
    "voltaptera": 1.60,
    "zenithar": 1.72,
    "zenithar_ascended": 1.90,
    "aurelith": 1.58,
    "nyxaurel": 1.62,
    "tyrannoblaze": 1.44,
    "megalomaw": 1.46,
    "triceragrove": 1.42,
    # Triple Fusions (colossal)
    "primal_triolith": 1.82,
    "apex_triumvirate": 1.76,
    "fossilitan": 1.74,
    "kantotitan": 1.74,
    "primordial_triad": 1.86,
}

with open(CRITTERS_PATH, "r", encoding="utf-8") as f:
    data = json.load(f)

updated = 0
stats = []
for c in data["critters"]:
    cid = c["id"]
    p = os.path.join(ART_DIR, f"{cid}_idle.png")
    bbox_h = 66
    bbox_w = 66
    if os.path.exists(p):
        im = Image.open(p).convert("RGBA")
        h = im.height
        bb = im.crop((0, 0, h, h)).getbbox()
        if bb:
            bbox_w = max(1, bb[2] - bb[0])
            bbox_h = max(1, bb[3] - bb[1])

    if cid in CANON_SIZE:
        base = CANON_SIZE[cid]
    else:
        # Keep existing carefully authored original critter size, ensuring clear tier progression
        base = float(c.get("size", 1.0))
        tier = int(c.get("tier", 1))
        if c.get("legendary") or c.get("mythical"):
            base = max(base, 1.52)
        elif tier == 1:
            base = min(base, 0.64)
        elif tier >= 6:
            base = max(base, 1.24)

    # Compensate wide/short silhouettes (e.g. Kyogre bbox_h=41, Aerodactyl bbox_h=53)
    # so they don't look tiny in an 80x80 cell, while keeping tall sprites untouched.
    aspect_comp = 1.0
    if bbox_h < 60:
        aspect_comp = min(1.30, math.sqrt(64.0 / max(24.0, float(bbox_h))))
        # Slight cap so wide sprites don't become absurdly wide
        if bbox_w * base * aspect_comp > 125.0:
            aspect_comp = max(1.0, 125.0 / max(1.0, bbox_w * base))

    final_sz = round(min(2.05, max(0.42, base * aspect_comp)), 2)
    if abs(final_sz - float(c.get("size", 1.0))) > 0.005:
        updated += 1
    c["size"] = final_sz
    stats.append((cid, c.get("name", cid), final_sz, bbox_h, round(bbox_h * final_sz, 1)))

with open(CRITTERS_PATH, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=1, ensure_ascii=False)

print(f"Calibrated {len(stats)} species ({updated} updated).")

# Generate visual scale comparison sheet using exact arena_view.gd formula:
# scale = lerp(1.0, size, 0.92) * 0.78 * (4/3)
sample = ["pikachu", "charmander", "ambervoir", "charizard", "tyrantrum", "kyogre", "amberquaza", "primal_groudon"]
W, H = 1360, 290
sheet = Image.new("RGBA", (W, H), (22, 26, 38, 255))
draw = ImageDraw.Draw(sheet)
ground_y = 235
draw.rectangle([0, ground_y, W, H], fill=(42, 52, 46, 255))
draw.line([(0, ground_y), (W, ground_y)], fill=(120, 145, 115, 255), width=2)

# Draw reference trainer height line (~99px for 74px trainer * 4/3)
draw.line([(0, ground_y - 99), (W, ground_y - 99)], fill=(255, 210, 90, 90), width=1)
draw.text((10, ground_y - 114), "Trainer height (~1.7m)", fill=(255, 210, 90, 200))

xs = [90, 210, 355, 525, 710, 910, 1105, 1275]
sz_map = {c["id"]: c["size"] for c in data["critters"]}
for cid, cx in zip(sample, xs):
    p = os.path.join(ART_DIR, f"{cid}_idle.png")
    if not os.path.exists(p):
        continue
    im = Image.open(p).convert("RGBA")
    cell = im.height
    frame = im.crop((0, 0, cell, cell))
    sz = sz_map.get(cid, 1.0)
    k = (1.0 + (sz - 1.0) * 0.92) * 0.78 * (4.0 / 3.0)
    new_px = max(16, int(round(cell * k)))
    spr = frame.resize((new_px, new_px), Image.NEAREST)
    sheet.alpha_composite(spr, (cx - new_px // 2, ground_y - new_px))
    draw.text((cx - 42, ground_y + 10), f"{cid}\nsz={sz}", fill=(235, 238, 250, 255))

os.makedirs(os.path.dirname(OUT_IMG), exist_ok=True)
sheet.save(OUT_IMG)
print("Saved scale comparison:", OUT_IMG)
