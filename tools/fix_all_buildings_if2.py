import os
import colorsys
from PIL import Image
import numpy as np

ROOT = r"F:\CritterClash"
OBJ_DIR = os.path.join(ROOT, "game", "art", "world")
RUSTBORO = r"D:\InfiniteFusion2\Graphics\Tilesets\town_rustboro.png"
SLATEPORT = r"D:\InfiniteFusion2\Graphics\Tilesets\town_slateport.png"

rb = Image.open(RUSTBORO).convert("RGBA")
sp = Image.open(SLATEPORT).convert("RGBA")


def crop_trim(img, box):
    c = img.crop(box)
    bb = c.getbbox()
    return c.crop(bb) if bb else c


def fit_size(img, max_w, max_h):
    sc = min(max_w / img.width, max_h / img.height)
    nw = max(1, int(round(img.width * sc)))
    nh = max(1, int(round(img.height * sc)))
    return img.resize((nw, nh), Image.NEAREST)


def shift_roof(img, target_hue_deg, sat_mult=0.85, val_mult=0.95):
    """Gently recolor only the warm orange/brown roof pixels of the IF2 Gym without touching stone/glass/white."""
    arr = np.array(img.convert("RGBA"), dtype=np.float32)
    out = arr.copy()
    h, w, _ = arr.shape
    for y in range(h):
        for x in range(w):
            a = arr[y, x, 3]
            if a < 10:
                continue
            r, g, b = arr[y, x, 0] / 255.0, arr[y, x, 1] / 255.0, arr[y, x, 2] / 255.0
            hh, ss, vv = colorsys.rgb_to_hsv(r, g, b)
            deg = hh * 360.0
            # Orange/brown roof tiles are ~15..45 deg with decent saturation
            if 12.0 <= deg <= 48.0 and ss > 0.28 and vv > 0.20:
                nh = (target_hue_deg % 360.0) / 360.0
                ns = min(1.0, ss * sat_mult)
                nv = min(1.0, vv * val_mult)
                nr, ng, nb = colorsys.hsv_to_rgb(nh, ns, nv)
                out[y, x, 0] = nr * 255.0
                out[y, x, 1] = ng * 255.0
                out[y, x, 2] = nb * 255.0
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")


# 1) accord_tower.png: Sleek full IF2 Rustboro corporate tower
accord_src = crop_trim(rb, (16, 6496, 212, 6752))
accord_im = fit_size(accord_src, 84, 118)
accord_im.save(os.path.join(OBJ_DIR, "accord_tower.png"))
print("Saved accord_tower.png:", accord_im.size)

# 1b) windmill.png: Spotless chroma-keyed IF2-style pixel-art windmill!
wm_src = Image.open(r"C:\Users\hermb\.gemini\antigravity-cli\brain\ebb8f371-7a97-4976-b49a-84fd2d9354f6\windmill_sprite_v2_1797188067584.jpg").convert("RGBA")
wm_arr = np.array(wm_src, dtype=np.int16)
r, g, b = wm_arr[:, :, 0], wm_arr[:, :, 1], wm_arr[:, :, 2]
bg_mask = (r > 155) & (b > 155) & (g < 115) & ((r - g) > 65) & ((b - g) > 65)
wm_arr[bg_mask, 3] = 0
for _ in range(2):
    trans = wm_arr[:, :, 3] == 0
    near = np.zeros_like(trans)
    near[1:, :] |= trans[:-1, :]
    near[:-1, :] |= trans[1:, :]
    near[:, 1:] |= trans[:, :-1]
    near[:, :-1] |= trans[:, 1:]
    fringe = near & (~trans) & (wm_arr[:, :, 0] > 120) & (wm_arr[:, :, 2] > 120) & (wm_arr[:, :, 1] < 120) & ((wm_arr[:, :, 0] - wm_arr[:, :, 1]) > 35)
    wm_arr[fringe, 3] = 0
wm_clean = Image.fromarray(wm_arr.astype(np.uint8), "RGBA")
bb = wm_clean.getbbox()
if bb:
    wm_clean = wm_clean.crop(bb)
wm_im = wm_clean.resize((68, 92), Image.LANCZOS)
# Sharpen alpha edge so it blends crisp like pixel art
wm_a = np.array(wm_im)
wm_a[:, :, 3] = np.where(wm_a[:, :, 3] >= 128, 255, 0)
wm_im = Image.fromarray(wm_a, "RGBA")
wm_im.save(os.path.join(OBJ_DIR, "windmill.png"))
print("Saved IF2-style windmill.png:", wm_im.size)

# 2) strata_tower.png: Grand 3-story IF2 Rustboro HQ building
strata_src = crop_trim(rb, (16, 6192, 212, 6492))
strata_im = fit_size(strata_src, 96, 130)
strata_im.save(os.path.join(OBJ_DIR, "strata_tower.png"))
print("Saved strata_tower.png:", strata_im.size)

# 3) drill_rig.png: Authentic IF2 industrial 3-smokestack stone factory/rig
drill_src = crop_trim(rb, (0, 8750, 256, 9040))
drill_im = fit_size(drill_src, 78, 86)
drill_im.save(os.path.join(OBJ_DIR, "drill_rig.png"))
print("Saved drill_rig.png:", drill_im.size)

# 4) city_house.png: Distinct IF2 Slateport blue-roofed town house
city_src = crop_trim(sp, (16, 4672, 176, 4864))
city_im = fit_size(city_src, 78, 74)
city_im.save(os.path.join(OBJ_DIR, "city_house.png"))
print("Saved city_house.png:", city_im.size)

# 5) market_stall.png: Authentic IF2 Slateport striped outdoor market stall
stall_src = crop_trim(sp, (0, 4864, 96, 4992))
stall_im = fit_size(stall_src, 52, 64)
stall_im.save(os.path.join(OBJ_DIR, "market_stall.png"))
print("Saved market_stall.png:", stall_im.size)

# 6) Refine neon-shifted meadow_ring.png and lantern_hall.png using clean IF2 Gym base
gym_base = crop_trim(rb, (0, 5016, 256, 5248))
gym_fit = fit_size(gym_base, 130, 128)
meadow_im = shift_roof(gym_fit, target_hue_deg=118.0, sat_mult=0.72, val_mult=0.90)  # natural sage forest green
meadow_im.save(os.path.join(OBJ_DIR, "meadow_ring.png"))
print("Saved refined meadow_ring.png:", meadow_im.size)

lantern_im = shift_roof(gym_fit, target_hue_deg=258.0, sat_mult=0.65, val_mult=0.82)  # rich twilight indigo
lantern_im.save(os.path.join(OBJ_DIR, "lantern_hall.png"))
print("Saved refined lantern_hall.png:", lantern_im.size)

# 7) Trim dead vertical padding off barn_lab.png & fossil_museum.png so they align cleanly
for fn in ("barn_lab.png", "fossil_museum.png"):
    p = os.path.join(OBJ_DIR, fn)
    im = Image.open(p).convert("RGBA")
    bb = im.getbbox()
    if bb:
        im = im.crop(bb)
        im.save(p)
        print(f"Trimmed {fn}:", im.size)
