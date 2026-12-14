"""
Cleanly chroma-key the 100% original generated Gen-5 pixel art for player_a, player_b, and professor,
remove any magenta halo cleanly, and export crisp pixel-art sprites to:
  - game/art/showdown/<id>.png   (180x180 high-res Character Select / VS portrait)
  - game/art/portraits/<id>.png  (144x144 Intro Screen & Dialogue portrait — 100% identical!)
  - game/art/trainers/<id>.png   (74x74 PB Ranked battle arena edge sprite)
  - game/art/world/<id>_down.png, _up.png, _side.png, and 128x128 4x4 _walk.png
"""
import glob, os
import numpy as np
from PIL import Image, ImageDraw
from collections import deque

BRAIN_DIR = r"C:\Users\hermb\.gemini\antigravity-cli\brain\ebb8f371-7a97-4976-b49a-84fd2d9354f6"
ROOT = r"F:\CritterClash\game\art"
SHOW_DIR = os.path.join(ROOT, "showdown")
PORT_DIR = os.path.join(ROOT, "portraits")
TR_DIR = os.path.join(ROOT, "trainers")
WORLD_DIR = os.path.join(ROOT, "world")
PREVIEW = r"F:\CritterClash\docs\art_tests\original_heroes_final.png"


def remove_magenta_bg(path):
    """Flood-fill magenta chroma key from image borders + defringe 1px magenta halo cleanly."""
    im = Image.open(path).convert("RGBA")
    arr = np.array(im)
    h, w, _ = arr.shape
    r, g, b = arr[:, :, 0].astype(int), arr[:, :, 1].astype(int), arr[:, :, 2].astype(int)
    # Magenta pixels: high R, high B, low G
    is_mag = (r > 165) & (b > 165) & (g < 115) & ((r + b) - 2 * g > 190)

    # Flood-fill from all 4 borders so interior magenta (if any) is protected
    visited = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_mag[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if is_mag[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    while q:
        cy, cx = q.popleft()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_mag[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    # Also clear any enclosed magenta holes (e.g. between legs/arms) that are strong pure magenta
    strong_mag = (r > 205) & (b > 205) & (g < 80)
    bg = visited | strong_mag
    arr[bg, 3] = 0

    # Defringe 1-2px magenta-tinted anti-alias border pixels touching transparent background
    for _ in range(2):
        alpha = arr[:, :, 3] > 0
        dil_bg = np.zeros_like(alpha)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            y0, y1 = max(0, dy), h + min(0, dy)
            x0, x1 = max(0, dx), w + min(0, dx)
            dil_bg[y0:y1, x0:x1] |= (~alpha[y0 - dy:y1 - dy, x0 - dx:x1 - dx])
        r2, g2, b2 = arr[:, :, 0].astype(int), arr[:, :, 1].astype(int), arr[:, :, 2].astype(int)
        fringe = alpha & dil_bg & ((r2 + b2) - 2 * g2 > 90) & (r2 > 110) & (b2 > 110)
        arr[fringe, 3] = 0

    return Image.fromarray(arr, "RGBA")


def crisp_fit(im, size, pad=4, crisp_outline=True):
    bb = im.getbbox()
    if not bb:
        return Image.new("RGBA", size, (0, 0, 0, 0))
    crop = im.crop(bb)
    sc = min((size[0] - pad * 2) / max(1, crop.width), (size[1] - pad * 2) / max(1, crop.height))
    nw, nh = max(1, int(round(crop.width * sc))), max(1, int(round(crop.height * sc)))
    # Use LANCZOS for clean downsampling from 1024px then harden alpha for crisp pixel edges
    res = crop.resize((nw, nh), Image.LANCZOS)
    rarr = np.array(res)
    rarr[:, :, 3] = np.where(rarr[:, :, 3] >= 120, 255, 0).astype(np.uint8)
    # Remove any faint magenta cast on remaining opaque edge pixels
    m = rarr[:, :, 3] > 0
    rr, gg, bb2 = rarr[:, :, 0].astype(int), rarr[:, :, 1].astype(int), rarr[:, :, 2].astype(int)
    pink = m & ((rr + bb2) - 2 * gg > 115) & (rr > 140) & (bb2 > 140)
    rarr[pink, 3] = 0
    res = Image.fromarray(rarr, "RGBA")
    out = Image.new("RGBA", size, (0, 0, 0, 0))
    ox = (size[0] - nw) // 2
    oy = size[1] - nh - pad
    out.alpha_composite(res, (ox, oy))
    if crisp_outline:
        arr = np.array(out)
        a = arr[:, :, 3] > 20
        o2 = arr.copy()
        hh, ww = a.shape
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            sh = np.zeros_like(a)
            y0, y1 = max(0, dy), hh + min(0, dy)
            x0, x1 = max(0, dx), ww + min(0, dx)
            sh[y0:y1, x0:x1] = a[y0 - dy:y1 - dy, x0 - dx:x1 - dx]
            o2[sh & (~a)] = (20, 18, 28, 255)
        out = Image.fromarray(o2, "RGBA")
    return out


def make_overworld_and_walk(clean_im):
    down = crisp_fit(clean_im, (28, 34), pad=1, crisp_outline=True)
    side = down.copy()
    # Up view: cover warm face pixels with hair tone from top of head
    up = down.copy()
    arr = np.array(up)
    top_slice = arr[3:10, 9:19]
    op = top_slice[top_slice[:, :, 3] > 20]
    hair = np.median(op[:, :3], axis=0).astype(np.uint8) if len(op) > 0 else np.array([52, 42, 36], dtype=np.uint8)
    for y in range(6, 15):
        for x in range(8, 20):
            if arr[y, x, 3] > 20:
                rr, gg, bb2 = int(arr[y, x, 0]), int(arr[y, x, 1]), int(arr[y, x, 2])
                if rr > 175 and gg > 120 and bb2 > 85 and rr > bb2 + 18:
                    arr[y, x, :3] = hair
    up = Image.fromarray(arr, "RGBA")

    # 128x128 4x4 IF2 walk sheet (32x32 cells: down, left, right, up x 4 stride frames)
    sheet = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    left = side.transpose(Image.FLIP_LEFT_RIGHT)
    for r, base in enumerate([down, left, side, up]):
        fr = crisp_fit(base, (32, 32), pad=0, crisp_outline=False)
        for c in range(4):
            if c in (0, 2):
                cell = fr
            else:
                a2 = np.array(fr)
                st = np.zeros_like(a2)
                st[0:22, :] = a2[1:23, :]
                dx = -1 if c == 1 else 1
                if dx > 0:
                    st[22:32, dx:] = a2[22:32, :-dx]
                else:
                    st[22:32, :dx] = a2[22:32, -dx:]
                cell = Image.fromarray(st, "RGBA")
            sheet.alpha_composite(cell, (c * 32, r * 32))
    return down, up, side, sheet


def latest_match(prefix):
    hits = sorted(glob.glob(os.path.join(BRAIN_DIR, f"{prefix}*.jpg")) + glob.glob(os.path.join(BRAIN_DIR, f"{prefix}*.png")))
    return hits[-1] if hits else None


thumbs = []
for cid, pref in [("player_a", "orig_player_a"), ("player_b", "orig_player_b"), ("professor", "orig_professor")]:
    src = latest_match(pref)
    if not src:
        print(f"MISSING {cid} ({pref})")
        continue
    clean = remove_magenta_bg(src)
    show = crisp_fit(clean, (180, 180), pad=6, crisp_outline=True)
    port = crisp_fit(clean, (144, 144), pad=4, crisp_outline=True)
    tr = crisp_fit(clean, (74, 74), pad=2, crisp_outline=True)
    down, up, side, walk = make_overworld_and_walk(clean)

    show.save(os.path.join(SHOW_DIR, f"{cid}.png"))
    port.save(os.path.join(PORT_DIR, f"{cid}.png"))
    tr.save(os.path.join(TR_DIR, f"{cid}.png"))
    down.save(os.path.join(WORLD_DIR, f"{cid}_down.png"))
    up.save(os.path.join(WORLD_DIR, f"{cid}_up.png"))
    side.save(os.path.join(WORLD_DIR, f"{cid}_side.png"))
    walk.save(os.path.join(WORLD_DIR, f"{cid}_walk.png"))
    thumbs.append((cid, show, walk))
    print(f"Installed 100% original art for {cid} from {os.path.basename(src)}")

if thumbs:
    sheet = Image.new("RGBA", (len(thumbs) * 220, 355), (20, 22, 34, 255))
    dr = ImageDraw.Draw(sheet)
    for i, (cid, show, walk) in enumerate(thumbs):
        x = i * 220
        dr.rectangle([x + 6, 6, x + 214, 349], fill=(30, 34, 50, 255), outline=(218, 174, 74, 255))
        sheet.alpha_composite(show, (x + 20, 10))
        sheet.alpha_composite(walk, (x + 46, 198))
        dr.text((x + 16, 330), f"{cid} (100% original)", fill=(255, 228, 142, 255))
    sheet.save(PREVIEW)
    print("Saved preview:", PREVIEW)
