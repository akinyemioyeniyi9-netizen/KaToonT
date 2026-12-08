# SPDX-License-Identifier: MIT
"""Builds Kato, the KaToonT brand character, and his hat parts from code.

Runs headless with the official Blender Python module (bpy, Blender 5.2 LTS,
pinned in assets/pipeline/requirements-blender.txt). Everything is procedural
and seeded, so the same inputs give the same model: there is no hand-edited
.blend file to keep in sync. Outputs (all under --out, normally app/assets):

  characters/kato/kato.glb           rigged, skinned Kato with idle, react,
                                     land and wave clips, baked AO map
  characters/parts/hat_<id>.glb      hat parts, origin at the hat socket
  characters/thumbs/<part>.png       3D thumbnails under the thumbnail rig
  characters/manifest.json           part catalogue (slots, IDs, budgets)
  characters/kato/kato_hero.png      reference render (only with --hero)

Usage: python build_kato.py --out app/assets [--hero] [--preview out.png]

Kato is a proposal awaiting Sponsor approval (KAT-004 open decision), so the
whole character lives in this one script and one output folder: replacing
him means replacing this file, not untangling the app.
"""
from __future__ import annotations

import argparse
import json
import math
import random
import sys
from pathlib import Path

import bpy  # noqa: I001  (bpy must load before bmesh and mathutils)
import bmesh
from mathutils import Matrix, Quaternion, Vector

FPS = 30
BODY_HEIGHT = 2.0  # feet to crown, metres; the hat adds about 0.45
UP = Vector((0, 0, 1))
FWD = Vector((0, -1, 0))  # Blender front view: the character faces -Y

# KAT-004 palette (sRGB hex). Body is coral by default and recolourable.
PALETTE = {
    "coral": "#FF6B5A",
    "belly": "#FFC2B0",
    "violet": "#6540C9",
    "lavender": "#BBA5FF",
    "ink": "#18152B",
    "paper": "#F7F5FF",
    "blush": "#FF8E9E",
    "inner_ear": "#FFB3BF",
    "mouth": "#4A1A3A",
    "thread": "#FFF3E2",
    "gold": "#F5B83D",
    "teal": "#2DD4BF",
    "amber": "#FFB020",
}

# Budgets from KAT-004 (Tier A hero character) and ADR-006.
BUDGET = {
    "kato_triangles": 8500,      # Kato without a hat
    "hat_triangles": 1500,       # each hat part
    "worn_triangles": 10000,     # Kato in his heaviest outfit (one part per slot)
    "bones": 64,
    "influences": 4,
    "texture_px": 1024,
    # Per-slot allowances that keep the heaviest outfit within worn_triangles.
    "slot_triangles": {"hat": 850, "ears": 600, "eyewear": 310, "neck": 360, "feet": 400, "tail": 240},
}


# --------------------------------------------------------------------------- #
# Helpers
# --------------------------------------------------------------------------- #

def srgb_to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_rgba(h: str, alpha: float = 1.0) -> tuple:
    h = h.lstrip("#")
    return tuple(srgb_to_linear(int(h[i:i + 2], 16) / 255.0) for i in (0, 2, 4)) + (alpha,)


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = FPS
    scene.unit_settings.system = "METRIC"


def link(obj: bpy.types.Object) -> bpy.types.Object:
    bpy.context.scene.collection.objects.link(obj)
    return obj


def activate(obj: bpy.types.Object) -> None:
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)


def apply_all(obj: bpy.types.Object) -> None:
    activate(obj)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def apply_modifiers(obj: bpy.types.Object) -> None:
    activate(obj)
    for m in list(obj.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def mesh_object(name: str, bm: bmesh.types.BMesh) -> bpy.types.Object:
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    return link(bpy.data.objects.new(name, me))


def shade_smooth(obj: bpy.types.Object) -> None:
    for p in obj.data.polygons:
        p.use_smooth = True


def uv_sphere(name: str, radius: float, segments: int, rings: int) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings, radius=radius, calc_uvs=True)
    obj = mesh_object(name, bm)
    shade_smooth(obj)
    return obj


def ellipsoid(name: str, radii, segments: int = 16, rings: int = 10) -> bpy.types.Object:
    obj = uv_sphere(name, 1.0, segments, rings)
    obj.scale = radii
    apply_all(obj)
    return obj


def tri_count(obj: bpy.types.Object) -> int:
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def look_rotation(forward: Vector, up: Vector = UP) -> Quaternion:
    """Rotation that maps local -Y to `forward` (our 'front') and +Z towards up."""
    f = forward.normalized()
    back = -f
    r = back.cross(up)
    if r.length < 1e-6:
        r = Vector((1, 0, 0))
    r.normalize()
    u = r.cross(back).normalized()
    # Columns: local X -> r, local Y -> -f, local Z -> u
    m = Matrix((r, -f, u)).transposed()
    return m.to_quaternion()


# --------------------------------------------------------------------------- #
# Materials (Principled BSDF, exported as glTF PBR + sheen + clearcoat)
# --------------------------------------------------------------------------- #

def material(name: str, colour: str, rough: float, *, sheen: float = 0.0, sheen_tint: str | None = None,
             coat: float = 0.0, coat_rough: float = 0.05, metal: float = 0.0, emission: float = 0.0,
             image: bpy.types.Image | None = None) -> bpy.types.Material:
    old = bpy.data.materials.get(name)
    if old is not None:  # free the name: GLBs must carry it exactly (no .001)
        old.name = name + "~built"
    mat = bpy.data.materials.new(name)
    assert mat.name == name, mat.name
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = hex_rgba(colour)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if sheen:
        bsdf.inputs["Sheen Weight"].default_value = sheen
        bsdf.inputs["Sheen Roughness"].default_value = 0.35
        bsdf.inputs["Sheen Tint"].default_value = hex_rgba(sheen_tint or "#FFFFFF")
    if coat:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = coat_rough
    if emission:
        bsdf.inputs["Emission Color"].default_value = hex_rgba(colour)
        bsdf.inputs["Emission Strength"].default_value = emission
    if image is not None:
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = image
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    mat.diffuse_color = hex_rgba(colour)
    return mat


def assign(obj: bpy.types.Object, mat: bpy.types.Material) -> None:
    obj.data.materials.clear()
    obj.data.materials.append(mat)


# --------------------------------------------------------------------------- #
# Kato body: a soft plush figure with human proportions (about three heads
# tall): head, neck, torso, arms and legs fused into one clay surface (voxel
# union, volume-kept smoothing, quad-flowed); hands are separate soft pieces.
# --------------------------------------------------------------------------- #

# Landmarks in metres (Blender axes: Z up, the front is -Y). Mirrored on X
# for the right side. The face, sockets, rig and every wearable part are
# placed from these and from ray casts against the fused surface.
ANATOMY = {
    "head_centre": Vector((0.0, 0.0, 1.69)),
    "head_radii": (0.315, 0.29, 0.31),     # crown at 2.0 m, chin at 1.38 m
    "neck": (Vector((0.0, 0.015, 1.27)), Vector((0.0, 0.0, 1.52)), 0.080),
    "torso_centre": Vector((0.0, 0.005, 1.05)),
    "torso_radii": (0.215, 0.15, 0.30),
    "shoulder": Vector((0.24, 0.01, 1.215)),
    "elbow": Vector((0.315, 0.035, 0.965)),
    "wrist": Vector((0.35, -0.01, 0.75)),
    "hip": Vector((0.118, 0.0, 0.84)),
    "knee": Vector((0.122, -0.012, 0.465)),
    "ankle": Vector((0.125, 0.012, 0.115)),
    # Foot: ellipsoid radii, centre and toe-out yaw (degrees).
    "foot_radii": (0.088, 0.15, 0.066),
    "foot_centre": Vector((0.13, -0.05, 0.066)),
    "foot_yaw": 8.0,
    # Face (z heights on the front of the head; x for the left side).
    "eye_radius": 0.07,
    "eye": (0.118, 1.665),
    "brow": (0.12, 1.752),
    "nose": 1.598,
    "mouth": 1.538,
    "cheek": (0.175, 1.588),
    # Ears high on the sides of the head; the crest at the front of the crown.
    "ear_ray": (Vector((0.75, 0.04, 2.0)), Vector((-1.0, 0.0, -0.35))),
    "crest_y": -0.10,
    # Felt tummy patch and the tail.
    "belly": (0.0, 0.99, 0.125, 0.145),
    "tail_z": 0.86,
}

# How much smaller the old head-sized parts are on the new head (ears, crest).
HEAD_SCALE = 0.62


def _capsule(name: str, a: Vector, b: Vector, ra: float, rb: float, steps: int = 0,
             bulge: float = 0.0) -> list:
    """Spheres along a segment (radius ra at a to rb at b, with an optional
    mid bulge); the voxel union below turns them into one smooth limb."""
    length = (b - a).length
    steps = steps or max(3, int(length / 0.025))
    out = []
    for i in range(steps + 1):
        t = i / steps
        r = ra + (rb - ra) * t + bulge * math.sin(math.pi * t) ** 2
        s = uv_sphere(f"{name}{i}", r, 16, 10)
        s.location = a.lerp(b, t)
        apply_all(s)
        out.append(s)
    return out


def _head() -> bpy.types.Object:
    """A round cranium with soft full cheeks, narrowing to a small chin."""
    rx, ry, rz = ANATOMY["head_radii"]
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=48, v_segments=32, radius=1.0)
    for v in bm.verts:
        x, y, z = v.co
        low = max(0.0, -z)
        jaw = 1.0 - 0.20 * low ** 1.6           # narrower towards the chin
        cheek = 1.0 + 0.05 * math.exp(-((z + 0.25) / 0.25) ** 2)  # full cheeks
        back = 1.06 if y > 0 and z > -0.2 else 1.0  # rounder back of the head
        nx = x * rx * jaw * cheek
        ny = y * ry * (back if y > 0 else 1.0) * (1.0 - 0.10 * low ** 2)
        nz = z * rz
        if y < 0:
            ny -= 0.02 * low * (-y)               # chin a touch forward
        v.co = ANATOMY["head_centre"] + Vector((nx, ny, nz))
    return mesh_object("Head", bm)


