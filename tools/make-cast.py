"""Trainer and cast art with MiniMax H3 in the local ComfyUI, all from ONE full-body image per character so every
piece matches: showdown art (big full body for the pre-battle intro), battle sprite, dialogue portrait, overworld walk sprites.
  python make-cast.py [phase] [keys...]     phase: full (showdown+battle+portrait, default), world, turn (world sprites from one turnaround sheet, matching outfits), all
Looks come from game/story/characters.json. Old art is backed up in tools/raw/old_art. Everything original."""
import json, shutil, subprocess, sys, zlib
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import comfy  # noqa: E402
TOOLS = Path(__file__).resolve().parent
GAME = TOOLS.parent / "game"
RAW = TOOLS / "raw" / "cast"
CAST = json.loads((GAME / "story" / "characters.json").read_text(encoding="utf-8"))
STYLE = ("Fashionable, attractive character design like modern anime RPG concept art: a coordinated colour palette of two or three main colours, layered stylish outfit with clean silhouettes and good fit, appealing face and hair. Hand-made 16-bit pixel art like a handheld RPG from the DS era, crisp pixel clusters, limited palette, clean dark coloured outline, "
         "soft cel shading, bold readable silhouette.")
BG = "Plain flat light grey background, single character centred, whole body in frame, no shadow, no text, no frame."
ORDER = ["player_a", "player_b", "rowan", "ezra", "bram", "lys", "tobi", "mika", "odessa", "juno", "flint", "marla", "talon_grunt", "vesper", "hale",
         "council_ash", "council_nerei", "council_sylvan", "council_vex", "aurora", "professor", "wren"]
VIEWS = {"down": "facing the viewer, seen from slightly above", "up": "seen from behind, facing away from the viewer, seen from slightly above",
         "side": "side view facing right, mid-step"}


def run(*a):
    subprocess.run([sys.executable, "-I", *map(str, a)], check=True)


def as_ref(raw, name):
    shutil.copy(raw, comfy.INPUT / name)
    return name


def full(key, look, seed):
    raw = RAW / f"{key}_full.png"
    if not raw.exists():
        p = (f"A full-body pixel art character illustration of an original video game trainer: {look}. Tall elegant fashion-illustration proportions, about six and a half heads tall, "
             f"slender limbs, a strong readable silhouette built from one signature shape (very long flowing hair, a long coat with a flared hem, a big hat or cape), "
             f"three-quarter view facing right, one arm raised in a confident sweeping gesture toward the opponent, the other hand on the hip, "
             f"stylish outfit in mostly one dark or main colour with a single bright accent colour, few shades, crisp one-pixel dark outline, cool composed expression. {STYLE} {BG}")
        comfy.h3(p, [], raw, width=768, height=1024, seed=seed, prefix=f"cc_cast_{key}")
    (GAME / "art" / "showdown").mkdir(parents=True, exist_ok=True)
    run(TOOLS / "pixelize.py", raw, GAME / "art" / "showdown" / f"{key}.png", "--height", 190, "--colors", 48, "--outline", "dark", "--tolerance", 40, "--method", "average", "--boost", 1.15)
    name = CAST[key].get("name", key)
    names = {name, CAST[key].get("trainer", "")} if not key.startswith("player") else {"you"}
    for n in names:
        if n and "{" not in n:
            run(TOOLS / "pixelize.py", raw, GAME / "art" / "trainers" / (n.lower().replace(" ", "_") + ".png"), "--height", 72, "--colors", 32, "--outline", "dark", "--tolerance", 40, "--method", "average", "--boost", 1.1)
    if not key.startswith("player"):   # also by key, so "Warden Ezra" finds trainers/ezra.png
        run(TOOLS / "pixelize.py", raw, GAME / "art" / "trainers" / f"{key}.png", "--height", 72, "--colors", 32, "--outline", "dark", "--tolerance", 40, "--method", "average", "--boost", 1.1)
    praw = RAW / f"{key}_portrait.png"
    if not praw.exists():
        ref = as_ref(raw, f"cc_cast_{key}.png")
        p = (f"<Picture 1> shows an original pixel art character. Draw a dialogue portrait of exactly the same character from <Picture 1> - same face, "
             f"hair, outfit, colours and accessories - as a head and shoulders bust, three-quarter view facing right, expressive confident face, "
             f"looking at the viewer, natural healthy skin tone on the face. The character is {look}. {STYLE} Plain flat light grey background, no text, no frame.")
        comfy.h3(p, [ref], praw, width=768, height=768, seed=seed + 11 + int(__import__("os").environ.get("RESEED", "0")), prefix=f"cc_cast_{key}_portrait")
    run(TOOLS / "pixelize.py", praw, GAME / "art" / "portraits" / f"{key}.png", "--box", 120, "--colors", 40, "--outline", "dark", "--tolerance", 40, "--method", "average", "--boost", 1.1)
    print(f"  {key}: full + portrait", flush=True)


