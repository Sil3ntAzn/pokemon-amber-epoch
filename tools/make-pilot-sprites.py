"""Pilot for the critter sprite overhaul (style of the reference tournament video):
small chibi creatures seen from a top-down three-quarter angle, in three facings
(down = towards the viewer, side = facing right, up = facing away). Left is the side view mirrored.
Writes tools/raw/pilot/<id>/<facing>.png and a preview sheet tools/raw/pilot/pilot_sheet.png.
Run with ComfyUI up:  <python> -I tools/make-pilot-sprites.py cinderkit puddlefin sproutling
"""
import json
import subprocess
import sys
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import comfy  # noqa: E402

TOOLS = Path(__file__).resolve().parent
ROOT = TOOLS.parent
DATA = {c["id"]: c for c in json.loads((ROOT / "game" / "data" / "critters.json").read_text(encoding="utf-8"))["critters"]}
OUT = TOOLS / "raw" / "pilot"
SIZE = 768
STYLE = ("Cute chibi proportions with a big head and small body, like a sprite from a top-down monster-catching action game. "
         "Seen from a top-down three-quarter angle (camera above and in front). Hand-made 16-bit pixel art: crisp pixel clusters, "
         "limited bright palette, clean dark outline, simple two-tone cel shading.")
BG = "Plain flat light grey background, single creature centred, full body, no shadow, no effects, no text, no frame."
FACING = {
    "down": "facing towards the viewer, walking towards the camera",
    "side": "facing right in profile, walking to the right",
    "up": "facing away from the viewer, seen from behind, walking away from the camera, the back of its head and its back visible",
}


def run(*a):
    subprocess.run([sys.executable, "-I", *map(str, a)], check=True)


def main():
    ids = sys.argv[1:] or ["cinderkit", "puddlefin", "sproutling"]
    for cid in ids:
        c = DATA[cid]
        work = OUT / cid
        work.mkdir(parents=True, exist_ok=True)
        seed = zlib.crc32(cid.encode()) % 9999 + 7
        down = work / "down.png"
        if not down.exists():
            p = f"A pixel art video game sprite of an original creature, {c['look']}{'; signature detail: ' + c['twist'] if c.get('twist') else ''}. {FACING['down']}. {STYLE} {BG}"
            comfy.h3(p, [], work / "raw_down.png", width=SIZE, height=SIZE, seed=seed, prefix=f"cc_pilot_{cid}")
            run(TOOLS / "pixelize.py", work / "raw_down.png", down, "--box", 40, "--colors", 20, "--outline", "soft", "--method", "mode")
            print(f"{cid}: down", flush=True)
        ref, k = comfy.reference(down, f"cc_pilot_{cid}.png", SIZE, SIZE)
        for f in ("side", "up"):
            out = work / f"{f}.png"
            if out.exists():
                continue
            p = ("<Picture 1> is a pixel art sprite of an original creature. Draw exactly the same creature from <Picture 1> - same species, face, "
                 f"colours, markings, proportions and size, same pixel art style - but {FACING[f]}. The creature is {c['look']}{'; signature detail: ' + c['twist'] if c.get('twist') else ''}. {STYLE} {BG}")
            comfy.h3(p, [ref], work / f"raw_{f}.png", width=SIZE, height=SIZE, seed=seed + 31, prefix=f"cc_pilot_{cid}_{f}")
            run(TOOLS / "pixelize.py", work / f"raw_{f}.png", out, "--factor", k, "--colors", 20, "--outline", "soft", "--method", "mode")
            print(f"{cid}: {f}", flush=True)
    # preview: each critter in 4 facings at 4x, on an arena-like floor
    from PIL import Image
    cell = 200
    sheet = Image.new("RGBA", (cell * 4, cell * len(ids)), (178, 98, 70, 255))
    for r, cid in enumerate(ids):
        for col, f in enumerate(["down", "side", "up", "left"]):
            src = OUT / cid / ("side.png" if f == "left" else f + ".png")
            if not src.exists():
                continue
            im = Image.open(src).convert("RGBA")
            if f == "left":
                im = im.transpose(Image.FLIP_LEFT_RIGHT)
            im = im.resize((im.width * 4, im.height * 4), Image.NEAREST)
            im.thumbnail((cell - 10, cell - 10), Image.NEAREST)
            sheet.paste(im, (col * cell + (cell - im.width) // 2, r * cell + (cell - im.height) // 2), im)
    sheet.save(OUT / "pilot_sheet.png")
    print("sheet:", OUT / "pilot_sheet.png")


if __name__ == "__main__":
    main()