def _torso() -> bpy.types.Object:
    """Chest, a soft waist and a rounded seat; shoulders slope (relaxed)."""
    rx, ry, rz = ANATOMY["torso_radii"]
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=40, v_segments=28, radius=1.0)
    for v in bm.verts:
        x, y, z = v.co
        rho = math.hypot(x, y)
        if rho > 1e-6:
            full = (1.0 - abs(z) ** 2.6) ** (1 / 2.6)  # boxier than a sphere
            x, y = x / rho * full, y / rho * full
        # Width by height: chest 1.0, waist 0.90, hips 0.98.
        w = 0.90 + 0.10 * math.exp(-((z - 0.45) / 0.35) ** 2) + 0.08 * math.exp(-((z + 0.6) / 0.3) ** 2)
        d = 1.0 + 0.06 * math.exp(-((z - 0.35) / 0.3) ** 2)
        ny = y * ry * d
        if y < 0:
            ny -= 0.022 * math.exp(-((z + 0.15) / 0.35) ** 2)  # soft round tummy
        else:
            ny += 0.03 * math.exp(-((z + 0.75) / 0.25) ** 2)   # seat
        v.co = ANATOMY["torso_centre"] + Vector((x * rx * w, ny, z * rz))
    return mesh_object("Torso", bm)


def build_body() -> bpy.types.Object:
    A = ANATOMY
    pieces = [_head(), _torso()]
    na, nb, nr = A["neck"]
    pieces += _capsule("Neck", na, nb, nr * 1.08, nr * 0.95)
    for s in (-1, 1):
        def m(v: Vector) -> Vector:
            return Vector((v.x * s, v.y, v.z))
        # Shoulder cap rounds the join between torso and arm.
        cap = ellipsoid(f"Shoulder{s}", (0.10, 0.08, 0.07), 16, 10)
        cap.location = m(A["shoulder"]) + Vector((-0.045 * s, 0, 0.0))
        apply_all(cap)
        pieces.append(cap)
        pieces += _capsule(f"UpperArm{s}", m(A["shoulder"]), m(A["elbow"]), 0.066, 0.052, bulge=0.004)
        pieces += _capsule(f"Forearm{s}", m(A["elbow"]), m(A["wrist"]), 0.052, 0.041, bulge=0.005)
        pieces += _capsule(f"Thigh{s}", m(A["hip"]) + Vector((0, 0, 0.04)), m(A["knee"]), 0.100, 0.072)
        pieces += _capsule(f"Shin{s}", m(A["knee"]), m(A["ankle"]), 0.074, 0.054, bulge=0.010)
        foot = ellipsoid(f"Foot{s}", A["foot_radii"], 24, 16)
        foot.rotation_euler = (0, 0, math.radians(-A["foot_yaw"] * s))
        foot.location = m(A["foot_centre"])
        apply_all(foot)
        pieces.append(foot)
    body = join(pieces, "Kato_Body")
    # Fuse into one soft clay surface: voxel union, then round the seams
    # while keeping volume (thin limbs must not shrink away).
    rm = body.modifiers.new("Remesh", "REMESH")
    rm.mode = "VOXEL"
    rm.voxel_size = 0.008
    rm.adaptivity = 0.0
    apply_modifiers(body)
    sm = body.modifiers.new("Fillet", "LAPLACIANSMOOTH")
    sm.lambda_factor = 0.6
    sm.iterations = 6
    sm.use_volume_preserve = True
    apply_modifiers(body)
    # Flatten the soles so he stands on the floor.
    zmin = min(v.co.z for v in body.data.vertices)
    for v in body.data.vertices:
        v.co.z -= zmin
        if v.co.z < 0.02:
            v.co.z *= 0.25
    activate(body)
    before = len(body.data.polygons)
    bpy.ops.object.quadriflow_remesh(target_faces=BODY_QUADS, seed=7, use_preserve_sharp=False,
                                     use_preserve_boundary=False, smooth_normals=True)
    if len(body.data.polygons) == before:
        dec = body.modifiers.new("Decimate", "DECIMATE")
        dec.ratio = BODY_QUADS * 2 / max(1, before * 2)
        apply_modifiers(body)
    print("body faces", before, "->", len(body.data.polygons), "tris", tri_count(body))
    shade_smooth(body)
    return body


BODY_QUADS = 1900


def build_hands(mats) -> dict:
    """Soft four-fingered hands with a thumb: a padded palm and rounded
    fingers that curl a little, relaxed. Rigid to hand.L / hand.R."""
    import wearables as W  # sweep() lives with the parts; no cycle at call time
    out = {}
    A = ANATOMY
    for side, s in (("L", 1), ("R", -1)):
        wrist = Vector((A["wrist"].x * s, A["wrist"].y, A["wrist"].z))
        down = (Vector((0.012 * s, -0.012, -1.0))).normalized()
        inward = Vector((-s, 0, 0))          # the palm faces the thigh
        front = Vector((0, -1, 0))
        pieces = []
        palm = ellipsoid(f"Palm.{side}", (0.026, 0.044, 0.050), 10, 7)
        palm.location = wrist + down * 0.052
        apply_all(palm)
        pieces.append(palm)
        # Four fingers across the palm, front to back, tips curling inward.
        for i, (dy, length, r) in enumerate(((-0.030, 0.060, 0.0125), (-0.010, 0.066, 0.0130),
                                             (0.010, 0.062, 0.0125), (0.029, 0.050, 0.0115))):
            base = wrist + down * 0.088 + front * (-dy) + inward * 0.002
            pts = [base, base + down * (length * 0.55) + inward * 0.006,
                   base + down * length + inward * 0.020]
            pieces.append(W.sweep(f"Finger{i}.{side}", pts, [r, r * 0.95, r * 0.85], 6, cap_start=False,
                                  cap_end=True, tip=0.9, up_hint=inward))
        tb = wrist + down * 0.045 + front * 0.036 + inward * 0.010
        tpts = [tb, tb + down * 0.030 + front * 0.016 + inward * 0.012,
                tb + down * 0.056 + front * 0.012 + inward * 0.024]
        pieces.append(W.sweep(f"Thumb.{side}", tpts, [0.015, 0.014, 0.012], 6, cap_start=False, cap_end=True,
                              tip=0.9, up_hint=inward))
        hand = join(pieces, f"Kato_Hand.{side}")
        shade_smooth(hand)
        assign(hand, mats["soft"])
        out[f"hand.{side}"] = hand
    return out


def surface_hit(body: bpy.types.Object, origin: Vector, direction: Vector):
    ok, loc, normal, _ = body.ray_cast(origin, direction.normalized())
    if not ok:
        raise RuntimeError(f"no surface from {tuple(origin)} towards {tuple(direction)}")
    return loc, normal.normalized()


def front_hit(body, x: float, z: float):
    return surface_hit(body, Vector((x, -3.0, z)), FWD * -1)


# --------------------------------------------------------------------------- #
# Face, patch, ears, tuft, tail
# --------------------------------------------------------------------------- #

def eye_texture(size: int = 512) -> bpy.types.Image:
    """Polar eye map: centre of the image is the front pole of the eyeball."""
    img = bpy.data.images.new("Kato_Eye", size, size, alpha=False)
    px = [0.0] * (size * size * 4)
    sclera = hex_rgba("#FFFDF8")
    iris_out = hex_rgba("#2A1960")
    iris_in = hex_rgba("#6A4BD8")
    pupil = hex_rgba("#0E0A1C")
    hi = (1.0, 1.0, 1.0, 1.0)
    for j in range(size):
        for i in range(size):
            u = (i + 0.5) / size - 0.5
            v = (j + 0.5) / size - 0.5
            r = math.hypot(u, v)  # 0.5 == 180 degrees from front
            ang = r * 360.0      # degrees from the front pole
            if ang < 15.5:
                c = pupil
            elif ang < 37.0:
                t = (ang - 15.5) / 21.5
                t2 = t ** 0.8
                c = tuple(iris_in[k] * (1 - t2) + iris_out[k] * t2 for k in range(4))
                # subtle radial fibres
                fib = 0.06 * math.sin(math.atan2(v, u) * 22)
                c = tuple(min(1.0, max(0.0, c[k] * (1 + fib))) for k in range(3)) + (1.0,)
            elif ang < 39.5:
                c = iris_out
            else:
                c = sclera
            # catchlights: a big one upper left, a small one lower right
            for (cu, cv, cr) in ((-0.035, 0.040, 0.020), (0.032, -0.030, 0.009)):
                if math.hypot(u - cu, v - cv) < cr:
                    c = hi
            k = (j * size + i) * 4
            px[k:k + 4] = c
    img.pixels = px
    img.file_format = "PNG"
    img.pack()
    return img


def polar_uv(obj: bpy.types.Object) -> None:
    """UV map a sphere around its local -Y pole (centre of the texture)."""
    me = obj.data
    uv = me.uv_layers.new(name="UVMap") if not me.uv_layers else me.uv_layers[0]
    for loop in me.loops:
        d = me.vertices[loop.vertex_index].co.normalized()
        theta = math.acos(max(-1.0, min(1.0, -d.y)))
        phi = math.atan2(d.z, d.x)
        rr = theta / math.pi * 0.5
        uv.data[loop.index].uv = (0.5 + rr * math.cos(phi), 0.5 + rr * math.sin(phi))