def world(key, look, seed):
    raw = RAW / f"{key}_full.png"
    if not raw.exists():
        return
    ref = as_ref(raw, f"cc_cast_{key}.png")
    for v, vd in VIEWS.items():
        wraw = RAW / f"{key}_world_{v}.png"
        if not wraw.exists():
            p = (f"<Picture 1> shows an original character. Draw exactly the same character - same hair, outfit, colours and accessories - as a tiny "
                 f"chibi overworld walking sprite for a top-down RPG, big head and small body, full body, {vd}, standing. The character is {look}. "
                 f"{STYLE} {BG}")
            comfy.h3(p, [ref], wraw, width=768, height=768, seed=seed + 23, prefix=f"cc_cast_{key}_{v}")
        run(TOOLS / "pixelize.py", wraw, GAME / "art" / "world" / f"{key}_{v}.png", "--height", 32, "--colors", 18, "--outline", "dark")
    print(f"  {key}: world", flush=True)


def split_views(sheet, n=3):
    """Cuts a turnaround sheet into its n figures: columns of background between them are the cuts."""
    from PIL import Image
    import numpy as np
    im = Image.open(sheet).convert("RGB")
    a = np.asarray(im).astype(int)
    bg = np.median(np.concatenate([a[0], a[-1], a[:, 0], a[:, -1]]), axis=0)
    fg = (np.abs(a - bg).sum(axis=2) > 60)
    col = fg.sum(axis=0) > 2
    runs, start = [], None
    for x, c in enumerate(list(col) + [False]):
        if c and start is None:
            start = x
        elif not c and start is not None:
            runs.append((start, x))
            start = None
    runs = [r for r in runs if r[1] - r[0] > im.width * 0.04]
    while len(runs) > n:   # merge the two closest pieces (a stray hand or prop)
        gaps = [runs[i + 1][0] - runs[i][1] for i in range(len(runs) - 1)]
        i = gaps.index(min(gaps))
        runs[i:i + 2] = [(runs[i][0], runs[i + 1][1])]
    if len(runs) != n:
        raise RuntimeError(f"{sheet}: found {len(runs)} figures, wanted {n}")
    out = []
    for x0, x1 in runs:
        pad = 12
        out.append(im.crop((max(0, x0 - pad), 0, min(im.width, x1 + pad), im.height)))
    return out


def turn(key, look, seed):
    """Overworld sprites from ONE turnaround sheet (front, side, back drawn together), so the outfit matches in every view."""
    raw = RAW / f"{key}_full.png"
    if not raw.exists():
        return
    ref = as_ref(raw, f"cc_cast_{key}.png")
    sheet = RAW / f"{key}_turn.png"
    if not sheet.exists():
        p = (f"<Picture 1> shows an original character. Draw a character turnaround sheet of exactly the same character - same hair, outfit, colours and accessories - "
             f"as tiny chibi overworld walking sprites for a top-down RPG, big head and small body: three full-body figures standing in one row with wide empty space between them. "
             f"Left: facing the viewer. Middle: side view facing right. Right: seen from behind, facing away, only the back of the head and hair visible, no face. "
             f"All three wear the identical outfit at the same size. The character is {look}. {STYLE} "
             + (BG.replace("light grey", "dark slate blue") if "white" in look.lower() else BG))
        comfy.h3(p, [ref], sheet, width=1344, height=640, seed=seed + 31 + int(__import__("os").environ.get("RESEED", "0")), prefix=f"cc_cast_{key}_turn")
    for v, im in zip(["down", "side", "up"], split_views(sheet)):
        piece = RAW / f"{key}_turn_{v}.png"
        im.save(piece)
        run(TOOLS / "pixelize.py", piece, GAME / "art" / "world" / f"{key}_{v}.png", "--height", 32, "--colors", 18, "--outline", "dark")
    print(f"  {key}: world (turnaround)", flush=True)


if __name__ == "__main__":
    RAW.mkdir(parents=True, exist_ok=True)
    phase = sys.argv[1] if len(sys.argv) > 1 else "full"
    only = sys.argv[2:]
    keys = [k for k in ORDER if k in CAST and CAST[k].get("look") and (not only or k in only)]
    for k in keys:
        s = zlib.crc32(k.encode()) % 9999 + 101
        if phase in ("full", "all"):
            full(k, CAST[k]["look"], s)
    for k in keys:
        s = zlib.crc32(k.encode()) % 9999 + 101
        if phase in ("world", "all"):
            world(k, CAST[k]["look"], s)
        if phase == "turn":
            turn(k, CAST[k]["look"], s)
