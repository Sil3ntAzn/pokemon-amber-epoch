import os
from PIL import Image, ImageDraw
import numpy as np

ROOT = r"F:\CritterClash"
BRAIN = r"C:\Users\hermb\.gemini\antigravity-cli\brain\ebb8f371-7a97-4976-b49a-84fd2d9354f6"

SOURCES = {
    "ezra": os.path.join(BRAIN, "warden_ezra_sprite_1797156829450.jpg"),
    "bram": os.path.join(BRAIN, "warden_bram_sprite_1797156825045.jpg"),
    "lys": os.path.join(BRAIN, "warden_lys_sprite_1797156832180.jpg"),
    "tobi": os.path.join(BRAIN, "warden_tobi_sprite_1797156830456.jpg"),
    "mika": os.path.join(BRAIN, "warden_mika_sprite_1797156827876.jpg"),
    "odessa": os.path.join(BRAIN, "warden_odessa_sprite_1797156826796.jpg"),
    "juno": os.path.join(BRAIN, "warden_juno_sprite_1797156852437.jpg"),
    "council_ash": os.path.join(BRAIN, "councillor_ash_sprite_1797156852664.jpg"),
    "council_nerei": os.path.join(BRAIN, "councillor_nerei_sprite_1797156851831.jpg"),
    "council_sylvan": os.path.join(BRAIN, "councillor_sylvan_sprite_1797156852931.jpg"),
    "council_vex": os.path.join(BRAIN, "councillor_vex_sprite_1797156856689.jpg"),
    "wren": os.path.join(BRAIN, "aunt_wren_sprite_1797156854336.jpg"),
}


def chroma_key_magenta(img):
    arr = np.array(img.convert("RGBA"), dtype=np.int16)
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]
    is_bg = (r > 155) & (b > 155) & (g < 115) & ((r - g) > 65) & ((b - g) > 65)
    out = arr.copy()
    out[is_bg, 3] = 0

    for _ in range(2):
        alpha = out[:, :, 3]
        trans = alpha == 0
        near = np.zeros_like(trans)
        near[1:, :] |= trans[:-1, :]
        near[:-1, :] |= trans[1:, :]
        near[:, 1:] |= trans[:, :-1]
        near[:, :-1] |= trans[:, 1:]
        fringe = near & (~trans) & (out[:, :, 0] > 120) & (out[:, :, 2] > 120) & (out[:, :, 1] < 120) & ((out[:, :, 0] - out[:, :, 1]) > 35)
        out[fringe, 3] = 0

    alpha = out[:, :, 3]
    trans = alpha == 0
    near = np.zeros_like(trans)
    near[1:, :] |= trans[:-1, :]
    near[:-1, :] |= trans[1:, :]
    near[:, 1:] |= trans[:, :-1]
    near[:, :-1] |= trans[:, 1:]
    edge = near & (~trans) & ((out[:, :, 0] - out[:, :, 1]) > 25) & ((out[:, :, 2] - out[:, :, 1]) > 25)
    out[edge, 0] = np.minimum(out[edge, 0], out[edge, 1] + 20)
    out[edge, 2] = np.minimum(out[edge, 2], out[edge, 1] + 20)

    res = Image.fromarray(out.astype(np.uint8), "RGBA")
    bb = res.getbbox()
    return res.crop(bb) if bb else res


def fit_box(img, target_w, target_h, pad=4):
    avail_w = target_w - pad * 2
    avail_h = target_h - pad * 2
    sc = min(avail_w / img.width, avail_h / img.height)
    nw = max(1, int(round(img.width * sc)))
    nh = max(1, int(round(img.height * sc)))
    rs = img.resize((nw, nh), Image.LANCZOS)
    canvas = Image.new("RGBA", (target_w, target_h), (0, 0, 0, 0))
    canvas.alpha_composite(rs, ((target_w - nw) // 2, target_h - pad - nh))
    return canvas


def make_portrait(img, size=96):
    h = int(img.height * 0.52)
    bust = img.crop((0, 0, img.width, max(1, h)))
    bb = bust.getbbox()
    if bb:
        bust = bust.crop(bb)
    sc = min((size - 6) / bust.width, (size - 6) / bust.height)
    nw = max(1, int(round(bust.width * sc)))
    nh = max(1, int(round(bust.height * sc)))
    rs = bust.resize((nw, nh), Image.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.alpha_composite(rs, ((size - nw) // 2, size - nh))
    return canvas


cols, rows = 4, 3
cw, ch = 220, 250
sheet = Image.new("RGBA", (cols * cw, rows * ch), (28, 32, 44, 255))
dr = ImageDraw.Draw(sheet)

for idx, (cid, src_path) in enumerate(SOURCES.items()):
    im = Image.open(src_path)
    clean = chroma_key_magenta(im)
    sd = fit_box(clean, 192, 192, pad=4)
    tr = fit_box(clean, 128, 128, pad=4)
    pt = make_portrait(clean, 96)

    sd.save(os.path.join(ROOT, "game", "art", "showdown", f"{cid}.png"))
    tr.save(os.path.join(ROOT, "game", "art", "trainers", f"{cid}.png"))
    pt.save(os.path.join(ROOT, "game", "art", "portraits", f"{cid}.png"))
    print(f"Installed original {cid:16s}: clean={clean.size}")

    r_i, c_i = divmod(idx, cols)
    x0, y0 = c_i * cw, r_i * ch
    dr.rectangle([x0 + 6, y0 + 6, x0 + cw - 6, y0 + ch - 6], outline=(90, 100, 130, 255))
    dr.text((x0 + 14, y0 + 12), cid.upper(), fill=(255, 224, 120, 255))
    sheet.alpha_composite(sd, (x0 + 14, y0 + 36))

out_sheet = os.path.join(ROOT, "docs", "art_tests", "original_gyms_and_council.png")
sheet.save(out_sheet)
print("Saved contact sheet:", out_sheet)
