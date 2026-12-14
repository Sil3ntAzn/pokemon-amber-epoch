"""Makes every critter's pixel-art sprite sheet with the local ComfyUI (start-comfyui.cmd first).

For each critter in game/data/critters.json:
  1. base sprite: Animagine XL 4.0 + PixelArtRedmond LoRA from the critter's "look" text, then pixelize.py
     -> tools/raw/critters/<id>/idle_1.png   (the critter's identity; every other frame copies it)
  2. pose frames: MiniMax H3 edits the base sprite into new poses (same creature, same pixel style),
     pixelized back at the SAME scale and checked against the base with check_frame.py
  3. build_sheet.py packs them into game/art/critters/<id>_idle.png, _attack.png, _hit.png (square cells)

Usage (ComfyUI's embedded Python has numpy/Pillow):
  python make-critters.py                     # everything that is missing
  python make-critters.py sparkit cinderkit   # only these
  python make-critters.py --base-only         # skip the slow H3 frames
  python make-critters.py --redo-base sparkit --seed 77
Delete tools/raw/critters/<id>/ to remake a critter from scratch.

Creatures are original designs: the prompts describe them in plain words and the negative prompt
pushes away from existing franchise creatures.
"""
import argparse
import json
import shutil
import subprocess
import sys
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import comfy  # noqa: E402

TOOLS = Path(__file__).resolve().parent
ROOT = TOOLS.parent
PY = sys.executable
DATA = json.loads((ROOT / "game" / "data" / "critters.json").read_text(encoding="utf-8"))
OUT = ROOT / "game" / "art" / "critters"
RAW = TOOLS / "raw" / "critters"

SIZE = 768   # H3 render size; sprites end up ~40-50 px, so this is plenty and ~2x faster than 1024
# One shared house style (2026-12-12): chunky, big-eyed, bold outline, flat cel shading, so every critter reads as one world.
BASE = ("Official-quality creature design for a handheld monster-catching RPG, {look}. "
        "Design language: appealing and readable at a glance, chunky rounded shapes, a big expressive head and large bright eyes with white highlights, "
        "clear simple silhouette, a few bold colour areas with one accent colour, cute or cool rather than realistic. "
        "Drawn as a battle sprite: full body, three-quarter view facing right, standing proud, filling most of the frame. "
        "Pixel art at about 96 pixels tall: thick clean black outline, flat colours with two-tone cel shading and a small highlight, no dithering, no gradients, no texture noise. "
        "Plain flat light grey background, single creature centred, no shadow, no effects, no text.")
STYLE_WORDS = "thick clean black outline, flat colours, two-tone cel shading, small highlight, chunky rounded shapes, big bright eyes"

POSES = {   # state -> poses; frame 1 of idle is the base sprite itself
    "idle": [None, "breathing in: chest raised and body a little taller, otherwise exactly the same pose as <Picture 1>"],
    "attack": ["winding up to attack: leaning back, crouched and tensed, mouth open, ready to spring forward",
               "attacking: lunging forward to the right with its whole body stretched out, mouth wide open, striking hard",
               "just after the strike: still leaning forward to the right, body settling back, mouth closing"],
    "hit": ["getting hit: recoiling backward to the left, eyes squeezed shut in pain, body flinching"],
    "dodge": ["dodging: ducking low and leaning hard to one side mid-sidestep, legs tucked, body squashed, eyes wide"],
    "guard": ["guarding: braced defensively, body hunched and low, head tucked down, front limbs raised in front like a shield, eyes narrowed and determined"],
    "faint": ["fainted: collapsed lying flat on its side on the ground, eyes closed, limp, knocked out"],
    # battle overhaul stage 3: a two-step walk cycle (the windup pose is attack_1)
    "walk": ["walking forward to the right mid-stride, front leg reaching forward and back leg pushing off, body level",
             "walking forward to the right mid-stride, the other legs forward now, body level"],
}
FPS = {"idle": 4, "attack": 10, "hit": 8, "dodge": 8, "guard": 6, "faint": 6, "walk": 8}
MAX_SCORE = 40


def run(*args):
    r = subprocess.run([PY, "-I", *map(str, args)], capture_output=True, text=True)
    if r.returncode:
        raise RuntimeError(r.stderr[-600:])
    return r.stdout.strip()


def box_for(c):
    if c.get("sprite_px"):
        return c["sprite_px"]
    if c.get("primal"):
        return 104
    return 50 if c.get("token") and c["tier"] == 1 else 56 + c["tier"] * 3   # house style: ~1.5x the old sizes


def make_base(c, seed):
    work = RAW / c["id"]
    work.mkdir(parents=True, exist_ok=True)
    raw = work / f"base_seed{seed}.png"
    secs = comfy.h3(BASE.format(look=c["look"] + ("; signature detail: " + c["twist"] if c.get("twist") else "")), [], raw, width=SIZE, height=SIZE, seed=seed, prefix=f"critterclash_{c['id']}")
    run(TOOLS / "pixelize.py", raw, work / "idle_1.png", "--box", box_for(c), "--colors", 20, "--outline", "dark", "--method", "mode", "--tolerance", 30)   # 30: pale bodies near the grey background were being cut out
    print(f"  {c['id']}: base sprite ({secs:.0f}s, seed {seed})", flush=True)