def build_face(body, mats) -> dict:  # noqa: C901
    parts = {}
    A = ANATOMY
    eye_r = A["eye_radius"]
    eye_pos = {}
    for side, s in (("L", 1), ("R", -1)):
        loc, n = front_hit(body, A["eye"][0] * s, A["eye"][1])
        centre = loc - n * (eye_r * 0.45)
        direction = (FWD + Vector((0.14 * s, 0, 0.0))).normalized()
        eye = uv_sphere(f"Kato_Eye.{side}", eye_r, 18, 10)
        polar_uv(eye)
        eye.rotation_mode = "QUATERNION"
        eye.rotation_quaternion = look_rotation(direction)
        eye.location = centre
        apply_all(eye)
        assign(eye, mats["eye"])
        parts[f"eye.{side}"] = eye
        eye_pos[side] = (centre, direction)

        # Upper lid: a soft shell over the top of the eye, rotated open.
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=8, radius=eye_r * 1.07, calc_uvs=True)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -0.002], context="VERTS")
        bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.006)
        lid = mesh_object(f"Kato_Lid.{side}", bm)
        shade_smooth(lid)
        # Open pose: the shell's rim faces forward-down, covering the top ~18%.
        lid.rotation_mode = "QUATERNION"
        lid.rotation_quaternion = look_rotation(direction) @ Quaternion((1, 0, 0), math.radians(-58))
        lid.location = centre
        apply_all(lid)
        assign(lid, mats["soft"])
        parts[f"lid.{side}"] = lid

        # Brow: a slim soft arch, a little higher at the inner end (friendly).
        bloc, bn = front_hit(body, A["brow"][0] * s, A["brow"][1])
        brow = ellipsoid(f"Kato_Brow.{side}", (0.048, 0.010, 0.0105), 10, 4)
        for v in brow.data.vertices:
            v.co.z -= 1.6 * v.co.x ** 2   # arch
        brow.rotation_mode = "QUATERNION"
        brow.rotation_quaternion = look_rotation(-bn) @ Quaternion((0, 1, 0), math.radians(6 * s))
        brow.location = bloc + bn * 0.004
        apply_all(brow)
        assign(brow, mats["brow"])
        parts[f"brow.{side}"] = brow

        # Cheek: a soft blush pad, mostly sunk into the plush.
        cloc, cn = front_hit(body, A["cheek"][0] * s, A["cheek"][1])
        cheek = ellipsoid(f"Kato_Cheek.{side}", (0.042, 0.010, 0.028), 8, 5)
        cheek.rotation_mode = "QUATERNION"
        cheek.rotation_quaternion = look_rotation(-cn)
        cheek.location = cloc - cn * 0.002
        apply_all(cheek)
        assign(cheek, mats["blush"])
        parts[f"cheek.{side}"] = cheek

    # Nose: a small soft button, the body's own plush.
    nloc, nn = front_hit(body, 0.0, A["nose"])
    nose = ellipsoid("Kato_Nose", (0.030, 0.022, 0.022), 8, 6)
    nose.rotation_mode = "QUATERNION"
    nose.rotation_quaternion = look_rotation(-nn)
    nose.location = nloc + nn * 0.010
    apply_all(nose)
    assign(nose, mats["soft"])
    parts["nose"] = nose

    # Mouth: a small closed smile, a curved tube that hugs the surface.
    bm = bmesh.new()
    rings = []
    samples, ring_n, tube_r = 12, 6, 0.0085
    for i in range(samples + 1):
        t = i / samples
        x = (t - 0.5) * 0.11
        z = A["mouth"] + 4.2 * x * x
        loc, n = front_hit(body, x, z)
        centre = loc - n * 0.002
        tangent = Vector((1, 0, 0))
        side_v = n.cross(tangent).normalized()
        ring = []
        for k in range(ring_n):
            a = 2 * math.pi * k / ring_n
            off = (n * math.cos(a) + side_v * math.sin(a)) * tube_r * (0.6 + 0.4 * math.sin(math.pi * t))
            ring.append(bm.verts.new(centre + off))
        rings.append(ring)
    for i in range(samples):
        for k in range(ring_n):
            a, b = rings[i][k], rings[i][(k + 1) % ring_n]
            c, d = rings[i + 1][(k + 1) % ring_n], rings[i + 1][k]
            bm.faces.new((a, b, c, d))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    mouth = mesh_object("Kato_Mouth", bm)
    shade_smooth(mouth)
    assign(mouth, mats["mouth"])
    parts["mouth"] = mouth
    return parts, eye_pos


def build_belly(body, mats) -> list:
    """Felt belly patch, sewn on with a running stitch (KAT-004 plush finish)."""
    out = []
    cx, cz, rx, rz = ANATOMY["belly"]
    bm = bmesh.new()
    ring_n, rad_n = 24, 4
    centre_loc, centre_n = front_hit(body, cx, cz)
    grid = []
    for r in range(rad_n + 1):
        row = []
        for k in range(ring_n if r else 1):
            t = r / rad_n
            a = 2 * math.pi * k / ring_n
            x = cx + math.cos(a) * rx * t
            z = cz + math.sin(a) * rz * t
            loc, n = front_hit(body, x, z)
            puff = 0.008 * (1 - t ** 3)  # slightly stuffed in the middle
            row.append(bm.verts.new(loc + n * (0.003 + puff)))
        grid.append(row)
    for k in range(ring_n):
        bm.faces.new((grid[0][0], grid[1][(k + 1) % ring_n], grid[1][k]))
    for r in range(1, rad_n):
        for k in range(ring_n):
            a, b = grid[r][k], grid[r][(k + 1) % ring_n]
            c, d = grid[r + 1][(k + 1) % ring_n], grid[r + 1][k]
            bm.faces.new((a, b, c, d))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    patch = mesh_object("Kato_Belly", bm)
    shade_smooth(patch)
    # Normals must face outward (away from the body centre line).
    me = patch.data
    if me.polygons[len(me.polygons) // 2].normal.y > 0:
        activate(patch)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.flip_normals()
        bpy.ops.object.mode_set(mode="OBJECT")
    assign(patch, mats["belly"])
    out.append(patch)

    # Running stitch just inside the edge.
    bm = bmesh.new()
    count = 12
    for k in range(count):
        a = 2 * math.pi * (k + 0.25) / count
        x = cx + math.cos(a) * rx * 0.88
        z = cz + math.sin(a) * rz * 0.88
        loc, n = front_hit(body, x, z)
        tangent = Vector((-math.sin(a) * rx, 0, math.cos(a) * rz)).normalized()
        tmp = bmesh.new()
        bmesh.ops.create_uvsphere(tmp, u_segments=6, v_segments=3, radius=1.0)
        for v in tmp.verts:
            v.co = Vector((v.co.x * 0.017, v.co.y * 0.005, v.co.z * 0.005))
        rot = look_rotation(-n, tangent.cross(-n))
        # map local X along the stitch tangent
        m = Matrix.Translation(loc + n * 0.013) @ rot.to_matrix().to_4x4()
        bmesh.ops.transform(tmp, matrix=m, verts=tmp.verts[:])
        me_tmp = bpy.data.meshes.new("tmp")
        tmp.to_mesh(me_tmp)
        tmp.free()
        bm.from_mesh(me_tmp)
        bpy.data.meshes.remove(me_tmp)
    stitches = mesh_object("Kato_Stitches", bm)
    shade_smooth(stitches)
    assign(stitches, mats["thread"])
    out.append(stitches)
    return out


def ear_anchor(body, s: int):
    """Where an ear roots on the head (shared with the wearable ears)."""
    origin, direction = ANATOMY["ear_ray"]
    loc, n = surface_hit(body, Vector((origin.x * s, origin.y, origin.z)),
                         Vector((direction.x * s, direction.y, direction.z)))
    out_dir = (n + Vector((0, 0, 0.9))).normalized()
    return loc, out_dir


def tail_anchor(body):
    return surface_hit(body, Vector((0, 3.0, ANATOMY["tail_z"])), Vector((0, -1, 0)))


def build_ears_tuft_tail(body, mats) -> dict:
    parts = {}
    k = HEAD_SCALE
    for side, s in (("L", 1), ("R", -1)):
        loc, out_dir = ear_anchor(body, s)
        ear = ellipsoid(f"Kato_Ear.{side}", (0.13 * k, 0.06 * k, 0.12 * k), 14, 8)
        ear.rotation_mode = "QUATERNION"
        ear.rotation_quaternion = look_rotation(FWD + Vector((0.25 * s, 0, 0)), out_dir)
        ear.location = loc + out_dir * 0.075 * k
        apply_all(ear)
        assign(ear, mats["soft"])
        inner = ellipsoid(f"Kato_EarInner.{side}", (0.085 * k, 0.02 * k, 0.075 * k), 10, 6)
        inner.rotation_mode = "QUATERNION"
        inner.rotation_quaternion = look_rotation(FWD + Vector((0.25 * s, 0, 0)), out_dir)
        inner.location = loc + out_dir * 0.085 * k + (FWD + Vector((0.25 * s, 0, 0))).normalized() * 0.045 * k
        apply_all(inner)
        assign(inner, mats["inner_ear"])
        parts[f"ear.{side}"] = [ear, inner]

    # Head crest: three soft curls peeking out at the front of the crown.
    tufts = []
    for i, (x, tilt, h) in enumerate(((-0.07, -22, 0.15), (0.0, 0, 0.19), (0.075, 20, 0.14))):
        loc, n = surface_hit(body, Vector((x * k, ANATOMY["crest_y"], 3.0)), Vector((0, 0, -1)))
        t = ellipsoid(f"Kato_Tuft{i}", (0.045 * k, 0.05 * k, h * 0.55 * k), 8, 6)
        t.rotation_mode = "QUATERNION"
        t.rotation_quaternion = Quaternion((0, 1, 0), math.radians(tilt)) @ Quaternion((1, 0, 0), math.radians(28))
        t.location = loc + Vector((0, -0.02 * k, h * 0.35 * k))
        apply_all(t)
        tufts.append(t)
    tuft = join(tufts, "Kato_Tuft")
    assign(tuft, mats["soft"])
    parts["tuft"] = tuft

    loc, n = tail_anchor(body)
    tail = uv_sphere("Kato_Tail", 0.07, 12, 8)
    tail.location = loc + n * 0.035
    apply_all(tail)
    assign(tail, mats["soft"])
    parts["tail"] = tail
    return parts


# --------------------------------------------------------------------------- #
# Hats (separate parts, origin at the hat socket, +Z up, facing -Y)
# --------------------------------------------------------------------------- #

def rounded_box(name: str, size, bevel: float, segments: int = 3) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    obj = mesh_object(name, bm)
    bev = obj.modifiers.new("Bevel", "BEVEL")
    bev.width = bevel
    bev.segments = segments
    bev.limit_method = "NONE"
    apply_modifiers(obj)
    shade_smooth(obj)
    return obj


def join(objs, name: str) -> bpy.types.Object:
    activate(objs[0])
    for o in objs[1:]:
        o.select_set(True)
    bpy.ops.object.join()
    out = bpy.context.view_layer.objects.active
    out.name = name
    out.data.name = name
    return out


def stripe_bar(name: str, length: float, height: float, depth: float, n: int, mats, slant: float = 0.06):
    """A clapper bar made of slanted alternating ink and paper blocks."""
    segs = []
    w = length / n
    for i in range(n):
        x0 = -length / 2 - slant / 2 + i * w
        bm = bmesh.new()
        pts = [(x0, 0), (x0 + w, 0), (x0 + w + slant, height), (x0 + slant, height)]
        vs = []
        for y in (-depth / 2, depth / 2):
            for (x, z) in pts:
                vs.append(bm.verts.new((x, y, z)))
        f = [bm.faces.new((vs[0], vs[1], vs[2], vs[3])), bm.faces.new((vs[7], vs[6], vs[5], vs[4]))]
        for k in range(4):
            a, b = k, (k + 1) % 4
            f.append(bm.faces.new((vs[b], vs[a], vs[a + 4], vs[b + 4])))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        o = mesh_object(f"{name}_{i}", bm)
        bev = o.modifiers.new("Bevel", "BEVEL")
        bev.width = 0.008
        bev.segments = 1
        apply_modifiers(o)
        shade_smooth(o)
        assign(o, mats["stripe_ink"] if i % 2 == 0 else mats["stripe_paper"])
        segs.append(o)
    bar = join(segs, name)
    # Trim the slanted overhang at both ends so the bar stays a neat box.
    return bar


def build_hat_clapper(mats) -> bpy.types.Object:
    """A clapperboard worn as a hat: candy slate, striped top bar and a
    hinged striped clapper arm, open 22 degrees (kato.clap snaps it shut)."""
    w, d, h = 0.90, 0.60, 0.30
    slate = rounded_box("Clapper_Slate", (w, d, h), 0.055, 2)
    slate.location = (0, 0, h / 2)
    apply_all(slate)
    assign(slate, mats["hat_main"])
    band = stripe_bar("Clapper_Band", w - 0.10, 0.10, d - 0.02, 6, mats, slant=0.07)
    band.location = (0, 0, h - 0.01)
    apply_all(band)
    arm = stripe_bar("Clapper_Arm", w - 0.06, 0.10, d - 0.06, 6, mats, slant=0.07)
    arm.location = (w / 2 - 0.04, 0, 0)  # hinge at the arm's left end
    apply_all(arm)
    arm.rotation_euler = (0, math.radians(-20), 0)
    arm.location = (-w / 2 + 0.04, 0, h + 0.10)
    apply_all(arm)
    hinge = uv_sphere("Clapper_Hinge", 0.045, 12, 8)
    hinge.scale = (1, (d + 0.04) / 0.09, 1)
    hinge.location = (-w / 2 + 0.04, 0, h + 0.095)
    apply_all(hinge)
    assign(hinge, mats["gold"])
    clapper = join([slate, band, arm, hinge], "Hat_Clapper")
    _seat(clapper, -0.07, 0.6)
    return clapper


def _seat(obj: bpy.types.Object, depth: float, scale: float = 1.0) -> None:
    """Sizes a hat to Kato's head (`scale` about the socket; the hats were drawn
    for the old head-sized body) and sinks it `depth` below the socket
    (negative lifts it): a wide hat sits lower so it does not float above the
    round head, a small one higher so it is not swallowed (seen on device)."""
    obj.scale = (scale, scale, scale)
    obj.location.z -= depth
    apply_all(obj)


def build_hat_cap(mats) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=12, radius=0.36)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -0.01], context="VERTS")
    for v in bm.verts:
        v.co.z *= 0.72
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.025)
    dome = mesh_object("Cap_Dome", bm)
    shade_smooth(dome)
    assign(dome, mats["hat_main"])
    brim = ellipsoid("Cap_Brim", (0.26, 0.24, 0.022), 16, 6)
    brim.location = (0, -0.30, 0.02)
    brim.rotation_euler = (math.radians(-8), 0, 0)
    apply_all(brim)
    assign(brim, mats["hat_accent"])
    button = uv_sphere("Cap_Button", 0.04, 8, 4)
    button.location = (0, 0, 0.26)
    apply_all(button)
    assign(button, mats["hat_accent"])
    cap = join([dome, brim, button], "Hat_Cap")
    _seat(cap, 0.14, 0.95)
    return cap


