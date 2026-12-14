"""
Generate 6 crisp pixel-art PB Ranked-inspired environmental arenas (1360x748 -> 640x360 crisp pixel art scaled cleanly)
based on study of PB Ranked Season 1 Championship (American Stream) adapted to Pokemon: Amber Epoch.
"""
import math, os, random
from PIL import Image, ImageDraw

OUT_DIR = r"F:\CritterClash\game\art\arenas"
PREVIEW = r"F:\CritterClash\docs\art_tests\new_pb_arenas_sheet.png"
W, H = 640, 360  # crisp 16:9 pixel-art canvas (scales 2.125x cleanly onto 1360x748 with nearest filter)


def add_noise(im, rng, strength=7):
    px = im.load()
    w, h = im.size
    for y in range(0, h, 2):
        for x in range(0, w, 2):
            r, g, b, a = px[x, y]
            d = rng.randint(-strength, strength)
            c = (max(0, min(255, r + d)), max(0, min(255, g + d)), max(0, min(255, b + d)), a)
            px[x, y] = c
            if x + 1 < w:
                px[x + 1, y] = c
            if y + 1 < h:
                px[x, y + 1] = c
            if x + 1 < w and y + 1 < h:
                px[x + 1, y + 1] = c


def draw_palm(d, cx, cy, rng):
    # Trunk
    d.line([(cx, cy), (cx + rng.randint(-6, 6), cy - 26)], fill=(120, 82, 46, 255), width=5)
    d.line([(cx, cy), (cx + rng.randint(-6, 6), cy - 26)], fill=(150, 108, 62, 255), width=3)
    tx, ty = cx, cy - 26
    for ang in range(0, 360, 45):
        rad = math.radians(ang + rng.randint(-8, 8))
        ex = tx + int(math.cos(rad) * 26)
        ey = ty + int(math.sin(rad) * 18)
        d.line([(tx, ty), (ex, ey)], fill=(34, 118, 52, 255), width=6)
        d.line([(tx, ty), (ex, ey)], fill=(62, 168, 76, 255), width=3)


def make_island_beach():
    rng = random.Random(101)
    im = Image.new("RGBA", (W, H), (36, 134, 186, 255))
    d = ImageDraw.Draw(im)
    # Ocean depth bands
    for y in range(H):
        t = abs(y - H * 0.5) / (H * 0.5)
        col = (int(34 + 28 * (1 - t)), int(130 + 55 * (1 - t)), int(182 + 38 * (1 - t)), 255)
        d.line([(0, y), (W, y)], fill=col)
    # Distant cliff horizon at top
    d.rectangle([0, 0, W, 28], fill=(104, 116, 132, 255))
    d.rectangle([0, 22, W, 30], fill=(78, 92, 110, 255))
    # Sparkling wave lines
    for _ in range(95):
        wx, wy = rng.randint(10, W - 30), rng.randint(32, H - 10)
        d.line([(wx, wy), (wx + rng.randint(10, 24), wy)], fill=(140, 228, 245, 180), width=2)
    # Foam & shallow water oval
    d.ellipse([26, 44, W - 26, H - 22], fill=(92, 206, 224, 255))
    d.ellipse([36, 52, W - 36, H - 30], fill=(228, 246, 248, 255))
    # Golden sandbar island
    d.ellipse([44, 58, W - 44, H - 36], fill=(214, 192, 146, 255))
    d.ellipse([54, 66, W - 54, H - 44], fill=(224, 204, 158, 255))
    # Subtle sand pebbles & shells
    for _ in range(110):
        sx, sy = rng.randint(75, W - 75), rng.randint(80, H - 55)
        c = rng.choice([(194, 170, 124, 255), (238, 222, 182, 255), (176, 154, 112, 255)])
        d.rectangle([sx, sy, sx + 2, sy + 2], fill=c)
    add_noise(im, rng, 5)
    d = ImageDraw.Draw(im)
    # Corner palm trees (framing edges only, center wide open)
    for px, py in [(54, 96), (586, 98), (58, 298), (582, 294)]:
        draw_palm(d, px, py, rng)
    return im


