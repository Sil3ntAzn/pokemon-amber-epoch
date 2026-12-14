import sys, json, subprocess
from pathlib import Path
sys.path.insert(0, r"F:/CritterClash/tools")
import comfy
OUT = Path(sys.argv[1]); ids = sys.argv[2:]
D = {c["id"]: c for c in json.loads(Path(r"F:/CritterClash/game/data/critters.json").read_text(encoding="utf-8"))["critters"]}
STYLE = ("Official-quality creature design for a handheld monster-catching RPG, {look}. "
 "Design language: appealing and readable at a glance, chunky rounded shapes, a big expressive head and large bright eyes with white highlights, "
 "clear simple silhouette, a few bold colour areas with one accent colour, cute or cool rather than realistic. "
 "Drawn as a battle sprite: full body, three-quarter view facing right, standing proud, filling most of the frame. "
 "Pixel art at about 96 pixels tall: thick clean black outline, flat colours with two-tone cel shading and a small highlight, no dithering, no gradients, no texture noise. "
 "Plain flat light grey background, single creature centred, no shadow, no effects, no text.")
for i in ids:
    c = D[i]
    raw = OUT / f"{i}_raw.png"
    comfy.h3(STYLE.format(look=c["look"]), [], raw, width=768, height=768, seed=777, prefix=f"cc_style_{i}")
    subprocess.run([sys.executable, "-I", r"F:/CritterClash/tools/pixelize.py", str(raw), str(OUT / f"{i}.png"), "--box", "84", "--colors", "20", "--outline", "dark", "--method", "mode"], check=True)
    print("done", i, flush=True)
