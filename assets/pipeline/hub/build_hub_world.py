"""Creative Hub V2 hero backdrop: the creative village at dusk (Sponsor's hub
images 01 and 03). Modelled in code and rendered with Blender Cycles; the app
shows it behind the live 3D Kato. Run with the repo's Blender Python:
  .venv-blender/bin/python assets/pipeline/hub/build_hub_world.py --out app/assets/hub/world.png [--samples 96]
"""
from __future__ import annotations

import argparse
import math
import random
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).parent))
import build_hub_tiles as T  # noqa: E402  shared helpers (materials, primitives, lights)

random.seed(7)


def sky() -> None:
    w = bpy.context.scene.world
    nt = w.node_tree
    bg = nt.nodes["Background"]
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    cr = ramp.color_ramp
    cr.elements[0].position = 0.0
    cr.elements[0].color = T.hexrgb("#FFA48C")
    cr.elements[1].position = 0.32
    cr.elements[1].color = T.hexrgb("#24105C")
    mid = cr.elements.new(0.1)
    mid.color = T.hexrgb("#B45FD0")
    nt.links.new(sep.outputs["Z"], ramp.inputs[0])
    nt.links.new(ramp.outputs[0], bg.inputs[0])
    bg.inputs[1].default_value = 1.0
    bpy.context.scene.render.film_transparent = False


def noisy(ob, strength=0.3, scale=0.6, levels=3):
    tex = bpy.data.textures.new("n%d" % random.randint(0, 99999), "CLOUDS")
    tex.noise_scale = scale
    sub = ob.modifiers.new("sub", "SUBSURF")
    sub.levels = levels
    sub.render_levels = levels
    d = ob.modifiers.new("disp", "DISPLACE")
    d.texture = tex
    d.strength = strength
    T.smooth(ob)
    return ob


def tree(x, y, z, s, leaf, trunk):
    T.capsule(Vector((x, y, z)), Vector((x, y, z + 0.8 * s)), 0.09 * s, trunk)
    for dx, dy, dz, r in [(0, 0, 1.15, 0.5), (-0.3, 0.05, 0.95, 0.36), (0.3, -0.05, 0.98, 0.38), (0.05, 0.1, 1.45, 0.34)]:
        T.sphere(r * s, (x + dx * s, y + dy * s, z + dz * s), leaf, segs=24)


def house(x, y, w, h, wall, roof, window):
    T.rbox((w, w, h), (x, y, h / 2), wall, bevel=0.08)
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=w * 0.82, depth=w * 0.7, location=(x, y, h + w * 0.33), rotation=(0, 0, math.pi / 4))
    r = bpy.context.object
    b = r.modifiers.new("b", "BEVEL")
    b.width = 0.05
    T.link(r, roof)
    for k in (-1, 1):
        T.rbox((w * 0.22, 0.05, h * 0.28), (x + k * w * 0.22, y - w / 2 - 0.01, h * 0.6), window, bevel=0.03)