def build_hat_crown(mats) -> bpy.types.Object:
    bm = bmesh.new()
    n, r_in, r_out, h = 10, 0.27, 0.30, 0.16
    rings = []
    for z, scale in ((0.0, 1.0), (h, 1.04)):
        rings.append([bm.verts.new((math.cos(2 * math.pi * k / (n * 2)) * r_out * scale,
                                     math.sin(2 * math.pi * k / (n * 2)) * r_out * scale,
                                     z + (0.10 if (k % 2 == 0 and z > 0) else 0.0))) for k in range(n * 2)])
    for k in range(n * 2):
        a, b = rings[0][k], rings[0][(k + 1) % (n * 2)]
        c, d = rings[1][(k + 1) % (n * 2)], rings[1][k]
        bm.faces.new((a, b, c, d))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=-0.035)
    crown = mesh_object("Crown_Band", bm)
    bev = crown.modifiers.new("Bevel", "BEVEL")
    bev.width = 0.01
    bev.segments = 1
    apply_modifiers(crown)
    shade_smooth(crown)
    assign(crown, mats["gold"])
    gems = []
    for k in range(n):
        a = 2 * math.pi * (k * 2) / (n * 2)
        g = uv_sphere(f"Crown_Gem{k}", 0.034, 6, 4)
        g.location = (math.cos(a) * r_out * 1.04, math.sin(a) * r_out * 1.04, h + 0.10)
        apply_all(g)
        assign(g, mats["gem"] if k % 2 else mats["hat_accent"])
        gems.append(g)
    crown_hat = join([crown] + gems, "Hat_Crown")
    _seat(crown_hat, -0.03, 0.72)
    return crown_hat


def build_hat_bow(mats) -> bpy.types.Object:
    objs = []
    for s in (-1, 1):
        lobe = ellipsoid(f"Bow_Lobe{s}", (0.17, 0.07, 0.11), 12, 8)
        lobe.rotation_euler = (0, math.radians(18 * s), 0)
        lobe.location = (0.15 * s, 0, 0.10)
        apply_all(lobe)
        assign(lobe, mats["hat_main"])
        objs.append(lobe)
        tail = ellipsoid(f"Bow_Tail{s}", (0.05, 0.03, 0.12), 8, 6)
        tail.rotation_euler = (0, math.radians(30 * s), 0)
        tail.location = (0.07 * s, 0.01, 0.0)
        apply_all(tail)
        assign(tail, mats["hat_main"])
        objs.append(tail)
    knot = ellipsoid("Bow_Knot", (0.065, 0.075, 0.07), 10, 6)
    knot.location = (0, 0, 0.10)
    apply_all(knot)
    assign(knot, mats["hat_accent"])
    objs.append(knot)
    bow = join(objs, "Hat_Bow")
    _seat(bow, -0.02, 0.7)
    return bow


HATS = {
    # part_id: (builder, default colour, accent, display name)
    "hat_clapper": (build_hat_clapper, PALETTE["violet"], PALETTE["gold"], "Clapper"),
    "hat_cap": (build_hat_cap, PALETTE["teal"], PALETTE["paper"], "Cap"),
    "hat_crown": (build_hat_crown, PALETTE["gold"], PALETTE["coral"], "Crown"),
    "hat_bow": (build_hat_bow, PALETTE["lavender"], PALETTE["violet"], "Bow"),
}


def make_materials(ao_image=None) -> dict:
    return {
        "plush": material("kato_plush", PALETTE["coral"], 0.8, sheen=1.0, sheen_tint="#FFE1D8"),
        "soft": material("kato_plush_soft", PALETTE["coral"], 0.8, sheen=1.0, sheen_tint="#FFE1D8"),
        "belly": material("kato_felt", PALETTE["belly"], 0.85, sheen=1.0, sheen_tint="#FFFFFF"),
        "thread": material("kato_thread", PALETTE["thread"], 0.6),
        "eye": material("kato_eye", "#FFFFFF", 0.08, coat=1.0, coat_rough=0.02, image=eye_texture()),
        "brow": material("kato_accent", PALETTE["violet"], 0.45, coat=0.5),
        "blush": material("kato_blush", PALETTE["blush"], 0.9, sheen=0.6, sheen_tint="#FFFFFF"),
        "inner_ear": material("kato_inner_ear", PALETTE["inner_ear"], 0.85, sheen=0.8, sheen_tint="#FFFFFF"),
        "mouth": material("kato_mouth", PALETTE["mouth"], 0.35, coat=0.6),
    }


def hat_materials(main: str, accent: str) -> dict:
    return {
        "hat_main": material("hat_candy", main, 0.32, coat=1.0, coat_rough=0.04),
        "hat_accent": material("hat_candy_accent", accent, 0.3, coat=1.0, coat_rough=0.04),
        "stripe_ink": material("hat_stripe_ink", PALETTE["ink"], 0.28, coat=1.0),
        "stripe_paper": material("hat_stripe_paper", PALETTE["paper"], 0.3, coat=1.0),
        "gold": material("hat_gold", PALETTE["gold"], 0.25, metal=1.0, coat=0.6),
        "gem": material("hat_gem", PALETTE["violet"], 0.08, coat=1.0, coat_rough=0.01),
    }


# --------------------------------------------------------------------------- #
# Preview render (Cycles, CPU) used while developing and for thumbnails
# --------------------------------------------------------------------------- #

def setup_render(res: int, samples: int, transparent: bool) -> None:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.cycles.seed = 1
    scene.render.resolution_x = res
    scene.render.resolution_y = res
    scene.render.film_transparent = transparent
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA" if transparent else "RGB"


def light_rig(target: Vector, scale: float, warm: bool = True, world_strength: float = 0.35,
              world_colour: str = "#2A2450") -> list:
    """KAT-004 rig: warm soft key, cool fill, rim in the mode colour."""
    made = []

    def area(name, loc, energy, colour, size):
        ld = bpy.data.lights.new(name, "AREA")
        ld.energy = energy * scale * scale
        ld.color = hex_rgba(colour)[:3]
        ld.size = size * scale
        o = link(bpy.data.objects.new(name, ld))
        o.location = target + Vector(loc) * scale
        d = (target - o.location).normalized()
        o.rotation_mode = "QUATERNION"
        o.rotation_quaternion = d.to_track_quat("-Z", "Y")
        made.append(o)

    area("Key", (-1.6, -2.2, 2.2), 260, "#FFD9B0" if warm else "#FFFFFF", 1.6)
    area("Fill", (2.4, -1.4, 0.6), 70, "#B9C4FF", 2.5)
    area("Rim", (1.2, 2.4, 1.6), 220, "#9D7BFF", 1.0)
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = hex_rgba(world_colour)
    bg.inputs["Strength"].default_value = world_strength
    bpy.context.scene.world = world
    return made


