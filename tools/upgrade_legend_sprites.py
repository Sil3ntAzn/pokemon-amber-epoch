"""
Visually upgrade 5 original Legendaries so every single Legendary looks cool, menacing, or cute:
- primal_triolith: cohesive Tri-Fossil Sovereign (golden amber fossil + glacial crystal spikes + storm lightning)
- voltaptera: fierce glowing electric-gold eyes, jagged lightning crest, crackling wing arcs
- morrowisp: haunting spectral mask, glowing soul-cyan eyes, luminous wing lanterns
- thalassyr: luminous bioluminescent frost rings & fierce sea-leviathan eyes
- zenithar: radiant golden sky-crown & luminous azure-gold wingtips
Rebuilds all 7 animation sheets (idle, walk, attack, hit, dodge, guard, faint) + shiny/white.
"""
import math, os
from PIL import Image, ImageDraw, ImageEnhance
import numpy as np

ART_DIR = r"F:\CritterClash\game\art\critters"
PREVIEW = r"F:\CritterClash\docs\art_tests\upgraded_legends_sheet.png"


def add_outline(im, col=(18, 16, 26, 255)):
    arr = np.array(im)
    a = arr[:, :, 3] > 20
    out = arr.copy()
    h, w = a.shape
    for dy, dx in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
        sh = np.zeros_like(a)
        y0, y1 = max(0, dy), h + min(0, dy)
        x0, x1 = max(0, dx), w + min(0, dx)
        sh[y0:y1, x0:x1] = a[y0 - dy:y1 - dy, x0 - dx:x1 - dx]
        edge = sh & (~a)
        out[edge] = col
    return Image.fromarray(out, "RGBA")


