"""Creative Hub V2 studio tile art (Sponsor's hub images, proposal V0.4 s3.1).

Each tile illustration is modelled here in code and rendered with Blender
Cycles (free, offline) on a transparent background; the app lays it over the
glossy coloured tile. Run with the repo's Blender Python:
  .venv-blender/bin/python assets/pipeline/hub/build_hub_tiles.py --out app/assets/hub/tiles [--only bricks] [--samples 96]
"""
from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path

import bpy
import addon_utils  # noqa: E402  (available once bpy is imported)
from mathutils import Vector

W, H = 512, 384


def hexrgb(h: str, a: float = 1.0) -> tuple:
    h = h.lstrip("#")
    srgb = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in srgb]
    return (*lin, a)


def reset() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    addon_utils.enable("cycles", default_set=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.use_denoising = True
    s.render.film_transparent = True
    s.render.resolution_x, s.render.resolution_y = W, H
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA"
    s.view_settings.view_transform = "AgX"
    s.view_settings.look = "AgX - Punchy"
    world = bpy.data.worlds.new("World")
    s.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs[0].default_value = hexrgb("#3A1E86")
    bg.inputs[1].default_value = 0.35


def material(name: str, colour: str, rough=0.35, metal=0.0, coat=0.0, emit: str | None = None,
             emit_strength=0.0, transmission=0.0, alpha=1.0, sss=0.0) -> bpy.types.Material:
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = hexrgb(colour)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    p.inputs["Coat Weight"].default_value = coat
    p.inputs["Coat Roughness"].default_value = 0.08
    p.inputs["Transmission Weight"].default_value = transmission
    p.inputs["Alpha"].default_value = alpha
    p.inputs["Subsurface Weight"].default_value = sss
    if emit:
        p.inputs["Emission Color"].default_value = hexrgb(emit)
        p.inputs["Emission Strength"].default_value = emit_strength
    return m


def link(ob: bpy.types.Object, mat: bpy.types.Material | None = None) -> bpy.types.Object:
    if mat is not None:
        ob.data.materials.clear()
        ob.data.materials.append(mat)
    return ob


def smooth(ob: bpy.types.Object) -> None:
    for p in ob.data.polygons:
        p.use_smooth = True


def rbox(size, loc, mat, bevel=0.06, segs=4, rot=(0, 0, 0)) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cube_add(location=loc, rotation=rot)
    ob = bpy.context.object
    ob.scale = (size[0] / 2, size[1] / 2, size[2] / 2)
    bpy.ops.object.transform_apply(scale=True)
    mod = ob.modifiers.new("bevel", "BEVEL")
    mod.width = bevel
    mod.segments = segs
    mod.limit_method = "NONE"
    smooth(ob)
    ob.modifiers.new("wn", "WEIGHTED_NORMAL")
    return link(ob, mat)


def cyl(r, depth, loc, mat, rot=(0, 0, 0), verts=48, bevel=0.0) -> bpy.types.Object:
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=depth, location=loc, rotation=rot, vertices=verts)
    ob = bpy.context.object
    if bevel > 0:
        mod = ob.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 3
        mod.limit_method = "ANGLE"
    smooth(ob)
    ob.modifiers.new("wn", "WEIGHTED_NORMAL")
    return link(ob, mat)


def sphere(r, loc, mat, scale=(1, 1, 1), segs=48) -> bpy.types.Object:
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=loc, segments=segs, ring_count=segs // 2)
    ob = bpy.context.object
    ob.scale = scale
    smooth(ob)
    return link(ob, mat)


def capsule(a: Vector, b: Vector, r: float, mat) -> bpy.types.Object:
    d = b - a
    ob = cyl(r, d.length, (a + b) / 2, mat, verts=32)
    ob.rotation_mode = "QUATERNION"
    ob.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    sphere(r, a, mat, segs=32)
    sphere(r, b, mat, segs=32)
    return ob


def area(name, loc, target, energy, colour="#FFF4EA", size=2.0) -> None:
    bpy.ops.object.light_add(type="AREA", location=loc)
    lt = bpy.context.object
    lt.name = name
    lt.data.energy = energy
    lt.data.size = size
    lt.data.color = hexrgb(colour)[:3]
    lt.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()


