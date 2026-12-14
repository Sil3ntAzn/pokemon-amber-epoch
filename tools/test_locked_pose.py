"""Test (2026-12-12): do IP-Adapter + ControlNet fix pose frames that drift off the base design?
For each critter and frame: pose from the existing H3 raw frame, look from the base sprite; pixelized at the same scale
and scored with check_frame.py (lower = closer to the base). Writes tools/raw/locked_test/<id>_<frame>.png and a sheet.
  python -I tools/test_locked_pose.py sparkit leviawave finnip"""
import json
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageDraw

sys.path.insert(0, str(Path(__file__).resolve().parent))
import comfy  # noqa: E402

TOOLS = Path(__file__).resolve().parent
RAW = TOOLS / "raw" / "critters"
OUT = TOOLS / "raw" / "locked_test"
OUT.mkdir(parents=True, exist_ok=True)
PY = sys.executable
D = {c["id"]: c for c in json.loads((TOOLS.parent / "game" / "data" / "critters.json").read_text(encoding="utf-8"))["critters"]}
FRAMES = ["attack_1", "attack_2", "attack_3", "hit_1", "dodge_1", "guard_1"]
POSE_WORDS = {"attack_1": "winding up to attack, crouched and tensed", "attack_2": "lunging forward to the right, mouth open, striking",
              "attack_3": "just after the strike, leaning forward", "hit_1": "recoiling backward, eyes squeezed shut",
              "dodge_1": "ducking low to one side", "guard_1": "braced defensively, hunched and low"}
NEG = ("realistic, photo, 3d render, blurry, gradient, dithering, noise, text, watermark, frame, border, multiple creatures, "
       "extra limbs, deformed, cropped, background scenery, shadow")


def run(*a):
    r = subprocess.run([PY, "-I", *map(str, a)], capture_output=True, text=True)
    if r.returncode:
        raise RuntimeError(r.stderr[-500:])
    return r.stdout.strip()


rows = []
for cid in sys.argv[1:]:
    c = D[cid]
    work = RAW / cid
    base = work / "idle_1.png"
    look, k = comfy.reference(base, f"lk_{cid}.png", 768, 768)
    for fr in FRAMES:
        rawpose = work / f"raw_{fr}_0.png"
        if not rawpose.exists():
            continue
        pose_name = f"ps_{cid}_{fr}.png"
        shutil.copy(rawpose, comfy.INPUT / pose_name)
        old_score = int(run(TOOLS / "check_frame.py", base, work / f"{fr}.png") or 999)
        best = (999, None)
        for attempt in range(2):
            raw = OUT / f"raw_{cid}_{fr}_{attempt}.png"
            prompt = (f"pixel art battle sprite of an original fantasy creature, {c['look']}, {POSE_WORDS[fr]}, full body, three-quarter view facing right, "
                      "thick clean black outline, flat colours, two-tone cel shading, chunky rounded shapes, big bright eyes, plain flat light grey background")
            secs = comfy.locked_pose(prompt, NEG, look, pose_name, raw, seed=11 + attempt * 97)
            px = OUT / f"{cid}_{fr}_{attempt}.png"
            run(TOOLS / "pixelize.py", raw, px, "--factor", k, "--colors", 20, "--outline", "dark", "--method", "mode")
            sc = int(run(TOOLS / "check_frame.py", base, px) or 999)
            print(f"{cid} {fr}: now {old_score}, locked try {attempt + 1}: {sc} ({secs:.0f}s)", flush=True)
            if sc < best[0]:
                best = (sc, px)
        rows.append((cid, fr, base, work / f"{fr}.png", old_score, best[1], best[0]))

# sheet: base | current frame | locked frame, with scores
cell = 120
sheet = Image.new("RGBA", (cell * 3 + 220, cell * max(1, len(rows))), (40, 44, 70, 255))
d = ImageDraw.Draw(sheet)
for i, (cid, fr, b, cur, os_, new, ns) in enumerate(rows):
    for j, p in enumerate([b, cur, new]):
        if p and Path(p).exists():
            im = Image.open(p).convert("RGBA")
            s = min(cell / im.width, cell / im.height)
            im = im.resize((max(1, int(im.width * s)), max(1, int(im.height * s))), Image.NEAREST)
            sheet.alpha_composite(im, (j * cell, i * cell))
    d.text((cell * 3 + 6, i * cell + 40), f"{cid} {fr}\nnow {os_}  locked {ns}", fill="white")
sheet.save(OUT / "sheet.png")
print("sheet", OUT / "sheet.png")