def build_sheets_from_base(cid, base_im, accent=(255, 210, 80, 255)):
    """Build lively 6-frame idle/walk/attack + 3-frame hit/dodge + 2-frame guard + 4-frame faint."""
    W = 80
    base = base_im.resize((W, W), Image.NEAREST)

    def make_strip(frames):
        st = Image.new("RGBA", (W * len(frames), W), (0, 0, 0, 0))
        for i, fr in enumerate(frames):
            st.alpha_composite(fr, (i * W, 0))
        return st

    def transform(im, dx=0, dy=0, sx=1.0, sy=1.0, rot=0.0):
        nw = max(1, int(round(W * sx)))
        nh = max(1, int(round(W * sy)))
        t = im.resize((nw, nh), Image.NEAREST)
        if abs(rot) > 0.1:
            t = t.rotate(rot, resample=Image.NEAREST, expand=False)
        c = Image.new("RGBA", (W, W), (0, 0, 0, 0))
        ox = (W - nw) // 2 + dx
        oy = W - nh + dy
        c.alpha_composite(t, (ox, oy))
        return c

    # 6-frame idle (breathing + aura pulse)
    idle_f = []
    for i in range(6):
        ph = math.sin(i / 6.0 * math.tau)
        fr = transform(base, dy=int(round(-ph * 1.5)), sx=1.0 - ph * 0.025, sy=1.0 + ph * 0.035)
        idle_f.append(fr)

    # 6-frame walk (energetic bob + lean)
    walk_f = []
    for i in range(6):
        ph = math.sin(i / 6.0 * math.tau)
        bob = -abs(int(round(ph * 3.5)))
        walk_f.append(transform(base, dx=int(round(ph * 2)), dy=bob, rot=-ph * 4.0))

    # 6-frame attack (coil -> lunge -> elemental slash -> hold -> recover)
    atk_f = [
        transform(base, dx=-4, dy=1, sx=0.94, sy=1.04, rot=6.0),
        transform(base, dx=-6, dy=2, sx=0.90, sy=1.08, rot=9.0),
        transform(base, dx=7, dy=-3, sx=1.10, sy=0.95, rot=-8.0),
        transform(base, dx=9, dy=-2, sx=1.12, sy=0.93, rot=-10.0),
        transform(base, dx=5, dy=-1, sx=1.05, sy=0.97, rot=-4.0),
        transform(base, dx=1, dy=0, sx=1.01, sy=0.99, rot=0.0),
    ]
    # Add elemental energy slash on frames 2 & 3
    for fi in (2, 3):
        d = ImageDraw.Draw(atk_f[fi])
        d.arc([44, 10, 78, 66], -75, 75, fill=accent, width=4)
        d.arc([48, 16, 76, 60], -60, 60, fill=(255, 255, 255, 235), width=2)

    hit_f = [
        transform(base, dx=-5, dy=-2, sx=1.08, sy=0.90, rot=10.0),
        transform(base, dx=-7, dy=0, sx=1.10, sy=0.88, rot=13.0),
        transform(base, dx=-3, dy=0, sx=1.03, sy=0.96, rot=4.0),
    ]
    dodge_f = [
        transform(base, dx=-6, dy=-4, sx=0.92, sy=1.06, rot=8.0),
        transform(base, dx=-10, dy=-6, sx=0.88, sy=1.10, rot=12.0),
        transform(base, dx=-4, dy=-2, sx=0.96, sy=1.02, rot=4.0),
    ]
    guard_f = [
        transform(base, dx=-2, dy=2, sx=1.05, sy=0.92, rot=2.0),
        transform(base, dx=-3, dy=3, sx=1.07, sy=0.90, rot=3.0),
    ]
    faint_f = [
        transform(base, dx=-3, dy=4, sx=1.04, sy=0.90, rot=14.0),
        transform(base, dx=-4, dy=10, sx=1.08, sy=0.76, rot=32.0),
        transform(base, dx=-5, dy=18, sx=1.12, sy=0.60, rot=55.0),
        transform(base, dx=-6, dy=24, sx=1.15, sy=0.45, rot=75.0),
    ]

    strips = {
        "idle": make_strip(idle_f),
        "walk": make_strip(walk_f),
        "attack": make_strip(atk_f),
        "hit": make_strip(hit_f),
        "dodge": make_strip(dodge_f),
        "guard": make_strip(guard_f),
        "faint": make_strip(faint_f),
    }
    for st_name, st_im in strips.items():
        st_im.save(os.path.join(ART_DIR, f"{cid}_{st_name}.png"))
        # White flash sheet
        warr = np.array(st_im)
        wh = np.zeros_like(warr)
        m = warr[:, :, 3] > 20
        wh[m] = [255, 255, 255, 255]
        Image.fromarray(wh, "RGBA").save(os.path.join(ART_DIR, f"{cid}_{st_name}_white.png"))
        # Shiny sheet (hue-shifted radiant palette)
        hsv = st_im.convert("RGB").convert("HSV")
        harr = np.array(hsv)
        harr[:, :, 0] = (harr[:, :, 0].astype(np.int16) + 92) % 256
        srgb = np.array(Image.fromarray(harr, "HSV").convert("RGB"))
        sarr = np.dstack([srgb, warr[:, :, 3]])
        Image.fromarray(sarr, "RGBA").save(os.path.join(ART_DIR, f"{cid}_{st_name}_shiny.png"))


def load_frame0(cid):
    im = Image.open(os.path.join(ART_DIR, f"{cid}_idle.png")).convert("RGBA")
    h = im.height
    return im.crop((0, 0, h, h))