def studio(target=(0, 0, 0.5), scale=1.0) -> None:
    area("key", (3.5 * scale, -3.5 * scale, 5 * scale), target, 900 * scale * scale, "#FFF1E0", 3 * scale)
    area("fill", (-4.5 * scale, -2.5 * scale, 2.5 * scale), target, 260 * scale * scale, "#C9B8FF", 4 * scale)
    area("rim_m", (-2.5 * scale, 4 * scale, 3.5 * scale), target, 700 * scale * scale, "#FF4FD8", 2 * scale)
    area("rim_b", (3.5 * scale, 3.5 * scale, 2.5 * scale), target, 600 * scale * scale, "#5A6BFF", 2 * scale)


def camera(loc, target, lens=50.0) -> None:
    bpy.ops.object.camera_add(location=loc)
    cam = bpy.context.object
    cam.data.lens = lens
    cam.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam


# ----------------------------------------------------------------- tiles --

def bricks() -> None:
    yellow = material("brick_yellow", "#FFB800", 0.18, coat=1.0)
    blue = material("brick_blue", "#2A63F5", 0.18, coat=1.0)

    def brick(x, y, z, sx, sy, mat):
        u = 0.8
        rbox((sx * u, sy * u, 0.96 * u * 0.9), (x, y, z), mat, bevel=0.05)
        for i in range(sx):
            for j in range(sy):
                cyl(0.24 * u, 0.18 * u, (x + (i - (sx - 1) / 2) * u, y + (j - (sy - 1) / 2) * u, z + 0.43 * u),
                    mat, bevel=0.03)
    brick(-0.85, 0.0, 0.35, 2, 2, yellow)
    brick(0.85, 0.0, 0.35, 2, 2, yellow)
    brick(0.0, 0.0, 1.05, 2, 2, blue)
    studio((0, 0, 0.6))
    camera((4.6, -6.2, 4.4), (0, 0, 0.62), 64)


def tree_island() -> None:
    grass = material("grass", "#58C43A", 0.6, sss=0.05)
    rock = material("rock", "#9C8FB8", 0.7)
    dirt = material("dirt", "#7A5236", 0.8)
    trunk = material("trunk", "#7B4A2A", 0.7)
    leaf = material("leaf", "#3FAE2F", 0.55, sss=0.15)
    leaf2 = material("leaf2", "#5CCB3C", 0.55, sss=0.15)
    # island: grass cap over a tapering rocky base, displaced for a hand-made look
    sphere(1.95, (0, 0, 0.0), grass, scale=(1, 1, 0.16), segs=64)
    bpy.ops.mesh.primitive_cone_add(radius1=1.9, radius2=0.15, depth=1.7, location=(0, 0, -0.95), vertices=64)
    base = bpy.context.object
    tex = bpy.data.textures.new("rocky", "CLOUDS")
    tex.noise_scale = 0.45
    disp = base.modifiers.new("sub", "SUBSURF")
    disp.levels = 3
    d = base.modifiers.new("disp", "DISPLACE")
    d.texture = tex
    d.strength = 0.45
    smooth(base)
    link(base, rock)
    cyl(1.92, 0.12, (0, 0, -0.2), dirt, verts=64)
    # tree
    capsule(Vector((0.2, 0.1, 0.1)), Vector((0.25, 0.1, 1.3)), 0.16, trunk)
    for (x, y, z, r, m) in [(0.25, 0.1, 1.75, 0.75, leaf), (-0.35, 0.0, 1.45, 0.55, leaf2), (0.8, 0.2, 1.4, 0.5, leaf2),
                            (0.3, -0.35, 2.15, 0.5, leaf2), (0.2, 0.45, 1.5, 0.5, leaf)]:
        sphere(r, (x, y, z), m, segs=40)
    for (x, y, s) in [(-1.1, -0.6, 0.28), (-0.7, -1.0, 0.18), (1.2, -0.7, 0.22)]:
        sphere(s, (x, y, 0.2), rock, scale=(1.2, 1, 0.7))
    studio((0, 0, 0.5), 1.2)
    camera((4.6, -6.4, 4.2), (0, 0, 0.45), 54)