def build() -> None:
    T.reset()
    sky()
    grass = T.material("grass", "#4FB447", 0.7, sss=0.05)
    grass_far = T.material("grass_far", "#3E8F55", 0.8)
    rock = T.material("rock", "#6E5F98", 0.75)
    cliff = T.material("cliff", "#8A6FA8", 0.7)
    path = T.material("path", "#B9A38E", 0.85)
    mtn = T.material("mtn", "#4A3A8C", 0.8)
    mtn_far = T.material("mtn_far", "#6B4FB0", 0.85)
    trunk = T.material("trunk", "#6B3F25", 0.7)
    leaf = T.material("leaf", "#3FAE3A", 0.55, sss=0.15)
    leaf2 = T.material("leaf2", "#2E8F4A", 0.55, sss=0.15)
    dome = T.material("dome", "#6A3BE0", 0.18, coat=1.0)
    dome_band = T.material("dome_band", "#B48CFF", 0.25, coat=0.8)
    gold = T.material("gold", "#FFB01F", 0.2, metal=1.0)
    door = T.material("door", "#FFD08A", 0.3, emit="#FFC46B", emit_strength=12.0)
    sign = T.material("sign", "#7A22F0", 0.2, coat=1.0, emit="#7A22F0", emit_strength=1.5)
    sign_play = T.material("sign_play", "#FFE7A8", 0.2, emit="#FFD36B", emit_strength=10.0)
    halo = T.material("halo", "#FFD36B", 0.2, emit="#FFC46B", emit_strength=8.0)
    window = T.material("window", "#FFE2A0", 0.3, emit="#FFCB6B", emit_strength=9.0)
    walls = [T.material("w%d" % i, c, 0.4, coat=0.4) for i, c in enumerate(["#FF7FA8", "#4FC3F7", "#FFB74D", "#9C6BFF", "#5ED3A0"])]
    roofs = [T.material("r%d" % i, c, 0.35, coat=0.5) for i, c in enumerate(["#7A3BF2", "#E0457B", "#2C74F0", "#F2851F", "#B934D6"])]
    water = T.material("water", "#5EC4FF", 0.05, emit="#7FD3FF", emit_strength=0.9, transmission=0.3)
    foam = T.material("foam", "#F4FBFF", 0.6, emit="#DDF3FF", emit_strength=0.8, sss=0.5)
    lamp = T.material("lamp", "#FFE3A0", 0.3, emit="#FFC46B", emit_strength=14.0)
    pole = T.material("pole", "#3A2A5E", 0.4, metal=0.6)
    cloud = T.material("cloud", "#FFC4D4", 0.9, sss=0.4)
    cloud2 = T.material("cloud2", "#D9BEFF", 0.9, sss=0.4)

    # plateau with a cliff front
    bpy.ops.mesh.primitive_cylinder_add(radius=13, depth=7.0, location=(0, 8, -3.1), vertices=128)
    plat = bpy.context.object
    T.link(noisy(plat, 0.9, 1.4, 3), cliff)
    T.sphere(13.1, (0, 8, 0.0), grass, scale=(1, 1, 0.035), segs=96)
    # lower ledges and rocks along the cliff foot
    for x in range(-14, 15, 3):
        r = T.sphere(random.uniform(1.6, 2.6), (x + random.uniform(-0.8, 0.8), -4.6 + abs(x) * 0.22, -6.2), rock, scale=(1.3, 1.0, 0.9), segs=32)
        noisy(r, 0.4, 0.8, 2)
    # far mountains
    for i in range(9):
        x = -26 + i * 6.5 + random.uniform(-1, 1)
        h = random.uniform(7, 12)
        m = T.sphere(random.uniform(5.5, 7.5), (x, 34 + random.uniform(-3, 3), -1.0), mtn_far if i % 2 else mtn, scale=(1.0, 0.8, h / 7.0), segs=48)
        noisy(m, 1.4, 2.5, 2)
    # rolling green hills behind the village
    for i in range(6):
        T.sphere(random.uniform(5, 8), (-20 + i * 8, 20, -3.5), grass_far, scale=(1.4, 1, 0.6), segs=40)
    # path to the dome
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0.5, 0.44))
    p = bpy.context.object
    p.scale = (1.6, 11.0, 1)
    T.link(p, path)
    # central domed studio
    c = Vector((0, 9, 0.4))
    T.cyl(3.4, 1.6, c + Vector((0, 0, 0.8)), dome_band, verts=96, bevel=0.1)
    T.sphere(3.3, c + Vector((0, 0, 1.6)), dome, scale=(1, 1, 0.78), segs=96)
    bpy.ops.mesh.primitive_torus_add(major_radius=3.42, minor_radius=0.12, location=c + Vector((0, 0, 1.62)), major_segments=96)
    T.link(bpy.context.object, gold)
    # glowing arched doorway
    T.rbox((1.8, 0.4, 2.0), c + Vector((0, -3.25, 1.0)), door, bevel=0.15)
    T.cyl(0.9, 0.4, c + Vector((0, -3.25, 2.0)), door, rot=(math.pi / 2, 0, 0))
    # play sign and halo above the dome
    T.rbox((1.9, 0.5, 1.5), c + Vector((0, -0.5, 5.4)), sign, bevel=0.35)
    T.prism([(-0.32, -0.42), (-0.32, 0.42), (0.42, 0.0)], 0.15, c + Vector((0.05, -0.8, 5.4)), sign_play)
    bpy.ops.mesh.primitive_torus_add(major_radius=1.6, minor_radius=0.05, location=c + Vector((0, -0.5, 6.4)), rotation=(math.radians(70), 0, 0), major_segments=64)
    T.link(bpy.context.object, halo)
    # houses and towers around the square
    spots = [(-6.5, 8.5, 1.8, 2.6), (-9.5, 12, 1.6, 2.2), (6.8, 8.0, 1.9, 2.8), (9.8, 12.5, 1.5, 2.0), (-4.0, 14.5, 1.4, 2.4),
             (-8.2, 5.0, 1.4, 1.9), (8.6, 4.6, 1.5, 2.1), (-11.5, 8.0, 1.3, 1.8), (11.8, 8.4, 1.4, 2.3), (3.6, 15.0, 1.3, 2.6),
             (-2.2, 17.0, 1.2, 2.0), (-6.0, 16.5, 1.3, 2.8)]
    for i, (x, y, w, h) in enumerate(spots):
        house(x, y, w, h, walls[i % len(walls)], roofs[i % len(roofs)], window)
    for side in (-1, 1):
        for k in range(4):
            y = -2.5 + k * 2.6
            T.cyl(0.06, 1.3, (side * 2.1, y, 1.05), pole)
            T.sphere(0.2, (side * 2.1, y, 1.8), lamp, segs=24)
    # tower with a film reel
    T.cyl(0.55, 5.5, (5.0, 13.5, 2.75), walls[3], bevel=0.05)
    reel = T.cyl(1.3, 0.3, (5.0, 13.0, 6.2), gold, rot=(math.pi / 2, 0, 0), bevel=0.05)
    for k in range(5):
        a = k * 2 * math.pi / 5
        T.cyl(0.28, 0.4, (5.0 + math.cos(a) * 0.75, 12.8, 6.2 + math.sin(a) * 0.75), T.material("hole%d" % k, "#2A1466", 0.4), rot=(math.pi / 2, 0, 0))
    # trees
    for _ in range(26):
        x = random.uniform(-13, 13)
        y = random.uniform(1, 18)
        if abs(x) < 4 and y < 13:
            continue
        tree(x, y, 0.4, random.uniform(0.9, 1.6), leaf if random.random() < 0.6 else leaf2, trunk)
    # waterfall over the front-left cliff, fed by a stream across the grass
    rim_x = -7.0
    rim_y = 8.0 - math.sqrt(13.0 ** 2 - rim_x ** 2) - 0.35
    bpy.ops.mesh.primitive_plane_add(size=1, location=(rim_x, rim_y, -3.2), rotation=(math.pi / 2, 0, 0.5))
    wf = bpy.context.object
    wf.scale = (1.3, 6.4, 1)
    T.link(wf, water)
    T.capsule(Vector((-4.2, 3.0, 0.04)), Vector((rim_x, rim_y + 0.3, 0.04)), 0.32, water)
    for k in range(9):
        T.sphere(random.uniform(0.45, 0.8), (rim_x + random.uniform(-1.1, 1.1), rim_y - 0.4 + random.uniform(-0.5, 0.5), -6.3 + random.uniform(-0.2, 0.4)), foam, segs=24)
    # front rocks
    # clouds
    for _ in range(9):
        cx, cz = random.uniform(-26, 26), random.uniform(9, 14)
        cm = cloud if random.random() < 0.5 else cloud2
        for k in range(5):
            T.sphere(random.uniform(1.2, 2.4), (cx + k * 1.4 - 2.8, 40, cz + random.uniform(-0.5, 0.8)), cm, scale=(1.4, 0.8, 0.8), segs=40)
    # lighting: warm low sun from behind-right, cool fill, glow from the dome
    T.area("sun", (18, 30, 14), (0, 8, 0), 26000, "#FFB38A", 12)
    T.area("key", (-12, -16, 16), (0, 6, 1), 9000, "#E8DCFF", 14)
    T.area("rim", (-20, 26, 8), (0, 8, 2), 9000, "#FF6FD8", 10)
    bpy.ops.object.light_add(type="POINT", location=c + Vector((0, -4.0, 1.4)))
    bpy.context.object.data.energy = 900
    bpy.context.object.data.color = T.hexrgb("#FFC46B")[:3]
    T.camera((0, -19, 5.0), (0, 8, 1.6), 34)


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--samples", type=int, default=96)
    ap.add_argument("--width", type=int, default=2048)
    a = ap.parse_args(argv)
    build()
    s = bpy.context.scene
    s.cycles.samples = a.samples
    s.render.resolution_x = a.width
    s.render.resolution_y = int(a.width * 0.5625)
    s.render.filepath = str(Path(a.out))
    bpy.ops.render.render(write_still=True)
    print("WORLD", a.out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