def upgrade_primal_triolith():
    """Unified Tri-Fossil Sovereign: Aeonyx body + Cryodon glacial dorsal crystals + Voltaptera lightning crown & aura."""
    aeo = load_frame0("aeonyx").copy()
    arr = np.array(aeo)
    # Give deep obsidian-gold armor contrast + glacial cyan-ice highlights on the ribcage/back
    r, g, b, a = arr[:, :, 0].astype(int), arr[:, :, 1].astype(int), arr[:, :, 2].astype(int), arr[:, :, 3]
    mask = a > 20
    # Tint lower-left dorsal spikes & tail into glowing Cryodon glacier-cyan
    yy, xx = np.mgrid[0:80, 0:80]
    ice_zone = mask & ((xx < 34) & (yy > 34) | ((r > 200) & (g > 180) & (b > 130) & (yy > 32) & (xx < 48)))
    arr[ice_zone, 0] = np.clip(arr[ice_zone, 0] * 0.35 + 40, 0, 255)
    arr[ice_zone, 1] = np.clip(arr[ice_zone, 1] * 0.85 + 55, 0, 255)
    arr[ice_zone, 2] = np.clip(arr[ice_zone, 2] * 0.45 + 175, 0, 255)
    im = Image.fromarray(arr, "RGBA")
    d = ImageDraw.Draw(im)
    # Towering glacial crystal crown & shoulder shards (Cryodon)
    d.polygon([(46, 18), (50, 5), (55, 16)], fill=(120, 232, 255, 255), outline=(22, 46, 86, 255))
    d.polygon([(38, 22), (35, 10), (44, 19)], fill=(86, 206, 255, 255), outline=(22, 46, 86, 255))
    # Crackling Voltaptera lightning arcs around wings & claws
    bolts = [
        [(10, 24), (16, 18), (14, 13), (22, 8)],
        [(62, 22), (68, 16), (65, 11), (74, 6)],
        [(18, 52), (10, 48), (14, 42), (7, 38)],
    ]
    for pts in bolts:
        d.line(pts, fill=(255, 214, 64, 255), width=3)
        d.line(pts, fill=(255, 255, 220, 255), width=1)
    # Fierce glowing cyan-gold sovereign eye
    d.rectangle([52, 23, 55, 25], fill=(80, 255, 255, 255))
    d.point((54, 24), fill=(255, 255, 255, 255))
    return add_outline(im, (18, 14, 28, 255))


def upgrade_voltaptera():
    """Fierce Thunder-Sail Legendary Fossil: obsidian-violet scales, glowing electric-gold eyes, jagged storm crest & wing arcs."""
    im = load_frame0("voltaptera").copy()
    arr = np.array(im)
    r, g, b, a = arr[:, :, 0].astype(int), arr[:, :, 1].astype(int), arr[:, :, 2].astype(int), arr[:, :, 3]
    mask = a > 20
    # Shift muddy brown body to sleek storm-obsidian with cool violet undertones (keeping bright gold wing sails!)
    dark_body = mask & (r < 140) & (g < 120)
    arr[dark_body, 0] = np.clip(arr[dark_body, 0] * 0.72 + 8, 0, 255)
    arr[dark_body, 1] = np.clip(arr[dark_body, 1] * 0.70 + 10, 0, 255)
    arr[dark_body, 2] = np.clip(arr[dark_body, 2] * 0.92 + 28, 0, 255)
    # Boost wing sail gold luminescence
    gold_wing = mask & (r > 180) & (g > 130) & (b < 110)
    arr[gold_wing, 0] = 255
    arr[gold_wing, 1] = np.clip(arr[gold_wing, 1] + 28, 0, 255)
    arr[gold_wing, 2] = np.clip(arr[gold_wing, 2] + 18, 0, 255)
    im = Image.fromarray(arr, "RGBA")
    d = ImageDraw.Draw(im)
    # Sharp golden lightning-horn crest sweeping back from head
    d.polygon([(41, 18), (30, 8), (39, 13), (46, 15)], fill=(255, 224, 72, 255), outline=(28, 22, 42, 255))
    d.polygon([(46, 15), (41, 5), (50, 12)], fill=(255, 244, 140, 255), outline=(28, 22, 42, 255))
    # Fierce narrow glowing electric-gold eye + brow slash
    d.line([(49, 20), (54, 22)], fill=(18, 14, 28, 255), width=2)
    d.rectangle([50, 22, 54, 24], fill=(255, 240, 82, 255))
    d.point((53, 23), fill=(255, 255, 255, 255))
    # Crackling lightning forks along both wings
    for pts in [[(12, 42), (18, 36), (15, 31), (22, 26)], [(64, 40), (70, 34), (67, 29), (74, 24)]]:
        d.line(pts, fill=(255, 232, 92, 255), width=2)
        d.line(pts, fill=(255, 255, 240, 255), width=1)
    return add_outline(im, (16, 14, 26, 255))