def mic() -> None:
    chrome = material("chrome", "#D9DCE8", 0.12, metal=1.0)
    grille = material("grille", "#B8BCCB", 0.25, metal=1.0)
    gold = material("gold", "#FFB01F", 0.2, metal=1.0)
    dark = material("dark", "#1C1630", 0.3)
    head = sphere(0.55, (0, 0, 1.55), grille, scale=(1, 1, 1.25), segs=32)
    wf = head.modifiers.new("wire", "WIREFRAME")
    wf.thickness = 0.03
    sphere(0.5, (0, 0, 1.55), dark, scale=(1, 1, 1.22))
    cyl(0.58, 0.14, (0, 0, 1.05), gold, bevel=0.03)
    cyl(0.4, 0.9, (0, 0, 0.55), chrome, bevel=0.04)
    cyl(0.12, 0.5, (0, 0, -0.1), chrome)
    cyl(0.6, 0.1, (0, 0, -0.35), chrome, bevel=0.04)
    # glowing waveform bars either side
    for side, col in ((-1, "#FF4FD8"), (1, "#4FD8FF")):
        glow = material(f"wave{side}", col, 0.3, coat=0.5, emit=col, emit_strength=0.5)
        for i in range(7):
            hgt = 0.25 + 0.75 * abs(math.sin(i * 1.3 + side))
            rbox((0.09, 0.09, hgt), (side * (0.95 + i * 0.2), 0, 1.3), glow, bevel=0.04)
    studio((0, 0, 1.0))
    camera((0.0, -7.2, 2.0), (0, 0, 1.05), 60)


def stripes(name: str) -> bpy.types.Material:
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    p = nt.nodes["Principled BSDF"]
    p.inputs["Roughness"].default_value = 0.3
    p.inputs["Coat Weight"].default_value = 0.5
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Rotation"].default_value = (0, math.radians(40), 0)
    mp.inputs["Scale"].default_value = (1.7, 1.7, 1.7)
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(mp.outputs["Vector"], sep.inputs["Vector"])
    frac = nt.nodes.new("ShaderNodeMath")
    frac.operation = "FRACT"
    nt.links.new(sep.outputs["X"], frac.inputs[0])
    step = nt.nodes.new("ShaderNodeMath")
    step.operation = "GREATER_THAN"
    step.inputs[1].default_value = 0.5
    nt.links.new(frac.outputs[0], step.inputs[0])
    ramp = nt.nodes.new("ShaderNodeMix")
    ramp.data_type = "RGBA"
    ramp.inputs[6].default_value = hexrgb("#F4F1FB")
    ramp.inputs[7].default_value = hexrgb("#15111F")
    nt.links.new(step.outputs[0], ramp.inputs[0])
    nt.links.new(ramp.outputs[2], p.inputs["Base Color"])
    return m