def camera_at(target: Vector, distance: float, height: float, lens: float = 50) -> bpy.types.Object:
    cd = bpy.data.cameras.new("Cam")
    cd.lens = lens
    cam = link(bpy.data.objects.new("Cam", cd))
    cam.location = target + Vector((distance * 0.35, -distance, height))
    cam.rotation_mode = "QUATERNION"
    cam.rotation_quaternion = (target - cam.location).normalized().to_track_quat("-Z", "Y")
    bpy.context.scene.camera = cam
    return cam


def floor_disc(colour: str) -> bpy.types.Object:
    f = uv_sphere("Floor", 1.0, 48, 16)
    f.scale = (2.4, 2.4, 0.08)
    f.location = (0, 0, -0.08)
    apply_all(f)
    assign(f, material("floor", colour, 0.6))
    return f


def render(path: Path, res: int = 768, samples: int = 64, transparent: bool = False) -> None:
    setup_render(res, samples, transparent)
    bpy.context.scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


# --------------------------------------------------------------------------- #
# Rig: one shared armature (21 bones; budget 64) with a hat socket
# --------------------------------------------------------------------------- #

BODY_DEFORM = ["body", "chest", "head"] + [f"{b}.{s}" for s in ("L", "R")
                                          for b in ("arm", "forearm", "leg", "shin", "foot")]


def build_rig(k: dict) -> bpy.types.Object:
    body = k["body"]
    top, _ = surface_hit(body, Vector((0, 0.02, 4.0)), Vector((0, 0, -1)))
    k["crown"] = top
    arm_data = bpy.data.armatures.new("KatoRig")
    rig = link(bpy.data.objects.new("KatoRig", arm_data))
    activate(rig)
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm_data.edit_bones

    def bone(name, head, tail, parent=None, deform=True, roll=0.0):
        b = eb.new(name)
        b.head = Vector(head)
        b.tail = Vector(tail)
        b.roll = roll
        b.use_deform = deform
        if parent:
            b.parent = eb[parent]
        return b

    A = ANATOMY
    bone("root", (0, 0, 0), (0, 0.3, 0), deform=False)
    # Pelvis and spine; the legs hang from the root so a squash of the body
    # (breathing, landing) never shortens them.
    bone("body", (0, 0, 0.84), (0, 0, 1.10), "root")
    bone("chest", (0, 0, 1.10), (0, 0, 1.36), "body")
    bone("head", (0, 0, 1.40), (0, 0, top.z), "chest")
    # The socket sits a little into the crown so hats seat, with a jaunty tilt.
    sock = top + Vector((0, 0, -0.10))
    tilt = Quaternion((0, 1, 0), math.radians(4)) @ Quaternion((1, 0, 0), math.radians(-3))
    bone("hat_socket", sock, sock + tilt @ Vector((0, 0, 0.3)), "head", deform=False)
    for side, s in (("L", 1), ("R", -1)):
        c, d = k["eye_pos"][side]
        bone(f"eye.{side}", c, c + d * 0.12, "head")
        bone(f"lid.{side}", c, c + d * 0.10 + Vector((0, 0, 0.02)), "head")
        bc = sum((v.co for v in k["face"][f"brow.{side}"].data.vertices), Vector()) / len(k["face"][f"brow.{side}"].data.vertices)
        bone(f"brow.{side}", bc, bc + Vector((0, 0, 0.08)), "head")
        ear = k["extra"][f"ear.{side}"][0]
        ec = sum((v.co for v in ear.data.vertices), Vector()) / len(ear.data.vertices)
        bone(f"ear.{side}", ec - Vector((0.05 * s, 0, 0.06)) * HEAD_SCALE, ec + Vector((0.04 * s, 0, 0.08)) * HEAD_SCALE, "head")
        def m(v):
            return Vector((v.x * s, v.y, v.z))
        bone(f"arm.{side}", m(A["shoulder"]), m(A["elbow"]), "chest")
        bone(f"forearm.{side}", m(A["elbow"]), m(A["wrist"]), f"arm.{side}")
        bone(f"hand.{side}", m(A["wrist"]), m(A["wrist"]) + Vector((0.012 * s, -0.012, -0.15)), f"forearm.{side}")
        bone(f"leg.{side}", m(A["hip"]), m(A["knee"]), "root")
        bone(f"shin.{side}", m(A["knee"]), m(A["ankle"]), f"leg.{side}")
        toe = m(A["foot_centre"]) + Matrix.Rotation(math.radians(-A["foot_yaw"] * s), 3, "Z") @ Vector((0, -0.15, 0))
        bone(f"foot.{side}", m(A["ankle"]), Vector((toe.x, toe.y, 0.04)), f"shin.{side}")
    # Head crest (the three curls): its own bone so it can follow through.
    tv = k["extra"]["tuft"].data.vertices
    tc = sum((v.co for v in tv), Vector()) / len(tv)
    tb = Vector((tc.x, tc.y, min(v.co.z for v in tv)))
    bone("tuft", tb, tb + Vector((0, -0.03, 0.16)), "head")
    tl = sum((v.co for v in k["extra"]["tail"].data.vertices), Vector()) / len(k["extra"]["tail"].data.vertices)
    bone("tail", tl - Vector((0, 0.05, 0)), tl + Vector((0, 0.07, 0.015)), "body")
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def _rigid(obj: bpy.types.Object, rig: bpy.types.Object, bone_name: str) -> None:
    vg = obj.vertex_groups.new(name=bone_name)
    vg.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
    _armature_modifier(obj, rig)


def _armature_modifier(obj, rig) -> None:
    obj.parent = rig
    m = obj.modifiers.new("Armature", "ARMATURE")
    m.object = rig


def _transfer_weights(dst: bpy.types.Object, src: bpy.types.Object, rig) -> None:
    for vg in src.vertex_groups:
        dst.vertex_groups.new(name=vg.name)
    dt = dst.modifiers.new("Weights", "DATA_TRANSFER")
    dt.object = src
    dt.use_vert_data = True
    dt.data_types_verts = {"VGROUP_WEIGHTS"}
    dt.vert_mapping = "POLYINTERP_NEAREST"
    dt.layers_vgroup_select_src = "ALL"
    dt.layers_vgroup_select_dst = "NAME"
    apply_modifiers(dst)
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
    _armature_modifier(dst, rig)


# Heat weights can let the arms reach up the neck, so raising an arm would
# pull the skin under the chin with it (seen on the Say hello wave). Arm
# influence fades out between these heights (metres), above the shoulder.
ARM_WEIGHT_FULL_BELOW = 1.30
ARM_WEIGHT_NONE_ABOVE = 1.42


def _confine_arm_weights(body: bpy.types.Object) -> None:
    arm_groups = {vg.index for vg in body.vertex_groups if vg.name.split(".")[0] in ("arm", "forearm", "hand")}
    span = ARM_WEIGHT_NONE_ABOVE - ARM_WEIGHT_FULL_BELOW
    for v in body.data.vertices:
        u = max(0.0, min(1.0, (ARM_WEIGHT_NONE_ABOVE - v.co.z) / span))
        keep = u * u * (3 - 2 * u)
        if keep >= 1.0:
            continue
        arm = [g for g in v.groups if g.group in arm_groups]
        rest = [g for g in v.groups if g.group not in arm_groups]
        if not arm or not rest:
            continue
        removed = sum(g.weight for g in arm) * (1 - keep)
        for g in arm:
            g.weight *= keep
        others = sum(g.weight for g in rest)
        for g in rest:
            g.weight += removed * g.weight / others
    bpy.ops.object.vertex_group_clean(group_select_mode="ALL", limit=0.0)


def skin(k: dict, rig: bpy.types.Object) -> None:
    body = k["body"]
    arm = rig.data
    # Heat-weight the body to body bones only (face bones stay rigid).
    keep = {b.name: b.use_deform for b in arm.bones}
    for b in arm.bones:
        b.use_deform = b.name in BODY_DEFORM
    activate(body)
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    for b in arm.bones:
        b.use_deform = keep[b.name]
    activate(body)
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
    _confine_arm_weights(body)
    unweighted = [v.index for v in body.data.vertices if not v.groups]
    if unweighted:
        raise RuntimeError(f"{len(unweighted)} body vertices have no weights")

    for side in ("L", "R"):
        _rigid(k["face"][f"eye.{side}"], rig, f"eye.{side}")
        _rigid(k["face"][f"lid.{side}"], rig, f"lid.{side}")
        _rigid(k["face"][f"brow.{side}"], rig, f"brow.{side}")
        for o in k["extra"][f"ear.{side}"]:
            _rigid(o, rig, f"ear.{side}")
        _transfer_weights(k["face"][f"cheek.{side}"], body, rig)
        _rigid(k["hands"][f"hand.{side}"], rig, f"hand.{side}")
    _rigid(k["face"]["nose"], rig, "head")
    _transfer_weights(k["face"]["mouth"], body, rig)
    for o in k["belly"]:
        _transfer_weights(o, body, rig)
    _rigid(k["extra"]["tuft"], rig, "tuft")
    _rigid(k["extra"]["tail"], rig, "tail")


# --------------------------------------------------------------------------- #
# Animation: clips sampled every frame from motion functions, so the squash
# and settle follow the same spring tokens the app uses (spring.bounce).
# --------------------------------------------------------------------------- #

SPRING_BOUNCE = (420.0, 0.55)


def spring_curve(duration: float, x0: float, v0: float, stiffness=SPRING_BOUNCE[0], ratio=SPRING_BOUNCE[1]):
    """Samples x(t) of a unit-mass spring towards 0, matching app Spring.step."""
    out, x, v, t, dt = [], x0, v0, 0.0, 0.001
    omega = math.sqrt(stiffness)
    for f in range(int(round(duration * FPS)) + 1):
        target_t = f / FPS
        while t < target_t - 1e-9:
            a = -stiffness * x - 2 * ratio * omega * v
            v += a * dt
            x += v * dt
            t += dt
        out.append(x)
    return out


