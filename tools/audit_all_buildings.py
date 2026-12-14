import glob
import json
import os
from PIL import Image, ImageDraw

ROOT = r"F:\CritterClash"
OBJ_DIR = os.path.join(ROOT, "game", "art", "world")
MAPS_DIR = os.path.join(ROOT, "game", "world", "maps")

# Collect all sprites used on outdoor maps
outdoor_objs = set()
for p in glob.glob(os.path.join(MAPS_DIR, "*.json")):
    m = json.load(open(p, encoding="utf-8"))
    if m.get("outdoor", True):
        for o in m.get("objects", []):
            outdoor_objs.add(o["sprite"])

# Sort with buildings/large sprites first
items = []
for name in sorted(outdoor_objs):
    p = os.path.join(OBJ_DIR, name + ".png")
    if os.path.exists(p):
        im = Image.open(p).convert("RGBA")
        items.append((name, im))

# Filter to buildings / structures (>= 32px wide or building-like names)
bldgs = [it for it in items if it[1].width >= 32 or any(k in it[0] for k in ("house", "gym", "lab", "shop", "mill", "tower", "station", "hut", "barn", "shrine", "arch", "gate", "dock", "boat"))]
print(f"Outdoor structures ({len(bldgs)}):", [(n, im.size) for n, im in bldgs])

cols = 4
rows = (len(bldgs) + cols - 1) // cols
cw, ch = 260, 220
sheet = Image.new("RGBA", (cols * cw, rows * ch), (42, 68, 46, 255))
dr = ImageDraw.Draw(sheet)

for idx, (name, im) in enumerate(bldgs):
    r, c = divmod(idx, cols)
    x0, y0 = c * cw, r * ch
    dr.rectangle([x0 + 4, y0 + 4, x0 + cw - 5, y0 + ch - 5], outline=(180, 210, 180, 255))
    dr.text((x0 + 10, y0 + 8), f"{name} ({im.width}x{im.height})", fill=(255, 240, 140, 255))
    # Draw at 2x nearest (or fit inside cell)
    sc = min(2.0, (cw - 20) / im.width, (ch - 36) / im.height)
    nw, nh = max(1, int(round(im.width * sc))), max(1, int(round(im.height * sc)))
    rs = im.resize((nw, nh), Image.NEAREST)
    sheet.alpha_composite(rs, (x0 + (cw - nw) // 2, y0 + 28 + (ch - 36 - nh) // 2))

out_p = os.path.join(ROOT, "docs", "art_tests", "audit_all_buildings.png")
sheet.save(out_p)
print("Saved:", out_p)