def make_stadium_dirt():
    rng = random.Random(202)
    im = Image.new("RGBA", (W, H), (168, 134, 94, 255))
    d = ImageDraw.Draw(im)
    # Crowd bleachers top & bottom
    d.rectangle([0, 0, W, 42], fill=(54, 62, 86, 255))
    d.rectangle([0, H - 34, W, H], fill=(54, 62, 86, 255))
    crowd_cols = [(230, 82, 76), (82, 168, 240), (245, 208, 72), (108, 214, 116), (235, 136, 224), (240, 240, 245)]
    for y in [10, 24, H - 22, H - 10]:
        for x in range(8, W - 8, 10):
            c = rng.choice(crowd_cols)
            d.rectangle([x, y, x + 6, y + 7], fill=c + (255,))
            d.rectangle([x + 1, y - 3, x + 5, y], fill=(238, 198, 162, 255))
    # Stadium walls
    d.rectangle([0, 38, W, 46], fill=(198, 148, 72, 255))
    d.rectangle([0, H - 40, W, H - 32], fill=(198, 148, 72, 255))
    # Dirt pitch texture
    d.rectangle([24, 52, W - 24, H - 46], fill=(176, 142, 100, 255))
    add_noise(im, rng, 7)
    d = ImageDraw.Draw(im)
    # Crisp chalk court lines
    chalk = (236, 226, 204, 220)
    d.rectangle([34, 58, W - 34, H - 52], outline=chalk, width=2)
    d.line([(W // 2, 58), (W // 2, H - 52)], fill=chalk, width=2)
    d.ellipse([W // 2 - 44, H // 2 - 42, W // 2 + 44, H // 2 + 42], outline=chalk, width=2)
    d.ellipse([W // 2 - 12, H // 2 - 12, W // 2 + 12, H // 2 + 12], outline=chalk, width=2)
    # Trainer boxes on left/right
    d.rectangle([34, H // 2 - 22, 54, H // 2 + 22], outline=chalk, width=2)
    d.rectangle([W - 54, H // 2 - 22, W - 34, H // 2 + 22], outline=chalk, width=2)
    # Decorative corner boulders (low profile, clear center)
    for bx, by in [(118, 92), (512, 92), (124, 272), (508, 272)]:
        d.ellipse([bx - 16, by - 8, bx + 16, by + 12], fill=(102, 82, 58, 180))
        d.polygon([(bx - 14, by + 6), (bx - 8, by - 10), (bx + 6, by - 12), (bx + 15, by + 4), (bx + 6, by + 10)], fill=(154, 126, 92, 255), outline=(88, 66, 44, 255))
        d.polygon([(bx - 7, by - 8), (bx + 4, by - 10), (bx + 8, by - 2), (bx - 4, by - 1)], fill=(196, 168, 128, 255))
    return im


def make_turf_stadium():
    rng = random.Random(303)
    im = Image.new("RGBA", (W, H), (44, 118, 62, 255))
    d = ImageDraw.Draw(im)
    # Dark stadium perimeter
    d.rectangle([0, 0, W, 30], fill=(38, 42, 66, 255))
    d.rectangle([0, H - 24, W, H], fill=(38, 42, 66, 255))
    d.rectangle([0, 0, 22, H], fill=(38, 42, 66, 255))
    d.rectangle([W - 22, 0, W, H], fill=(38, 42, 66, 255))
    # Mowed turf stripes
    stripe_w = 40
    for i, x in enumerate(range(24, W - 24, stripe_w)):
        c = (62, 152, 78, 255) if i % 2 == 0 else (54, 138, 70, 255)
        d.rectangle([x, 32, min(W - 24, x + stripe_w), H - 26], fill=c)
    add_noise(im, rng, 4)
    d = ImageDraw.Draw(im)
    # Crisp white league markings
    line = (232, 246, 234, 230)
    d.rectangle([32, 40, W - 32, H - 34], outline=line, width=2)
    d.line([(W // 2, 40), (W // 2, H - 34)], fill=line, width=2)
    d.ellipse([W // 2 - 58, H // 2 - 56, W // 2 + 58, H // 2 + 56], outline=line, width=2)
    d.ellipse([W // 2 - 14, H // 2 - 14, W // 2 + 14, H // 2 + 14], outline=line, width=2)
    # Penalty/trainer boxes
    d.rectangle([32, H // 2 - 44, 82, H // 2 + 44], outline=line, width=2)
    d.rectangle([W - 82, H // 2 - 44, W - 32, H // 2 + 44], outline=line, width=2)
    # 4 glowing crimson league energy pads (as seen in sheet_089)
    for px, py in [(180, 96), (W - 180, 96), (180, H - 90), (W - 180, H - 90)]:
        d.ellipse([px - 12, py - 7, px + 12, py + 7], fill=(186, 44, 62, 255), outline=(255, 198, 120, 255), width=2)
    return im


def make_tech_gym():
    rng = random.Random(404)
    im = Image.new("RGBA", (W, H), (58, 64, 78, 255))
    d = ImageDraw.Draw(im)
    # Steel floor grid tiles
    for y in range(0, H, 24):
        d.line([(0, y), (W, y)], fill=(42, 46, 58, 255), width=2)
    for x in range(0, W, 24):
        d.line([(x, 0), (x, H)], fill=(42, 46, 58, 255), width=2)
    # Subtle panel highlights
    for y in range(24, H - 24, 48):
        for x in range(24, W - 24, 48):
            d.rectangle([x + 2, y + 2, x + 22, y + 22], fill=(66, 72, 88, 255))
    add_noise(im, rng, 3)
    d = ImageDraw.Draw(im)
    # Glowing cyan Poke Ball energy circuit in center (sheet_035 / sheet_071)
    cx, cy = W // 2, H // 2 + 6
    d.line([(cx, 0), (cx, H)], fill=(42, 180, 178, 190), width=6)
    d.line([(cx, 0), (cx, H)], fill=(134, 248, 236, 220), width=2)
    d.ellipse([cx - 126, cy - 126, cx + 126, cy + 126], outline=(42, 180, 178, 220), width=7)
    d.ellipse([cx - 126, cy - 126, cx + 126, cy + 126], outline=(156, 255, 246, 255), width=2)
    # Glowing golden amber core
    d.ellipse([cx - 42, cy - 42, cx + 42, cy + 42], fill=(228, 204, 118, 255), outline=(42, 180, 178, 255), width=4)
    d.ellipse([cx - 32, cy - 32, cx + 32, cy + 32], fill=(246, 228, 152, 255))
    # Corner holo-pillars
    for px, py in [(28, 34), (W - 28, 34), (28, H - 30), (W - 28, H - 30)]:
        d.rectangle([px - 12, py - 12, px + 12, py + 12], fill=(38, 44, 58, 255), outline=(92, 236, 226, 255), width=2)
    return im


def make_amber_pillar():
    """Spear Pillar / Amber Chain Summit (for Team Talon / Sovereign Director Hale / Legendary Fossils)."""
    rng = random.Random(505)
    im = Image.new("RGBA", (W, H), (72, 68, 88, 255))
    d = ImageDraw.Draw(im)
    # Cosmic dark sky & nebula band at top
    d.rectangle([0, 0, W, 62], fill=(22, 18, 38, 255))
    for _ in range(70):
        sx, sy = rng.randint(0, W - 1), rng.randint(0, 56)
        d.point((sx, sy), fill=rng.choice([(255, 230, 160, 255), (180, 200, 255, 255), (255, 120, 160, 255)]))
    # Ancient temple flagstones
    d.rectangle([0, 56, W, H], fill=(92, 86, 108, 255))
    for y in range(60, H, 28):
        d.line([(0, y), (W, y)], fill=(70, 64, 86, 255), width=1)
        off = 18 if (y // 28) % 2 else 0
        for x in range(off, W, 36):
            d.line([(x, y), (x, min(H, y + 28))], fill=(70, 64, 86, 255), width=1)
    add_noise(im, rng, 6)
    d = ImageDraw.Draw(im)
    # Broken stone side colonnade pillars
    for y in [78, 162, 248, 326]:
        for x in [18, W - 18]:
            d.rectangle([x - 14, y - 14, x + 14, y + 14], fill=(116, 110, 134, 255), outline=(58, 52, 74, 255), width=2)
    # Central Amber Chain Altar at top
    cx = W // 2
    d.ellipse([cx - 32, 34, cx + 32, 68], fill=(120, 42, 76, 220), outline=(255, 194, 74, 255), width=2)
    # Glowing Crimson-Amber Energy Chains stretching from the altar to left & right Legendary Fossil Monoliths
    for side_x in [cx - 140, cx + 140]:
        # Ancient monolith statue silhouette
        d.polygon([(side_x - 24, 68), (side_x - 16, 18), (side_x, 8), (side_x + 16, 18), (side_x + 24, 68)], fill=(64, 60, 82, 255), outline=(146, 136, 176, 255))
        # Glowing core crystal in monolith
        d.polygon([(side_x, 22), (side_x + 7, 36), (side_x, 50), (side_x - 7, 36)], fill=(255, 188, 66, 255))
        # Energy chain arc
        d.line([(cx, 50), (side_x, 42)], fill=(232, 46, 88, 240), width=4)
        d.line([(cx, 50), (side_x, 42)], fill=(255, 206, 98, 255), width=2)
        d.line([(side_x, 42), (side_x + (-80 if side_x < cx else 80), 62)], fill=(232, 46, 88, 220), width=3)
    # Subtle rune seal in center floor
    d.ellipse([cx - 64, H // 2 - 42, cx + 64, H // 2 + 54], outline=(238, 172, 76, 80), width=2)
    d.ellipse([cx - 42, H // 2 - 24, cx + 42, H // 2 + 36], outline=(232, 76, 112, 70), width=2)
    return im


def make_ice_rink():
    rng = random.Random(606)
    im = Image.new("RGBA", (W, H), (186, 208, 226, 255))
    d = ImageDraw.Draw(im)
    # Frosty boundary walls
    d.rectangle([0, 0, W, 34], fill=(116, 132, 154, 255))
    d.rectangle([0, H - 22, W, H], fill=(116, 132, 154, 255))
    # Ice sheet with subtle diagonal specular sheen
    d.rectangle([20, 36, W - 20, H - 24], fill=(198, 218, 234, 255))
    for i in range(-H, W, 96):
        d.polygon([(i, 36), (i + 34, 36), (i - 60, H - 24), (i - 94, H - 24)], fill=(214, 232, 246, 150))
    add_noise(im, rng, 5)
    d = ImageDraw.Draw(im)
    # Frost cracks & chalk rink circles (sheet_125)
    line = (242, 250, 255, 220)
    d.rectangle([30, 46, W - 30, H - 34], outline=line, width=2)
    d.line([(W // 2, 46), (W // 2, H - 34)], fill=line, width=2)
    d.ellipse([W // 2 - 56, H // 2 - 54, W // 2 + 56, H // 2 + 54], outline=line, width=2)
    d.ellipse([110, H // 2 - 36, 182, H // 2 + 36], outline=(230, 242, 252, 160), width=2)
    d.ellipse([W - 182, H // 2 - 36, W - 110, H // 2 + 36], outline=(230, 242, 252, 160), width=2)
    # Snowdrifts in corners
    for sx, sy in [(38, 52), (W - 38, 52), (38, H - 40), (W - 38, H - 40)]:
        d.ellipse([sx - 26, sy - 14, sx + 26, sy + 14], fill=(236, 246, 255, 220))
    return im


ARENAS = [
    ("island_beach", make_island_beach),
    ("stadium_dirt", make_stadium_dirt),
    ("turf_stadium", make_turf_stadium),
    ("tech_gym", make_tech_gym),
    ("amber_pillar", make_amber_pillar),
    ("ice_rink", make_ice_rink),
]

os.makedirs(OUT_DIR, exist_ok=True)
thumbs = []
for key, fn in ARENAS:
    im = fn()
    p = os.path.join(OUT_DIR, f"{key}.png")
    im.save(p)
    thumbs.append((key, im.resize((320, 180), Image.NEAREST)))
    print("Saved", p, im.size)

sheet = Image.new("RGBA", (960, 360), (14, 16, 24, 255))
for i, (key, th) in enumerate(thumbs):
    sheet.paste(th, ((i % 3) * 320, (i // 3) * 180))
os.makedirs(os.path.dirname(PREVIEW), exist_ok=True)
sheet.save(PREVIEW)
print("Saved preview:", PREVIEW)