class Poser:
    """Sets pose bones from armature-space rotations and offsets."""

    def __init__(self, rig: bpy.types.Object):
        self.rig = rig
        for pb in rig.pose.bones:
            pb.rotation_mode = "QUATERNION"

    def reset(self) -> None:
        for pb in self.rig.pose.bones:
            pb.rotation_quaternion = Quaternion()
            pb.location = Vector()
            pb.scale = Vector((1, 1, 1))

    def rot(self, name: str, axis, degrees: float) -> None:
        pb = self.rig.pose.bones[name]
        m = pb.bone.matrix_local.to_quaternion()
        q = Quaternion(Vector(axis), math.radians(degrees))
        pb.rotation_quaternion = (m.inverted() @ q @ m) @ pb.rotation_quaternion

    def move(self, name: str, offset) -> None:
        pb = self.rig.pose.bones[name]
        m = pb.bone.matrix_local.to_3x3()
        pb.location = m.inverted() @ Vector(offset)

    def squash(self, name: str, along: float) -> None:
        """Volume-preserving squash and stretch along the bone."""
        side = 1.0 / math.sqrt(max(0.2, along))
        self.rig.pose.bones[name].scale = Vector((side, along, side))

    def key(self, frame: int, names) -> None:
        for n in names:
            pb = self.rig.pose.bones[n]
            pb.keyframe_insert("rotation_quaternion", frame=frame, group=n)
            pb.keyframe_insert("location", frame=frame, group=n)
            pb.keyframe_insert("scale", frame=frame, group=n)


ANIMATED = ["root", "body", "chest", "head", "arm.L", "forearm.L", "hand.L", "arm.R", "forearm.R", "hand.R",
            "leg.L", "shin.L", "foot.L", "leg.R", "shin.R", "foot.R", "ear.L", "ear.R", "tail",
            "brow.L", "brow.R", "tuft"]


def _arms(p: Poser, raise_deg: float, sway: float = 0.0, elbow: float = 0.0) -> None:
    """Both arms out to the sides (positive raises); `elbow` bends the
    forearms on up from there, as a person lifts their hands."""
    for side, s in (("L", 1), ("R", -1)):
        p.rot(f"arm.{side}", (0, 1, 0), -s * (raise_deg + sway * s))
        if elbow:
            p.rot(f"forearm.{side}", (0, 1, 0), -s * elbow)


def _action(rig, name: str, seconds: float, pose_fn, loop: bool = False) -> bpy.types.Action:
    act = bpy.data.actions.new(name)
    rig.animation_data_create()
    rig.animation_data.action = act
    p = Poser(rig)
    frames = int(round(seconds * FPS))
    for f in range(frames + 1):
        t = (f % frames) / FPS if loop else f / FPS
        p.reset()
        pose_fn(p, t, f)
        p.key(f, ANIMATED)
    act.use_fake_user = True
    track = rig.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 0, act)
    rig.animation_data.action = None
    return act


# --- Say hello wave tracks -------------------------------------------------- #
# Each channel is a monotone cubic (PCHIP) through hand-set keys, so motion is
# eased between keys and overshoots only where a key asks for it. Secondary
# motion (ears, crest) is a damped spring chasing a delayed copy of the head,
# sampled at 1 ms, so it lags, overshoots and settles like a soft appendage.

WAVE_SECONDS = 1.5
WAVE_QUIET_SECONDS = 1.3
# The wave itself: three beats, wrist leading, forearm 70 ms behind.
WAVE_START, WAVE_PERIOD, WAVE_BEATS = 0.38, 0.27, 3
FOREARM_LAG = 0.07


def pchip(keys, t: float) -> float:
    """Monotone cubic interpolation through (time, value) keys; flat ends."""
    if t <= keys[0][0]:
        return keys[0][1]
    if t >= keys[-1][0]:
        return keys[-1][1]
    xs = [k[0] for k in keys]
    ys = [k[1] for k in keys]
    n = len(keys)
    h = [xs[i + 1] - xs[i] for i in range(n - 1)]
    d = [(ys[i + 1] - ys[i]) / h[i] for i in range(n - 1)]
    m = [0.0] * n
    for i in range(1, n - 1):
        if d[i - 1] * d[i] > 0:
            w1, w2 = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
            m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])
    i = max(j for j in range(n - 1) if xs[j] <= t)
    u = (t - xs[i]) / h[i]
    h00, h10 = 2 * u ** 3 - 3 * u ** 2 + 1, u ** 3 - 2 * u ** 2 + u
    h01, h11 = -2 * u ** 3 + 3 * u ** 2, u ** 3 - u ** 2
    return h00 * ys[i] + h10 * h[i] * m[i] + h01 * ys[i + 1] + h11 * h[i] * m[i + 1]


def smooth_window(t: float, a: float, b: float, c: float, d: float) -> float:
    """0 before a, eased up to 1 by b, held, eased down to 0 between c and d."""
    def ease(u):
        u = max(0.0, min(1.0, u))
        return u * u * (3 - 2 * u)
    return ease((t - a) / (b - a)) * (1 - ease((t - c) / (d - c)))


def lagged_spring(signal, delay: float, stiffness: float, ratio: float):
    """Per-frame output of a spring chasing `signal` (per-frame list) delayed."""
    out, x, v, t, dt = [], signal[0], 0.0, 0.0, 0.001
    omega = math.sqrt(stiffness)
    n = len(signal)

    def at(time):
        fr = max(0.0, min(n - 1.0, (time - delay) * FPS))
        i = int(fr)
        j = min(n - 1, i + 1)
        return signal[i] + (signal[j] - signal[i]) * (fr - i)

    for f in range(n):
        while t < f / FPS - 1e-9:
            a = stiffness * (at(t) - x) - 2 * ratio * omega * v
            v += a * dt
            x += v * dt
            t += dt
        out.append(x)
    return out


def _wave_tracks(seconds: float) -> dict:
    frames = int(round(seconds * FPS)) + 1
    times = [f / FPS for f in range(frames)]
    keys = {
        # Tiny squat (4.5%), straight lift with a 3% stretch, soft settle.
        "stretch": [(0, 1.0), (0.12, 0.955), (0.30, 1.03), (0.46, 1.012), (1.18, 1.012),
                    (1.34, 0.988), (1.5, 1.0)],
        "body_roll": [(0, 0), (0.12, 0), (0.40, -1.8), (1.18, -1.8), (1.42, 0.3), (1.5, 0)],
        "chest_roll": [(0, 0), (0.30, -1.5), (1.18, -1.5), (1.42, 0), (1.5, 0)],
        "chest_pitch": [(0, 0), (0.12, 2.5), (0.32, -3.0), (1.18, -2.0), (1.40, 0.6), (1.5, 0)],
        # Head tilts a little towards the waving hand and lifts.
        "head_roll": [(0, 0), (0.12, -0.8), (0.42, 4.0), (0.56, 3.2), (1.16, 3.5), (1.40, -0.6), (1.5, 0)],
        "head_pitch": [(0, 0), (0.12, 3.0), (0.34, -5.5), (0.52, -3.5), (1.16, -3.5), (1.40, 0.8), (1.5, 0)],
        # Upper arm: dips in anticipation, swings out to shoulder height with
        # a slight overshoot, settles back.
        "arm_raise": [(0, 0), (0.12, -5), (0.26, 40), (0.38, 80), (0.48, 71), (0.56, 74), (1.14, 74),
                      (1.28, 38), (1.40, -3), (1.5, 0)],
        # Elbow: the forearm comes up to stand beside the head.
        "elbow": [(0, 0), (0.12, 2), (0.26, 38), (0.40, 92), (0.50, 82), (1.14, 82), (1.28, 40),
                  (1.40, 0), (1.5, 0)],
        # The whole arm comes a little forward of the shoulder line.
        "arm_forward": [(0, 0), (0.12, 0), (0.36, 14), (1.14, 14), (1.40, 0), (1.5, 0)],
        # The palm turns to face the viewer (a twist at the wrist).
        "palm": [(0, 0), (0.22, 0), (0.42, -82), (1.14, -82), (1.32, 0), (1.5, 0)],
        "arm_l": [(0, 0), (0.12, -4), (0.36, 11), (1.16, 9), (1.40, -1.5), (1.5, 0)],
        "brow": [(0, 0), (0.14, 0), (0.34, 0.03), (1.10, 0.025), (1.36, 0), (1.5, 0)],
        # Ears prick up and in a little (out would lift them off the head).
        "ear_perk": [(0, 0), (0.14, 0), (0.34, -4), (0.60, -3), (1.20, -3), (1.44, 0), (1.5, 0)],
    }
    tr = {k: [pchip(v, t) for t in times] for k, v in keys.items()}
    env = [smooth_window(t, WAVE_START, WAVE_START + 0.10,
                         WAVE_START + WAVE_PERIOD * WAVE_BEATS - 0.12, WAVE_START + WAVE_PERIOD * WAVE_BEATS)
           for t in times]

    def beat(t):
        return math.sin(2 * math.pi * (t - WAVE_START) / WAVE_PERIOD)

    # Wrist leads (sweeps outward first, biased away from the head); the
    # forearm follows a beat-fraction behind with less swing.
    tr["wrist"] = [-18 * env[f] * beat(t) for f, t in enumerate(times)]
    lag_env = [smooth_window(t, WAVE_START + FOREARM_LAG, WAVE_START + FOREARM_LAG + 0.10,
                             WAVE_START + WAVE_PERIOD * WAVE_BEATS - 0.12 + FOREARM_LAG,
                             WAVE_START + WAVE_PERIOD * WAVE_BEATS + FOREARM_LAG) for t in times]
    tr["forearm"] = [lag_env[f] * (-13 * beat(t - FOREARM_LAG)) for f, t in enumerate(times)]
    # The head bobs gently with the beats, a little behind the hand.
    tr["head_roll"] = [v + 0.9 * env[f] * beat(times[f] - 0.09) for f, v in enumerate(tr["head_roll"])]
    tr["body_roll"] = [v - 0.8 * env[f] * beat(times[f] - 0.12) for f, v in enumerate(tr["body_roll"])]
    # Ears and crest are children of the head: their local angle is the gap
    # between where a soft spring has got to and where the head already is.
    head_roll, head_pitch = tr["head_roll"], tr["head_pitch"]
    ear_follow = lagged_spring(head_roll, 0.05, 240.0, 0.42)
    tr["ear_lag"] = [1.1 * (a - b) for a, b in zip(ear_follow, head_roll)]
    tuft_r = lagged_spring(head_roll, 0.07, 200.0, 0.38)
    tuft_p = lagged_spring(head_pitch, 0.07, 200.0, 0.38)
    tr["tuft_roll"] = [1.5 * (a - b) for a, b in zip(tuft_r, head_roll)]
    tr["tuft_pitch"] = [1.5 * (a - b) for a, b in zip(tuft_p, head_pitch)]
    # The springs are still ringing softly at the end: fade them out over the
    # last 0.2 s so the clip lands exactly on the rest pose.
    for k in ("ear_lag", "tuft_roll", "tuft_pitch"):
        tr[k] = [v * (1 - smooth_window(t, 1.28, 1.48, 9, 10)) for v, t in zip(tr[k], times)]
    tail_env = [smooth_window(t, 0.25, 0.45, 1.10, 1.42) for t in times]
    tr["tail"] = [18 * tail_env[f] * math.sin(2 * math.pi * (t - 0.25) / 0.32) for f, t in enumerate(times)]
    # Ends exactly in the rest pose so the blend back to idle is seamless.
    for v in tr.values():
        assert abs(v[-1] - (1.0 if v is tr["stretch"] else 0.0)) < 1e-3
    return tr