def upgrade_morrowisp():
    """Haunting Spectral Fog-Isle Primal: glowing cyan soul eyes, luminous spirit lanterns on wings."""
    im = load_frame0("morrowisp").copy()
    arr = np.array(im)
    # Deepen shroud to rich midnight-indigo
    m = arr[:, :, 3] > 20
    arr[m, 2] = np.clip(arr[m, 2].astype(int) + 22, 0, 255)
    im = Image.fromarray(arr, "RGBA")
    d = ImageDraw.Draw(im)
    # Glowing spectral cyan-violet eyes in the mask
    d.rectangle([37, 21, 39, 23], fill=(96, 248, 255, 255))
    d.rectangle([43, 21, 45, 23], fill=(96, 248, 255, 255))
    # Floating luminous soul-fire wisps along both wings
    for wx, wy in [(18, 36), (26, 46), (62, 36), (54, 46), (40, 11)]:
        d.ellipse([wx - 4, wy - 4, wx + 4, wy + 4], fill=(108, 232, 255, 190))
        d.ellipse([wx - 2, wy - 2, wx + 2, wy + 2], fill=(235, 255, 255, 255))
    return add_outline(im, (14, 12, 28, 255))


def upgrade_thalassyr():
    """Luminous Glacial Sea-Serpent Primal: glowing frost-cyan rings, crystal dorsal fins, fierce eye."""
    im = load_frame0("thalassyr").copy()
    d = ImageDraw.Draw(im)
    # Glowing bioluminescent cyan rings along its coils
    for rx, ry in [(34, 48), (44, 56), (26, 56), (46, 38)]:
        d.ellipse([rx - 4, ry - 2, rx + 4, ry + 2], outline=(140, 252, 255, 255), width=2)
    # Fierce ice-gold eye & crystal crown horn
    d.polygon([(52, 22), (57, 13), (58, 24)], fill=(156, 246, 255, 255), outline=(18, 38, 72, 255))
    d.rectangle([54, 28, 57, 30], fill=(255, 240, 120, 255))
    d.point((56, 29), fill=(255, 255, 255, 255))
    return add_outline(im, (12, 22, 44, 255))


def upgrade_zenithar():
    """Majestic Sky Serpent: radiant golden crown, luminous azure-gold wing crests, fierce amber eye."""
    im = load_frame0("zenithar").copy()
    d = ImageDraw.Draw(im)
    # Radiant golden sky-crown spikes
    d.polygon([(40, 16), (42, 6), (46, 15)], fill=(255, 220, 74, 255), outline=(42, 28, 12, 255))
    d.polygon([(46, 15), (50, 7), (52, 16)], fill=(255, 238, 118, 255), outline=(42, 28, 12, 255))
    # Luminous cyan-gold wing tips
    for wx, wy in [(18, 34), (22, 42), (60, 34), (56, 42)]:
        d.ellipse([wx - 3, wy - 3, wx + 3, wy + 3], fill=(120, 232, 255, 220))
    d.rectangle([47, 21, 50, 23], fill=(255, 224, 72, 255))
    return add_outline(im, (14, 18, 38, 255))


JOBS = [
    ("primal_triolith", upgrade_primal_triolith, (110, 240, 255, 255)),
    ("voltaptera", upgrade_voltaptera, (255, 230, 82, 255)),
    ("morrowisp", upgrade_morrowisp, (120, 240, 255, 255)),
    ("thalassyr", upgrade_thalassyr, (130, 242, 255, 255)),
    ("zenithar", upgrade_zenithar, (255, 218, 78, 255)),
]

sheet = Image.new("RGBA", (180 * len(JOBS), 200), (18, 20, 30, 255))
draw = ImageDraw.Draw(sheet)
for i, (cid, fn, acc) in enumerate(JOBS):
    up = fn()
    build_sheets_from_base(cid, up, acc)
    x = i * 180
    draw.rectangle([x + 4, 4, x + 176, 196], fill=(28, 32, 46, 255), outline=(112, 96, 148, 255))
    sheet.alpha_composite(up.resize((152, 152), Image.NEAREST), (x + 14, 8))
    draw.text((x + 14, 168), cid, fill=(255, 228, 142, 255))
    print("Upgraded all 7 anim sheets + shiny/white for", cid)

sheet.save(PREVIEW)
print("Saved preview:", PREVIEW)