def prism(points: list, depth: float, loc, mat) -> bpy.types.Object:
    verts = [(x, -depth / 2, z) for x, z in points] + [(x, depth / 2, z) for x, z in points]
    n = len(points)
    faces = [list(range(n))[::-1], list(range(n, 2 * n))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    me = bpy.data.meshes.new("prism")
    me.from_pydata(verts, [], faces)
    ob = bpy.data.objects.new("prism", me)
    bpy.context.collection.objects.link(ob)
    ob.location = loc
    b = ob.modifiers.new("bevel", "BEVEL")
    b.width = 0.04
    b.segments = 3
    return link(ob, mat)


def clapper() -> None:
    board = material("board", "#2A2340", 0.3, coat=0.6)
    bars = stripes("bars")
    gold = material("gold", "#FFB01F", 0.2, metal=1.0)
    play = material("play", "#C9A2FF", 0.3, emit="#B98CFF", emit_strength=2.5)
    rbox((2.8, 0.3, 1.8), (0, 0, 0.9), board, bevel=0.1)
    rbox((2.9, 0.34, 0.3), (0, 0, 1.95), bars, bevel=0.05)
    top = rbox((2.9, 0.34, 0.3), (0, 0, 0), bars, bevel=0.05)
    top.location = (0.05, 0, 2.38)
    top.rotation_euler = (0, -0.32, 0)
    cyl(0.12, 0.42, (-1.38, 0, 2.08), gold, rot=(math.pi / 2, 0, 0))
    prism([(-0.32, -0.42), (-0.32, 0.42), (0.42, 0.0)], 0.1, (0.05, -0.2, 0.88), play)
    studio((0, 0, 1.0))
    camera((2.6, -6.8, 3.2), (0, 0, 1.2), 66)


def face(o: Vector, r: float, skin, iris_col: str, hair, brow_col: str, smile=True) -> None:
    """A stylised cartoon head: big eyes with highlights, brows, cheeks, smile."""
    white = material("eye_white", "#FFFFFF", 0.15, coat=1.0)
    iris = material("iris_" + iris_col, iris_col, 0.2, coat=1.0)
    pupil = material("pupil", "#0D0A14", 0.1, coat=1.0)
    shine = material("shine", "#FFFFFF", 0.1, emit="#FFFFFF", emit_strength=3.0)
    cheek = material("cheek", "#FF8FA0", 0.6, alpha=1.0)
    mouth = material("mouth", "#5A1E2A", 0.4)
    brow = material("brow_" + brow_col, brow_col, 0.5)
    sphere(r, o, skin, scale=(1.0, 0.95, 1.0))
    for side in (-1, 1):
        e = o + Vector((side * 0.36 * r, -0.8 * r, 0.08 * r))
        sphere(0.33 * r, e, white, scale=(0.9, 0.55, 1.12))
        sphere(0.25 * r, e + Vector((0, -0.11 * r, -0.03 * r)), iris, scale=(0.9, 0.5, 1.05))
        sphere(0.13 * r, e + Vector((0, -0.18 * r, -0.03 * r)), pupil, scale=(0.9, 0.5, 1.0))
        sphere(0.06 * r, e + Vector((0.07 * r, -0.24 * r, 0.1 * r)), shine)
        capsule(e + Vector((-0.13 * r, -0.1 * r, 0.46 * r - side * 0.03 * r)), e + Vector((0.13 * r, -0.1 * r, 0.46 * r + side * 0.03 * r)), 0.03 * r, brow)
        sphere(0.13 * r, o + Vector((side * 0.55 * r, -0.72 * r, -0.28 * r)), cheek, scale=(1.0, 0.35, 0.7))
        sphere(0.2 * r, o + Vector((side * 0.98 * r, 0, -0.05 * r)), skin, scale=(0.5, 0.8, 1.0))
    sphere(0.09 * r, o + Vector((0, -0.97 * r, -0.15 * r)), skin)
    if smile:
        sphere(0.2 * r, o + Vector((0, -0.86 * r, -0.42 * r)), mouth, scale=(1.5, 0.45, 0.5))
        sphere(0.1 * r, o + Vector((0, -0.92 * r, -0.46 * r)), material("tongue_c", "#FF7A93", 0.35), scale=(1.0, 0.4, 0.5))


def characters() -> None:
    # Diverse children and their dog, as in the Sponsor's hub tile art.
    skin_a = material("skin_a", "#F3C7A2", 0.45, sss=0.15)
    skin_b = material("skin_b", "#A86E4A", 0.45, sss=0.15)
    hair_a = material("hair_a", "#5A3420", 0.45, coat=0.3)
    hair_b = material("hair_b", "#1E1512", 0.45, coat=0.3)
    tee_a = material("tee_a", "#3E7BFF", 0.5)
    tee_b = material("tee_b", "#FF6B8A", 0.5)
    bow = material("bow", "#FFD23F", 0.35, coat=0.6)
    fur = material("fur", "#D9A066", 0.55, sss=0.1)
    fur_w = material("fur_w", "#FFF3E3", 0.55, sss=0.1)
    ear = material("ear", "#8A5530", 0.6)
    nose = material("nose", "#140F12", 0.15, coat=1.0)
    tongue = material("tongue", "#FF6F8E", 0.35)
    # girl (right, behind)
    g = Vector((0.75, 0.6, 1.35))
    rbox((1.3, 0.8, 0.9), g + Vector((0, 0.1, -1.05)), tee_b, bevel=0.3)
    face(g, 0.62, skin_b, "#4A2C1A", hair_b, "#1E1512")
    for (x, z, rr) in [(-0.5, 0.35, 0.3), (-0.2, 0.55, 0.32), (0.15, 0.58, 0.32), (0.48, 0.38, 0.3), (-0.62, 0.0, 0.28), (0.62, 0.02, 0.28),
                       (-0.55, -0.35, 0.24), (0.58, -0.32, 0.24), (0.0, 0.3, 0.38)]:
        sphere(rr, g + Vector((x, 0.18, z)), hair_b)
    sphere(0.16, g + Vector((0.45, -0.05, 0.6)), bow, scale=(1.3, 0.6, 0.8))
    # boy (left, front)
    b = Vector((-0.6, 0.0, 1.15))
    rbox((1.35, 0.8, 0.9), b + Vector((0, 0.1, -1.05)), tee_a, bevel=0.3)
    face(b, 0.66, skin_a, "#3B6A2E", hair_a, "#5A3420")
    sphere(0.7, b + Vector((0, 0.12, 0.2)), hair_a, scale=(1.02, 0.95, 0.78))
    for (x, z, rr, y) in [(-0.35, 0.5, 0.22, -0.4), (-0.05, 0.6, 0.24, -0.42), (0.25, 0.55, 0.22, -0.4), (0.5, 0.4, 0.18, -0.3)]:
        sphere(rr, b + Vector((x, y, z)), hair_a, scale=(1.0, 0.8, 0.7))
    # dog (front, lower left)
    d = Vector((-1.45, -0.7, 0.55))
    sphere(0.48, d, fur, scale=(1.0, 0.95, 0.92))
    sphere(0.28, d + Vector((0, -0.38, -0.12)), fur_w, scale=(1.1, 0.9, 0.75))
    sphere(0.09, d + Vector((0, -0.62, -0.02)), nose, scale=(1.2, 0.8, 0.8))
    sphere(0.08, d + Vector((0, -0.55, -0.3)), tongue, scale=(1.0, 0.6, 1.3))
    for side in (-1, 1):
        sphere(0.2, d + Vector((side * 0.45, 0.05, 0.05)), ear, scale=(0.45, 0.7, 1.3))
        e = d + Vector((side * 0.17, -0.4, 0.12))
        sphere(0.085, e, nose)
        sphere(0.025, e + Vector((side * 0.02, -0.07, 0.03)), material("dshine", "#FFFFFF", 0.1, emit="#FFFFFF", emit_strength=3.0))
    studio((0, 0, 1.0))
    camera((0.6, -7.0, 1.6), (-0.3, 0, 1.0), 60)


def runner() -> None:
    body = material("runner", "#F6F1FC", 0.25, coat=0.8)
    trail = [material(f"trail{i}", "#D86BFF", 0.4, emit="#C94CFF", emit_strength=1.5 + i, alpha=0.35 + 0.15 * i) for i in range(3)]

    def figure(dx: float, mat) -> None:
        o = Vector((dx, 0, 0))
        sphere(0.32, o + Vector((0.35, 0, 2.35)), mat, segs=40)
        capsule(o + Vector((0.2, 0, 1.95)), o + Vector((0.0, 0, 1.25)), 0.24, mat)
        capsule(o + Vector((0.15, 0, 1.85)), o + Vector((0.65, 0, 1.55)), 0.11, mat)
        capsule(o + Vector((0.65, 0, 1.55)), o + Vector((0.85, 0, 1.95)), 0.1, mat)
        capsule(o + Vector((0.1, 0, 1.85)), o + Vector((-0.45, 0, 1.6)), 0.11, mat)
        capsule(o + Vector((-0.45, 0, 1.6)), o + Vector((-0.6, 0, 1.15)), 0.1, mat)
        capsule(o + Vector((0.0, 0, 1.2)), o + Vector((0.5, 0, 0.75)), 0.14, mat)
        capsule(o + Vector((0.5, 0, 0.75)), o + Vector((0.4, 0, 0.15)), 0.12, mat)
        capsule(o + Vector((0.0, 0, 1.2)), o + Vector((-0.45, 0, 0.8)), 0.14, mat)
        capsule(o + Vector((-0.45, 0, 0.8)), o + Vector((-0.95, 0, 0.75)), 0.12, mat)
    for i, m in enumerate(trail):
        figure(-1.6 + i * 0.55, m)
    figure(0.55, body)
    studio((0, 0, 1.2))
    camera((0.3, -8.0, 1.5), (-0.4, 0, 1.25), 62)


TILES = {"characters": characters, "objects": bricks, "worlds": tree_island, "voice": mic, "movie": clapper, "motion": runner}


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--only", default="")
    ap.add_argument("--samples", type=int, default=96)
    a = ap.parse_args(argv)
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    for name, build in TILES.items():
        if a.only and name != a.only:
            continue
        reset()
        bpy.context.scene.cycles.samples = a.samples
        build()
        bpy.context.scene.render.filepath = str(out / f"{name}.png")
        bpy.ops.render.render(write_still=True)
        print("TILE", name)
    return 0


if __name__ == "__main__":
    sys.exit(main())