def _wave_quiet_tracks(seconds: float) -> dict:
    frames = int(round(seconds * FPS)) + 1
    times = [f / FPS for f in range(frames)]
    keys = {
        "arm_raise": [(0, 0), (0.40, 70), (0.98, 70), (1.3, 0)],
        "elbow": [(0, 0), (0.40, 78), (0.98, 78), (1.3, 0)],
        "arm_forward": [(0, 0), (0.40, 12), (0.98, 12), (1.3, 0)],
        "palm": [(0, 0), (0.40, -75), (0.98, -75), (1.3, 0)],
    }
    tr = {k: [pchip(v, t) for t in times] for k, v in keys.items()}
    env = [smooth_window(t, 0.36, 0.46, 0.86, 0.96) for t in times]
    tr["wrist"] = [-12 * env[f] * math.sin(2 * math.pi * (t - 0.36) / 0.30) for f, t in enumerate(times)]
    return tr


def build_animations(rig) -> list[str]:
    # kato.idle: breathes, shifts his weight from hip to hip (the chest and
    # head counter it, as people stand), arms sway, ears drift, tail wags.
    def idle(p: Poser, t: float, f: int) -> None:
        w = 2 * math.pi * t / 3.0
        p.squash("body", 1.0 + 0.015 * math.sin(w * 2))
        shift = math.sin(w)
        p.rot("body", (0, 1, 0), 1.6 * shift)
        p.rot("chest", (0, 1, 0), -2.2 * shift)
        p.rot("head", (0, 1, 0), 2.0 * math.sin(w + 0.9) + 0.6 * shift)
        p.rot("head", (1, 0, 0), 1.5 * math.sin(w * 2 + 0.3))
        _arms(p, 1.5 * math.sin(w + 0.4), 0.0)
        for side, s in (("L", 1), ("R", -1)):
            p.rot(f"forearm.{side}", (1, 0, 0), -3.0 - 2.0 * math.sin(w + 0.4 + s))
        for side, s in (("L", 1), ("R", -1)):
            p.rot(f"ear.{side}", (0, 1, 0), -s * 4.0 * math.sin(w + 1.6))
        p.rot("tail", (0, 0, 1), 14.0 * math.sin(w * 2))

    # kato.react: anticipation squash 90 ms, 0.6 s jump with stretch and arms
    # up, landing squash that settles on spring.bounce (KAT-004).
    land_curve = spring_curve(0.45, 0.0, -2.6)
    jump_h = 0.55

    def react(p: Poser, t: float, f: int) -> None:
        if t < 0.09:
            u = t / 0.09
            p.squash("body", 1.0 - 0.16 * math.sin(u * math.pi / 2))
            _arms(p, -6 * u)
        elif t < 0.69:
            u = (t - 0.09) / 0.6
            p.move("root", (0, 0, 4 * jump_h * u * (1 - u)))
            stretch = 1.0 + 0.13 * math.sin(min(1.0, u * 2.2) * math.pi) - 0.04 * max(0.0, u - 0.7) / 0.3
            p.squash("body", stretch)
            up = math.sin(min(1.0, u * 1.6) * math.pi / 2)
            _arms(p, 75 * up * (1 - 0.35 * max(0.0, u - 0.6) / 0.4), elbow=55 * up * (1 - max(0.0, u - 0.6) / 0.4))
            for side, s in (("L", 1), ("R", -1)):
                p.rot(f"ear.{side}", (0, 1, 0), s * 14 * math.sin(u * math.pi))
            p.rot("head", (1, 0, 0), -6 * math.sin(u * math.pi))
            for side in ("L", "R"):
                p.move(f"brow.{side}", (0, 0, 0.03 * math.sin(u * math.pi)))
        else:
            i = min(len(land_curve) - 1, int(round((t - 0.69) * FPS)))
            x = land_curve[i]
            p.squash("body", 1.0 + x * 0.8)
            fall = max(0.0, 1 - (t - 0.69) / 0.3)
            _arms(p, 49 * fall + 10 * x, elbow=22 * fall)

    # kato.land: the landing squash alone (dropped on stage, or a hat lands).
    def land(p: Poser, t: float, f: int) -> None:
        i = min(len(land_curve) - 1, f)
        x = land_curve[i]
        p.squash("body", 1.0 + x * 0.6)
        _arms(p, 8 * x)

    # kato.wave (Say hello), 1.5 s, layered: a tiny anticipation squat, a
    # straight lift (no hop: the feet never leave the floor), the right arm
    # rising with a slight overshoot into a relaxed three-beat wave (wrist
    # leading, forearm following), head tilt and lifted brows, ears and crest
    # following the head on a lagged spring, then a soft settle to idle pose.
    wave_tracks = _wave_tracks(WAVE_SECONDS)

    def wave(p: Poser, t: float, f: int) -> None:
        c = {k: v[f] for k, v in wave_tracks.items()}
        p.squash("body", c["stretch"])
        p.rot("body", (0, 1, 0), c["body_roll"])
        p.rot("chest", (0, 1, 0), c["chest_roll"])
        p.rot("chest", (1, 0, 0), c["chest_pitch"])
        p.rot("head", (0, 1, 0), c["head_roll"])
        p.rot("head", (1, 0, 0), c["head_pitch"])
        p.rot("arm.R", (0, 1, 0), c["arm_raise"])
        p.rot("arm.R", (1, 0, 0), c["arm_forward"])
        p.rot("forearm.R", (0, 1, 0), c["elbow"] + c["forearm"])
        p.rot("hand.R", (0, 0, 1), c["palm"])       # twist first (in the rest frame)
        p.rot("hand.R", (0, 1, 0), c["wrist"])
        p.rot("arm.L", (0, 1, 0), -c["arm_l"])
        p.rot("forearm.L", (1, 0, 0), -0.6 * c["arm_l"])
        for side, s in (("L", 1), ("R", -1)):
            p.rot(f"ear.{side}", (0, 1, 0), c["ear_lag"] + s * c["ear_perk"])
            p.move(f"brow.{side}", (0, 0, c["brow"]))
        p.rot("tuft", (0, 1, 0), c["tuft_roll"])
        p.rot("tuft", (1, 0, 0), c["tuft_pitch"])
        p.rot("tail", (0, 0, 1), c["tail"])

    # kato.wave quiet twin (reduced motion), 1.3 s: no squat, no bounce, no
    # overshoot; a gentle raise, two small waves and an eased lower.
    quiet = _wave_quiet_tracks(WAVE_QUIET_SECONDS)

    def wave_quiet(p: Poser, t: float, f: int) -> None:
        p.rot("arm.R", (0, 1, 0), quiet["arm_raise"][f])
        p.rot("arm.R", (1, 0, 0), quiet["arm_forward"][f])
        p.rot("forearm.R", (0, 1, 0), quiet["elbow"][f])
        p.rot("hand.R", (0, 0, 1), quiet["palm"][f])
        p.rot("hand.R", (0, 1, 0), quiet["wrist"][f])

    names = []
    for name, secs, fn, loop in (("idle", 3.0, idle, True), ("react", 1.14, react, False),
                                 ("land", 0.45, land, False), ("wave", WAVE_SECONDS, wave, False),
                                 ("wave_quiet", WAVE_QUIET_SECONDS, wave_quiet, False)):
        _action(rig, name, secs, fn, loop)
        names.append(name)
    return names


# --------------------------------------------------------------------------- #
# Baked ambient occlusion (Cycles) for the plush body
# --------------------------------------------------------------------------- #

def gltf_occlusion_group() -> bpy.types.NodeTree:
    ng = bpy.data.node_groups.get("glTF Material Output")
    if ng is None:
        ng = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        ng.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    return ng


def bake_ao(k: dict, size: int, samples: int) -> bpy.types.Image:
    body = k["body"]
    activate(body)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.01)
    bpy.ops.object.mode_set(mode="OBJECT")
    img = bpy.data.images.new("Kato_AO", size, size, alpha=False)
    mat = k["mats"]["plush"]
    nt = mat.node_tree
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.nodes.active = tex
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.seed = 3
    scene.render.bake.margin = 8
    world = bpy.data.worlds.new("BakeWorld")
    scene.world = world
    bpy.ops.object.bake(type="AO")
    img.colorspace_settings.name = "Non-Color"
    img.pack()
    # Wire it as the glTF occlusion map (exported as occlusionTexture).
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(tex.outputs["Color"], sep.inputs["Color"])
    grp = nt.nodes.new("ShaderNodeGroup")
    grp.node_tree = gltf_occlusion_group()
    nt.links.new(sep.outputs["Red"], grp.inputs["Occlusion"])
    return img


# --------------------------------------------------------------------------- #
# Export and reports
# --------------------------------------------------------------------------- #

def export_glb(path: Path, objects, animations: bool) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for o in objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(path),
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=False,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_skins=True,
        export_def_bones=False,
        export_animations=animations,
        export_animation_mode="ACTIONS",
        export_force_sampling=True,
        export_frame_step=1,
        export_optimize_animation_size=False,
        export_reset_pose_bones=True,
        export_extras=False,
        export_copyright="KaToonT (MIT)",
    )


def kato_objects(k: dict) -> list:
    objs = [k["body"]] + list(k["face"].values()) + list(k["belly"]) + list(k["hands"].values())
    for key, v in k["extra"].items():
        objs.extend(v if isinstance(v, list) else [v])
    return objs


def hide_all_but(keep) -> None:
    keep = set(keep)
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            o.hide_render = o not in keep