def make_frames(c, seed):
    work = RAW / c["id"]
    base = work / "idle_1.png"
    ref, k = comfy.reference(base, f"cc_{c['id']}.png", SIZE, SIZE)
    for state, poses in POSES.items():
        for i, pose in enumerate(poses):
            n = i + 1
            if pose is None:
                continue
            out = work / f"{state}_{n}.png"
            if out.exists():
                continue
            prompt = ("<Picture 1> is a pixel art video game sprite of an original fantasy creature. Redraw exactly the same creature from <Picture 1> - "
                      "same species, face, body shape, markings, colours, proportions and size - in exactly the same pixel art style "
                      f"({STYLE_WORDS}). "
                      f"Full body, three-quarter view facing right, {pose}. The creature is {c['look']}{'; signature detail: ' + c['twist'] if c.get('twist') else ''}. "
                      "Plain flat light grey background, single creature, no motion lines, no effects, no text, no frame.")
            best = 999
            for attempt in range(3):
                raw = work / f"raw_{state}_{n}_{attempt}.png"
                tmp = work / f"try_{state}_{n}.png"
                secs = comfy.h3(prompt, [ref], raw, width=SIZE, height=SIZE, seed=seed + 101 * attempt + n * 7, prefix=f"critterclash_{c['id']}_{state}")
                run(TOOLS / "pixelize.py", raw, tmp, "--factor", k, "--colors", 20, "--outline", "dark", "--method", "mode", "--tolerance", 30)
                score = int(run(TOOLS / "check_frame.py", base, tmp) or 999)
                print(f"  {c['id']} {state}_{n}: {secs:.0f}s, off-model score {score}", flush=True)
                if score < best:
                    best = score
                    shutil.copy(tmp, out)
                tmp.unlink()
                if score <= MAX_SCORE:
                    break
            if best > MAX_SCORE:
                print(f"  WARNING {c['id']} {state}_{n} may look off-model (score {best}) - check it by eye", flush=True)


def sheet(c):
    work = RAW / c["id"]
    tmp = work / "sheet"
    if tmp.exists():
        shutil.rmtree(tmp)
    tmp.mkdir()
    frames_dir = OUT / "frames"
    frames_dir.mkdir(parents=True, exist_ok=True)
    for f in work.glob("*_*.png"):
        if f.stem.split("_")[0] in POSES and f.stem.count("_") == 1:
            shutil.copy(f, tmp / f.name)
            shutil.copy(f, frames_dir / f"{c['id']}_{f.name}")   # critterid_anim_frame.png (engine-neutral)
    # States with no frames yet fall back to the base sprite, so the game always has every strip.
    for state in POSES:
        if state == "walk":
            continue   # no walk frames yet: the game keeps the idle loop while moving
        if not list(tmp.glob(f"{state}_*.png")):
            shutil.copy(work / "idle_1.png", tmp / f"{state}_1.png")
    OUT.mkdir(parents=True, exist_ok=True)
    print("  " + run(TOOLS / "build_sheet.py", tmp, OUT, c["id"]).replace("\n", " | "), flush=True)
    write_manifest()


def write_manifest():
    """art/critters/manifest.json: every critter's strips, frame counts, cell size and frame rate."""
    from PIL import Image
    man = {"_comment": "Strips are <id>_<anim>.png, frames left to right in square cells, feet on the bottom row, facing right. "
                       "Single frames: frames/<id>_<anim>_<n>.png. Animations without frames fall back to procedural motion in the game.",
           "critters": {}}
    for cc in DATA["critters"]:
        anims = {}
        cell = 0
        for st in POSES:
            f = OUT / f"{cc['id']}_{st}.png"
            if f.exists():
                w, h = Image.open(f).size
                anims[st] = {"file": f.name, "frames": w // h, "fps": FPS[st], "loop": st == "idle"}
                cell = h
        if anims:
            man["critters"][cc["id"]] = {"cell": cell, "anims": anims}
    (OUT / "manifest.json").write_text(json.dumps(man, indent=1), encoding="utf-8")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--base-only", action="store_true")
    ap.add_argument("--frames-only", action="store_true")
    ap.add_argument("--redo-base", action="store_true")
    ap.add_argument("--seed", type=int, default=0)
    ap.add_argument("--manifest-only", action="store_true")
    a = ap.parse_args()
    crit = [c for c in DATA["critters"] if not a.ids or c["id"] in a.ids]
    if a.manifest_only:
        write_manifest()
        return
    if not a.frames_only:
        for c in crit:
            if a.redo_base or not (RAW / c["id"] / "idle_1.png").exists():
                if a.redo_base and (RAW / c["id"]).exists():
                    for f in (RAW / c["id"]).glob("*_*.png"):
                        f.unlink()
                make_base(c, a.seed or (zlib.crc32(c["id"].encode()) % 100000 + 11))
            sheet(c)
    if not a.base_only:
        for c in crit:
            make_frames(c, a.seed or 4242)
            sheet(c)


if __name__ == "__main__":
    main()
