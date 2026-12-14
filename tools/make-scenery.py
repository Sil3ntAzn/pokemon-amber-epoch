"""Arena backgrounds and trainer sprites with MiniMax H3 in the local ComfyUI (start-comfyui.cmd first).

  python make-scenery.py arenas            # game/art/arenas/<key>.png (one per arena in combat.json)
  python make-scenery.py trainers          # game/art/trainers/<name>.png (player + 7 rivals)
  python make-scenery.py arenas meadow     # just one
All trainers and places are original.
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
GAME = ROOT / "game"
CRIT = json.loads((GAME / "data" / "critters.json").read_text(encoding="utf-8"))
COMBAT = json.loads((GAME / "data" / "combat.json").read_text(encoding="utf-8"))
RAW = TOOLS / "raw"

BIOME = {
    "meadow": "a sunny grassy meadow clearing with a worn dirt patch in the middle, wildflowers, small bushes, mossy rocks and a wooden fence around the edges, warm greens and yellows",
    "ember": "a volcanic canyon floor of cracked dark rock with glowing orange lava seams around the edges, ember-lit boulders, scorched earth, warm reds and oranges",
    "swamp": "a haunted swamp clearing at night, a flat muddy island ringed by dark water, twisted dead trees, glowing green mushrooms and lanterns at the edges, foggy purple monochrome",
    "frozen": "frozen ancient stone ruins, a flat paved courtyard dusted with snow, broken pillars and icicles around the edges, cold blue and white palette",
    "storm": "a rainy city rooftop plaza at night, wet tiles with puddles reflecting neon signs, vents and water tanks around the edges, dark blue palette with cyan highlights",
    "crown": "a mountain summit plateau above the clouds, an ancient circular stone platform carved with six coloured glyph rings around the edge, golden light, sky with swirling mixed weather of sun, fog and snow, majestic and calm",
    "desert": "a sunbaked desert palace courtyard of sandstone tiles drifted with sand, carved pillars, clay pots and palm plants around the edges, warm tan and gold palette",
    "coliseum": "a bright open-air tournament coliseum floor of smooth pale flagstones with crisp painted chalk lane lines and a centre circle, low stone stands with colourful pennant banners along the edges, warm afternoon light",
    "rival_trail": "a narrow cliffside mountain trail of packed red earth at sunset, a wide flat dirt ledge in the middle, rocky cliff walls with windswept grass along the top edge and a rope fence above a sheer drop along the bottom edge, warm orange and violet palette",
}
EXTRA = [{"key": "coliseum"}, {"key": "rival_trail"}]   # story arenas with their own art (world/arenas.json)


def run(*args):
    subprocess.run([sys.executable, "-I", *map(str, args)], check=True)


def arenas(only):
    out = GAME / "art" / "arenas"
    out.mkdir(parents=True, exist_ok=True)
    for a in COMBAT["arenas"] + json.loads((GAME / "story" / "chapters.json").read_text(encoding="utf-8")).get("arenas", []) + EXTRA:
        if only and a["key"] not in only:
            continue
        prompt = (f"A pixel art battle arena background for a video game, seen from above at a steep three-quarter top-down angle: {BIOME[a['key']]}. "
                  "The middle of the picture is a wide open flat fighting ground with no obstacles; detailed props only along the edges. "
                  "Hand-made 16-bit pixel art, crisp pixel clusters, hue-shifted shading, soft light pools, strong mood lighting. "
                  "No creatures, no people, no characters, no text, no user interface, no frame.")
        raw = RAW / "arenas" / f"{a['key']}.png"
        secs = comfy.h3(prompt, [], raw, width=1280, height=704, seed=zlib.crc32(a["key"].encode()) % 9999, prefix=f"critterclash_arena_{a['key']}")
        run(TOOLS / "pixelize_bg.py", raw, out / f"{a['key']}.png", "--factor", 2, "--colors", 64)
        print(f"  arena {a['key']}: {secs:.0f}s", flush=True)


def trainers(only):
    out = GAME / "art" / "trainers"
    out.mkdir(parents=True, exist_ok=True)
    for t in [CRIT["player"], *CRIT["bots"]]:
        key = t["name"].lower().replace(" ", "_")
        if only and key not in only:
            continue
        prompt = (f"A pixel art video game sprite of an original character: {t['look']}. Full body, standing, side view facing right, one arm raised "
                  "pointing forward giving a command. Hand-made 16-bit pixel art, crisp pixel clusters, limited palette, clean dark coloured outline, "
                  "simple cel shading. Plain flat light grey background, single character centred, no shadow, no text, no frame.")
        raw = RAW / "trainers" / f"{key}.png"
        secs = comfy.h3(prompt, [], raw, width=768, height=768, seed=zlib.crc32(key.encode()) % 9999, prefix=f"critterclash_trainer_{key}")
        run(TOOLS / "pixelize.py", raw, out / f"{key}.png", "--height", 54, "--colors", 24, "--outline", "soft")
        print(f"  trainer {key}: {secs:.0f}s", flush=True)


def portraits(only):
    cast = json.loads((GAME / "story" / "characters.json").read_text(encoding="utf-8"))
    out = GAME / "art" / "portraits"
    out.mkdir(parents=True, exist_ok=True)
    for key, ch in cast.items():
        if key.startswith("_") or not ch.get("look") or (only and key not in only):
            continue
        prompt = (f"A pixel art dialogue portrait for a video game of an original character: {ch['look']}. Head and shoulders bust, three-quarter view facing right, "
                  "friendly expressive face. Hand-made 16-bit pixel art, crisp pixel clusters, limited palette, clean dark coloured outline, soft cel shading. "
                  "Plain flat light grey background, single character, no text, no frame.")
        raw = RAW / "portraits" / f"{key}.png"
        secs = comfy.h3(prompt, [], raw, width=768, height=768, seed=zlib.crc32(key.encode()) % 9999, prefix=f"critterclash_portrait_{key}")
        run(TOOLS / "pixelize.py", raw, out / f"{key}.png", "--box", 96, "--colors", 32, "--outline", "soft")
        print(f"  portrait {key}: {secs:.0f}s", flush=True)


def mesozoic(only):
    """Mesozoic reskin: repaint every arena backdrop from docs/MESOZOIC_RESKIN.json (prompts drafted by Gemini)."""
    plan = json.loads((ROOT / "docs" / "MESOZOIC_RESKIN.json").read_text(encoding="utf-8"))["arenas"]
    out = GAME / "art" / "arenas"
    for key, look in plan.items():
        if only and key not in only:
            continue
        prompt = (f"A pixel art battle arena background for a video game, seen from above at a steep three-quarter top-down angle, "
                  f"set in a prehistoric world of ancient ferns, cycads, volcanic rock and amber: {look} "
                  "The middle of the picture is a wide open flat fighting ground with no obstacles; detailed props only along the edges. "
                  "Hand-made 16-bit pixel art, crisp pixel clusters, hue-shifted shading, soft light pools, strong mood lighting. "
                  "No creatures, no animals, no dinosaurs, no people, no characters, no text, no user interface, no frame.")
        raw = RAW / "arenas_mesozoic" / f"{key}.png"
        secs = comfy.h3(prompt, [], raw, width=1280, height=704, seed=zlib.crc32(("meso_" + key).encode()) % 9999, prefix=f"kindlewild_arena_{key}")
        run(TOOLS / "pixelize_bg.py", raw, out / f"{key}.png", "--factor", 2, "--colors", 64)
        print(f"  arena {key}: {secs:.0f}s", flush=True)


if __name__ == "__main__":
    what = sys.argv[1] if len(sys.argv) > 1 else "all"
    only = sys.argv[2:]
    if what == "mesozoic":
        mesozoic(only)
    if what in ("arenas", "all"):
        arenas(only)
    if what in ("trainers", "all"):
        trainers(only)
    if what in ("portraits", "all"):
        portraits(only)