def render_thumbnail(obj, path: Path, res: int = 256, context=(), yaw: float = 0.0,
                     min_radius: float = 0.0, height: float = 1.3) -> None:
    """KAT-004: asset icons are real renders under the standard thumbnail rig.
    `obj` is one object or a list (a pair of ears, a pair of shoes). Worn
    parts are shown on Kato (`context`), framed on the part, from `yaw`
    degrees round (180 = from behind)."""
    objs = obj if isinstance(obj, (list, tuple)) else [obj]
    pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    centre = (lo + hi) / 2
    radius = max(min_radius, (hi - lo).length / 2)
    # A brighter studio world so metals (the crown) read on the dark tray.
    made = light_rig(centre, max(0.6, radius), world_strength=0.9, world_colour="#FFF1DC")
    cam = camera_at(centre, radius * 3.4, radius * height, lens=50)
    if yaw:
        turn = Matrix.Rotation(math.radians(yaw), 3, "Z")
        for o in made + [cam]:
            o.location = centre + turn @ (o.location - centre)
            o.rotation_quaternion = turn.to_quaternion() @ o.rotation_quaternion
    hide_all_but(objs + list(context))
    render(path, res, 48, transparent=True)
    for o in made + [cam]:
        bpy.data.objects.remove(o)


def build_all(out: Path, hero: bool, ao_size: int, ao_samples: int) -> dict:
    reset_scene()
    k = build_kato()
    rig = build_rig(k)
    skin(k, rig)
    clips = build_animations(rig)
    bake_ao(k, ao_size, ao_samples)
    objs = kato_objects(k)
    kato_tris = sum(tri_count(o) for o in objs)
    kato_path = out / "characters/kato/kato.glb"
    export_glb(kato_path, objs + [rig], animations=True)

    manifest = {
        "schemaVersion": 1,
        "generator": "assets/pipeline/kato/build_kato.py",
        "blender": bpy.app.version_string,
        "status": "proposal: Kato awaits Sponsor approval (KAT-004 open decision)",
        "budgets": BUDGET,
        "character": {
            "id": "kato",
            "name": "Kato",
            "file": "res://assets/characters/kato/kato.glb",
            "triangles": kato_tris,
            "bones": len(rig.data.bones),
            "animations": clips,
            "sockets": {"hat": "hat_socket"},
            "plush_materials": ["kato_plush", "kato_plush_soft"],
        },
        "slots": {
            "body": {"required": True, "parts": [{"id": "kato_bean", "name": "Kato", "default_colour": PALETTE["coral"]}]},
            "hat": {"required": False, "attach": "socket", "socket": "hat_socket", "parts": []},
        },
        "colours": ["#FF6B5A", "#6540C9", "#9D7BFF", "#2DD4BF", "#FFB020", "#FF8EC6", "#7BD88F", "#5BB8FF"],
    }

    # Hats: built at the origin, exported one GLB each, plus a thumbnail.
    hats_meta = []
    for part_id, (builder, main_col, accent, label) in HATS.items():
        hat = builder(hat_materials(main_col, accent))
        hat.name = part_id
        tris = tri_count(hat)
        export_glb(out / f"characters/parts/{part_id}.glb", [hat], animations=False)
        render_thumbnail(hat, out / f"characters/thumbs/{part_id}.png")
        manifest["slots"]["hat"]["parts"].append({
            "id": part_id, "name": label, "default_colour": main_col,
            "file": f"res://assets/characters/parts/{part_id}.glb",
            "thumbnail": f"res://assets/characters/thumbs/{part_id}.png",
            "triangles": tris,
        })
        hats_meta.append((part_id, hat, tris))
        hat.hide_render = True

    wear_meta = build_wearables(out, k, rig, manifest)

    # Budget checks fail the build, never just warn.
    errors = []
    if kato_tris > BUDGET["kato_triangles"]:
        errors.append(f"Kato has {kato_tris} triangles (budget {BUDGET['kato_triangles']})")
    if len(rig.data.bones) > BUDGET["bones"]:
        errors.append(f"rig has {len(rig.data.bones)} bones (budget {BUDGET['bones']})")
    for part_id, _, tris in hats_meta:
        if tris > BUDGET["hat_triangles"]:
            errors.append(f"{part_id} has {tris} triangles (budget {BUDGET['hat_triangles']})")
        if kato_tris + tris > BUDGET["worn_triangles"]:
            errors.append(f"Kato wearing {part_id} has {kato_tris + tris} triangles")
    hat_max = max(t for _, _, t in hats_meta)
    worst = kato_tris + max(0, hat_max)
    for slot, spec in manifest["slots"].items():
        if slot in ("body", "hat"):
            continue
        heaviest = max((p.get("triangles", 0) for p in spec["parts"]), default=0)
        worst += max(0, heaviest - spec.get("replaced_triangles", 0))
    if worst > BUDGET["worn_triangles"]:
        errors.append(f"Kato in the heaviest outfit has {worst} triangles (budget {BUDGET['worn_triangles']})")
    for slot, part_id, _, tris in wear_meta:
        if tris > BUDGET["slot_triangles"][slot]:
            errors.append(f"{part_id} has {tris} triangles (slot {slot} allows {BUDGET['slot_triangles'][slot]})")
    for part_id, _, tris in hats_meta:
        if tris > BUDGET["slot_triangles"]["hat"]:
            errors.append(f"{part_id} has {tris} triangles (slot hat allows {BUDGET['slot_triangles']['hat']})")
    print("worst-case outfit:", worst, "triangles")
    for o in objs + [o for m in wear_meta for o in m[2]]:
        for v in o.data.vertices:
            if len([g for g in v.groups if g.weight > 0.0]) > BUDGET["influences"]:
                errors.append(f"{o.name} has a vertex with more than 4 influences")
                break
    if errors:
        raise SystemExit("BUDGET FAILURE:\n  " + "\n  ".join(errors))

    (out / "characters/manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")

    if hero:
        hat = hats_meta[0][1]
        hat.hide_render = False
        sock = rig.data.bones["hat_socket"]
        hat.matrix_world = rig.matrix_world @ sock.matrix_local @ Matrix.Rotation(math.radians(-90), 4, "X")
        hide_all_but(objs + [hat])
        floor = floor_disc("#2E2758")
        floor.hide_render = False
        light_rig(Vector((0, 0, 1.2)), 1.2)
        camera_at(Vector((0, 0, 1.25)), 6.4, 1.1, lens=50)
        render(out.parent.parent / "docs/media/kato_hero.png", 1024, 128)
    return manifest


def build_wearables(out: Path, k: dict, rig, manifest: dict) -> list:
    """PR-12b parts (wearables.py): one GLB each, skinned to a copy of the
    shared rig, a thumbnail, and a manifest slot. Built in the rest pose."""
    import wearables as W
    rig.data.pose_position = "REST"
    bpy.context.view_layer.update()
    meta = []
    named = {o.name: o for o in kato_objects(k)}
    for slot, spec in W.SLOTS.items():
        entry = {"required": False, "attach": "skinned", "bone": spec["bone"], "parts": []}
        replaces = spec.get("replaces", [])
        if replaces:
            entry["replaces"] = replaces
            entry["replaced_triangles"] = sum(tri_count(named[n]) for n in replaces)
        if "builtin" in spec:
            bid, bname = spec["builtin"]
            entry["default"] = bid
            body_rest = [o for o in kato_objects(k)]
            render_thumbnail([named[n] for n in replaces], out / f"characters/thumbs/{bid}.png",
                             context=body_rest, **W.THUMB_VIEW[slot])
            entry["parts"].append({"id": bid, "name": bname, "default_colour": PALETTE["coral"], "builtin": True,
                                   "recolour": "body", "thumbnail": f"res://assets/characters/thumbs/{bid}.png"})
        for part_id, (_b, main_col, _accent, label, recolour) in spec["parts"].items():
            objs, _mats = W.build_part(slot, part_id, k, rig)
            tris = sum(tri_count(o) for o in objs)
            export_glb(out / f"characters/parts/{part_id}.glb", objs + [rig], animations=False)
            # Shown on Kato (his own part for the slot hidden), so a pair of
            # ears or shoes reads as worn, not as loose pieces.
            context = [o for o in kato_objects(k) if o.name not in replaces]
            render_thumbnail(objs, out / f"characters/thumbs/{part_id}.png", context=context, **W.THUMB_VIEW[slot])
            entry["parts"].append({
                "id": part_id, "name": label, "default_colour": main_col, "recolour": recolour,
                "file": f"res://assets/characters/parts/{part_id}.glb",
                "thumbnail": f"res://assets/characters/thumbs/{part_id}.png",
                "triangles": tris,
            })
            for o in objs:
                o.hide_render = True
            meta.append((slot, part_id, objs, tris))
        manifest["slots"][slot] = entry
    rig.data.pose_position = "POSE"
    return meta


def build_kato() -> dict:
    mats = make_materials()
    body = build_body()
    assign(body, mats["plush"])
    face, eye_pos = build_face(body, mats)
    belly = build_belly(body, mats)
    extra = build_ears_tuft_tail(body, mats)
    hands = build_hands(mats)
    for o in face.values():
        if o.name.startswith("Kato_Lid"):
            assign(o, mats["soft"])
    return {"body": body, "face": face, "eye_pos": eye_pos, "belly": belly, "extra": extra, "hands": hands,
            "mats": mats}


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=Path, default=None, help="app/assets folder to write into")
    ap.add_argument("--preview", type=Path, default=None)
    ap.add_argument("--hero", action="store_true", help="also render docs/media/kato_hero.png")
    ap.add_argument("--ao-size", type=int, default=1024)
    ap.add_argument("--ao-samples", type=int, default=64)
    args = ap.parse_args(argv)
    random.seed(7)
    if args.out:
        m = build_all(args.out, args.hero, args.ao_size, args.ao_samples)
        print(json.dumps({"kato_triangles": m["character"]["triangles"], "bones": m["character"]["bones"],
                          "hats": {p["id"]: p["triangles"] for p in m["slots"]["hat"]["parts"]}}))
        return 0
    reset_scene()
    k = build_kato()
    if args.preview:
        hat = build_hat_clapper(hat_materials(PALETTE["violet"], PALETTE["gold"]))
        top, _ = surface_hit(k["body"], Vector((0, 0.02, 4.0)), Vector((0, 0, -1)))
        hat.location = top + Vector((0, 0, -0.10))
        hat.rotation_euler = (math.radians(-7), math.radians(9), 0)
        floor_disc("#3A2F6B")
        light_rig(Vector((0, 0, 1.1)), 1.0)
        camera_at(Vector((0, 0, 1.15)), 6.2, 1.2)
        render(args.preview, 640, 48)
        print("tris", sum(tri_count(o) for o in bpy.context.scene.objects if o.type == "MESH" and o.name != "Floor"))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:] if "--" not in sys.argv else sys.argv[sys.argv.index("--") + 1:]))
