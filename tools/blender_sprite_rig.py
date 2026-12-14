"""Proof of concept (2026-12-12): animate a finished critter sprite in Blender instead of redrawing every frame.

The sprite goes on a finely divided plane; a lattice bends it (bottom pinned to the ground) for breathing, a lunge and a
recoil, and an orthographic camera renders each frame with nearest-pixel sampling, so every frame is the SAME creature.
Run:  blender -b --factory-startup -P tools/blender_sprite_rig.py -- <sprite.png> <out_dir> [cell]
Writes <out_dir>/idle_N.png, attack_N.png, hit_N.png (cell x cell, transparent)."""
import math
import sys
from pathlib import Path

import bpy

argv = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT = argv[0], Path(argv[1])
CELL = int(argv[2]) if len(argv) > 2 else 92
OUT.mkdir(parents=True, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene

# --- sprite plane (1 unit = the whole cell), pinned at the bottom edge
bpy.ops.mesh.primitive_plane_add(size=1.0, location=(0, 0, 0.5), rotation=(math.pi / 2, 0, 0))
plane = bpy.context.object
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.subdivide(number_cuts=40)
bpy.ops.object.mode_set(mode="OBJECT")
img = bpy.data.images.load(SRC)
mat = bpy.data.materials.new("sprite")
mat.use_nodes = True
nt = mat.node_tree
for n in list(nt.nodes):
    nt.nodes.remove(n)
tex = nt.nodes.new("ShaderNodeTexImage")
tex.image = img
tex.interpolation = "Closest"
emit = nt.nodes.new("ShaderNodeEmission")
transp = nt.nodes.new("ShaderNodeBsdfTransparent")
mix = nt.nodes.new("ShaderNodeMixShader")
out = nt.nodes.new("ShaderNodeOutputMaterial")
nt.links.new(tex.outputs["Color"], emit.inputs["Color"])
nt.links.new(tex.outputs["Alpha"], mix.inputs["Fac"])
nt.links.new(transp.outputs[0], mix.inputs[1])
nt.links.new(emit.outputs[0], mix.inputs[2])
nt.links.new(mix.outputs[0], out.inputs["Surface"])
try:
    mat.surface_render_method = "BLENDED"
except Exception:
    pass
plane.data.materials.append(mat)

# --- lattice: 3 columns x 4 rows over the sprite
bpy.ops.object.add(type="LATTICE", location=(0, 0, 0.5))
lat = bpy.context.object
lat.scale = (1.0, 1.0, 1.0)
ld = lat.data
ld.points_u, ld.points_v, ld.points_w = 3, 4, 1   # u = x, v = z after rotation below
lat.rotation_euler = (math.pi / 2, 0, 0)
mod = plane.modifiers.new("lat", "LATTICE")
mod.object = lat
rest = [p.co_deform.copy() for p in ld.points]


def pose(fn):
    """fn(u, v, co) -> (dx, dy) in lattice space; v = 0 bottom .. 1 top."""
    for i, p in enumerate(ld.points):
        u = (i % 3) / 2.0
        v = ((i // 3) % 4) / 3.0
        dx, dy = fn(u, v)
        p.co_deform = (rest[i].x + dx, rest[i].y + dy, rest[i].z)


# --- camera and render
cam_data = bpy.data.cameras.new("cam")
cam_data.type = "ORTHO"
cam_data.ortho_scale = 1.0
cam = bpy.data.objects.new("cam", cam_data)
sc.collection.objects.link(cam)
cam.location = (0, -5, 0.5)
cam.rotation_euler = (math.pi / 2, 0, 0)
sc.camera = cam
sc.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "BLENDER_EEVEE_NEXT"
sc.render.resolution_x = sc.render.resolution_y = CELL
sc.render.film_transparent = True
sc.render.filter_size = 0.0
sc.view_settings.view_transform = "Standard"
try:
    sc.eevee.taa_render_samples = 1
except Exception:
    pass


def shot(name):
    sc.render.filepath = str(OUT / f"{name}.png")
    bpy.ops.render.render(write_still=True)


# idle: breathe (top rises, sides pull in a touch), 6 frames
for k in range(6):
    s = math.sin(k / 6 * math.tau)
    pose(lambda u, v: ((u - 0.5) * -0.03 * s * v, 0.035 * s * v * v))
    shot(f"idle_{k + 1}")
# attack: crouch back, then lunge forward (top leans right, body stretches), then settle
for k, (lean, sq) in enumerate([(-0.04, -0.05), (-0.07, -0.08), (0.10, 0.04), (0.16, 0.06), (0.06, 0.02), (0.0, 0.0)]):
    pose(lambda u, v: (lean * v * v, sq * v))
    shot(f"attack_{k + 1}")
# hit: snap back and squash, then wobble home
for k, (lean, sq) in enumerate([(-0.12, -0.10), (-0.06, -0.04), (0.03, 0.02), (0.0, 0.0)]):
    pose(lambda u, v: (lean * v * v, sq * v))
    shot(f"hit_{k + 1}")
print("DONE", OUT)
