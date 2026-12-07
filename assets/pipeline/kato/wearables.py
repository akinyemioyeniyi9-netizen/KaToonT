# SPDX-License-Identifier: MIT
"""Kato's wearable parts for the Character Studio (PR-12b), built from code.

Every part is fitted to Kato's body by ray casts and closest-point tests, so
it follows any change to his shape, and is skinned to the one shared rig
(KatoRig): each part GLB carries a copy of the rig with the same bone names
and rest pose, and the app re-points the part's meshes at Kato's skeleton.
Faces buried inside Kato's body are culled, so no triangle is spent where
nobody can see it.

Slots and how they attach (the manifest records the same):

  ears     replaces Kato's own ears; rigid to ear.L / ear.R; plush follows
           the body colour (kato_plush_soft, kato_inner_ear)
  eyewear  rigid to head; frame takes the part colour (wear_candy)
  neck     weights copied from the body (arms excluded) so it breathes and
           squashes with Kato; main colour wear_knit or wear_candy
  feet     weights copied from the body near each foot; upper wear_candy,
           sole wear_paper
  tail     replaces Kato's own tail; rigid to tail; plush follows the body

Material names are the contract with the app (KatoView): kato_plush_soft,
kato_inner_ear and kato_felt behave exactly as on Kato himself; wear_candy and
wear_knit are tinted with the part's chosen colour; wear_accent, wear_paper,
wear_lens and hat_gold keep the colour in the file.
"""
from __future__ import annotations

import math

import bpy  # noqa: I001
import bmesh
from mathutils import Matrix, Quaternion, Vector

import build_kato as K

UP = Vector((0, 0, 1))
FWD = Vector((0, -1, 0))
BACK = Vector((0, 1, 0))

# Per-slot triangle allowances. The real guarantee is the worst-case outfit
# check in build_kato.py and glb_audit.py: Kato plus the heaviest part of
# every slot, minus the built-in parts a slot hides, stays within 10,000.
SLOT_TRIANGLES = {
    "hat": 850,
    "ears": 600,
    "eyewear": 310,
    "neck": 360,
    "feet": 400,
    "tail": 240,
}


# Thumbnail framing per slot (on Kato): degrees round and the smallest radius.
THUMB_VIEW = {
    "ears": {"yaw": 0.0, "min_radius": 0.42, "height": 0.9},
    "eyewear": {"yaw": 0.0, "min_radius": 0.24},
    "neck": {"yaw": 0.0, "min_radius": 0.30},
    "feet": {"yaw": 20.0, "min_radius": 0.24, "height": 1.1},
    "tail": {"yaw": 95.0, "min_radius": 0.42, "height": 0.4},
}


# --------------------------------------------------------------------------- #
# Materials: names are exact (no .001 suffix), because the app matches them
# --------------------------------------------------------------------------- #

exact_material = K.material  # frees the name first, so GLBs carry it exactly


def wear_materials(main: str, accent: str) -> dict:
    return {
        "candy": exact_material("wear_candy", main, 0.3, coat=1.0, coat_rough=0.04),
        "knit": exact_material("wear_knit", main, 0.85, sheen=1.0, sheen_tint="#FFFFFF"),
        "accent": exact_material("wear_accent", accent, 0.3, coat=1.0, coat_rough=0.04),
        "paper": exact_material("wear_paper", K.PALETTE["paper"], 0.45, coat=0.6, coat_rough=0.12),
        "lens": exact_material("wear_lens", "#1E1838", 0.05, coat=1.0, coat_rough=0.01),
        "gold": exact_material("hat_gold", K.PALETTE["gold"], 0.25, metal=1.0, coat=0.6),
    }


def plush_materials() -> dict:
    """Same names and look as Kato's own plush, so the app treats them alike."""
    return {
        "plush": exact_material("kato_plush_soft", K.PALETTE["coral"], 0.8, sheen=1.0, sheen_tint="#FFE1D8"),
        "inner": exact_material("kato_inner_ear", K.PALETTE["inner_ear"], 0.85, sheen=0.8, sheen_tint="#FFFFFF"),
        "felt": exact_material("kato_felt", K.PALETTE["belly"], 0.85, sheen=1.0, sheen_tint="#FFFFFF"),
    }


# --------------------------------------------------------------------------- #
# Geometry helpers
# --------------------------------------------------------------------------- #

def _bm_to_obj(name: str, bm: bmesh.types.BMesh, mat=None) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    obj = K.mesh_object(name, bm)
    K.shade_smooth(obj)
    if mat is not None:
        K.assign(obj, mat)
    return obj


def frames_along(pts: list[Vector], up_hint: Vector) -> list[tuple[Vector, Vector, Vector]]:
    """Parallel-transport frames (tangent, normal, binormal) along a polyline."""
    out = []
    n_prev = None
    for i, p in enumerate(pts):
        a = pts[max(0, i - 1)]
        b = pts[min(len(pts) - 1, i + 1)]
        t = (b - a).normalized()
        if n_prev is None:
            n = up_hint - t * up_hint.dot(t)
            if n.length < 1e-6:
                n = Vector((1, 0, 0)) - t * t.x
            n.normalize()
        else:
            n = n_prev - t * n_prev.dot(t)
            n.normalize()
        b_ = t.cross(n).normalized()
        out.append((t, n, b_))
        n_prev = n
    return out


def sweep(name: str, pts: list[Vector], radii, sides: int, *, closed: bool = False, up_hint: Vector = UP,
          flatten: float = 1.0, cap_start: bool = False, cap_end: bool = True, tip: float = 0.8,
          mat=None, twist: float = 0.0) -> bpy.types.Object:
    """A tube swept along `pts`. radii: one per point (or a float). The cross
    section is an ellipse: r along the frame normal, r * flatten across it."""
    if isinstance(radii, (int, float)):
        radii = [float(radii)] * len(pts)
    bm = bmesh.new()
    rings = []
    frames = frames_along(pts + ([pts[0]] if closed else []), up_hint)[:len(pts)]
    for i, (p, (t, n, b)) in enumerate(zip(pts, frames)):
        r = radii[i]
        ring = []
        for k in range(sides):
            a = 2 * math.pi * k / sides + twist * i
            off = n * (math.cos(a) * r) + b * (math.sin(a) * r * flatten)
            ring.append(bm.verts.new(p + off))
        rings.append(ring)
    count = len(rings) if closed else len(rings) - 1
    for i in range(count):
        r0, r1 = rings[i], rings[(i + 1) % len(rings)]
        for k in range(sides):
            bm.faces.new((r0[k], r0[(k + 1) % sides], r1[(k + 1) % sides], r1[k]))
    if not closed:
        for idx, sign, on in ((0, -1, cap_start), (len(pts) - 1, 1, cap_end)):
            if not on:
                continue
            t = frames[idx][0]
            pole = bm.verts.new(pts[idx] + t * sign * radii[idx] * tip)
            ring = rings[idx]
            for k in range(sides):
                bm.faces.new((ring[k], ring[(k + 1) % sides], pole))
    return _bm_to_obj(name, bm, mat)


def ellipsoid_bm(radii, segments: int, rings: int) -> bmesh.types.BMesh:
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=rings, radius=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * radii[0], v.co.y * radii[1], v.co.z * radii[2]))
    return bm


def place(obj: bpy.types.Object, rot: Quaternion, loc: Vector) -> bpy.types.Object:
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = rot
    obj.location = loc
    K.apply_all(obj)
    return obj


def basis_rotation(_x: Vector, y: Vector, z: Vector) -> Quaternion:
    """Rotation taking local Y to `y` and Z to `z` (X follows, right-handed).
    The first argument documents the intended X and is otherwise ignored."""
    z = z.normalized()
    y = (y - z * y.dot(z)).normalized()
    x = y.cross(z)
    return Matrix((x, y, z)).transposed().to_quaternion()


def cull_inside(obj: bpy.types.Object, body: bpy.types.Object, margin: float = 0.006) -> int:
    """Deletes faces whose every vertex is inside Kato's body (never seen)."""
    me = obj.data
    inside = []
    for v in me.vertices:
        ok, loc, normal, _ = body.closest_point_on_mesh(v.co)
        inside.append(ok and (v.co - loc).dot(normal) < -margin)
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    dead = [f for f in bm.faces if all(inside[v.index] for v in f.verts)]
    before = len(bm.faces)
    bmesh.ops.delete(bm, geom=dead, context="FACES_ONLY")
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(me)
    bm.free()
    me.update()
    return before - len(me.polygons)


def join(objs, name: str) -> bpy.types.Object:
    return K.join(objs, name)


# --------------------------------------------------------------------------- #
# Skinning to the shared rig
# --------------------------------------------------------------------------- #

def rigid(obj, rig, bone: str) -> None:
    K._rigid(obj, rig, bone)


def body_weights(obj, body, rig, exclude=("arm.", "hand.")) -> None:
    """Copies the body's weights (nearest face), drops the excluded bones and
    renormalises, so a scarf breathes with the chest but ignores the arms."""
    for vg in body.vertex_groups:
        obj.vertex_groups.new(name=vg.name)
    dt = obj.modifiers.new("Weights", "DATA_TRANSFER")
    dt.object = body
    dt.use_vert_data = True
    dt.data_types_verts = {"VGROUP_WEIGHTS"}
    dt.vert_mapping = "POLYINTERP_NEAREST"
    dt.layers_vgroup_select_src = "ALL"
    dt.layers_vgroup_select_dst = "NAME"
    K.apply_modifiers(obj)
    for vg in list(obj.vertex_groups):
        if vg.name.startswith(exclude):
            obj.vertex_groups.remove(vg)
    K.activate(obj)
    # A vertex that only had arm weights falls back to the chest.
    chest = obj.vertex_groups.get("chest") or obj.vertex_groups.new(name="chest")
    lonely = [v.index for v in obj.data.vertices if not any(g.weight > 1e-4 for g in v.groups)]
    if lonely:
        chest.add(lonely, 1.0, "REPLACE")
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
    K._armature_modifier(obj, rig)


def foot_weights(obj, rig, side: str) -> None:
    """Shoes ride the foot bone, with a little body for the landing squash."""
    foot = obj.vertex_groups.new(name=f"foot.{side}")
    shin = obj.vertex_groups.new(name=f"shin.{side}")
    for v in obj.data.vertices:
        w = max(0.0, min(1.0, (v.co.z - 0.13) / 0.12))  # the leg of a tall boot rides the shin
        foot.add([v.index], 1.0 - 0.9 * w, "REPLACE")
        if w > 0:
            shin.add([v.index], 0.9 * w, "REPLACE")
    K._armature_modifier(obj, rig)


# --------------------------------------------------------------------------- #
# Ears (replace Kato's own; rigid to ear.L / ear.R)
# --------------------------------------------------------------------------- #

def ear_anchor(body, s: int):
    """Same anchor as Kato's own ears (build_ears_tuft_tail)."""
    return K.ear_anchor(body, s)


def _scaled(bm: bmesh.types.BMesh, k: float) -> bmesh.types.BMesh:
    for v in bm.verts:
        v.co *= k
    return bm


def _ear_shape(radii, segs, rings, length_up: float, taper: float = 0.0, bend: float = 0.0,
               bend_from: float = 0.55, cup: float = 0.0) -> bmesh.types.BMesh:
    """An ear in local space: base at the origin, growing up +Z, front -Y.
    taper > 0 pinches the top to a point; bend tips the top forward (deg)."""
    bm = ellipsoid_bm(radii, segs, rings)
    for v in bm.verts:
        v.co.z += radii[2]  # base at z = 0
        u = max(0.0, v.co.z / (2 * radii[2]))
        if taper:
            k = max(0.0, 1.0 - taper * u ** 1.6)
            v.co.x *= k
            v.co.y *= 0.55 + 0.45 * k
        if cup:
            # dish the front face so the inner pad sits in a hollow
            v.co.y += cup * (1 - (v.co.x / radii[0]) ** 2) * math.sin(math.pi * min(1.0, u))
        if bend and u > bend_from:
            h0 = bend_from * 2 * radii[2]
            ang = math.radians(bend) * (u - bend_from) / (1 - bend_from)
            dz = v.co.z - h0
            y0 = v.co.y
            v.co.y = y0 * math.cos(ang) - dz * math.sin(ang)
            v.co.z = h0 + y0 * math.sin(ang) + dz * math.cos(ang)
    return bm


def build_ears(kind: str, body, rig, mats) -> list:
    objs = []
    for side, s in (("L", 1), ("R", -1)):
        loc, out_dir = ear_anchor(body, s)
        front = (FWD + Vector((0.25 * s, 0, 0))).normalized()
        if kind == "bunny":
            # Tall bunny ears: the left stands, the right flops over at the tip.
            bend = 0.0 if s > 0 else 58.0
            outer = _ear_shape((0.11, 0.05, 0.36), 12, 9, 0.72, taper=0.35, bend=bend, cup=0.018)
            inner = _ear_shape((0.065, 0.018, 0.29), 10, 6, 0.58, taper=0.35, bend=bend, bend_from=0.48)
            up = (out_dir * 0.35 + Vector((0.08 * s, 0.04, 1.0))).normalized()
            depth, lift, inner_fwd = 0.03, 0.0, 0.034
            inner_lift = 0.07
        elif kind == "cat":
            outer = _ear_shape((0.17, 0.065, 0.18), 12, 8, 0.36, taper=0.92, cup=0.02)
            inner = _ear_shape((0.105, 0.02, 0.13), 8, 6, 0.26, taper=0.92)
            up = (out_dir * 0.6 + Vector((0.05 * s, 0, 0.8))).normalized()
            depth, lift, inner_fwd = 0.04, 0.0, 0.04
            inner_lift = 0.03
        elif kind == "mouse":
            outer = _ear_shape((0.23, 0.05, 0.21), 12, 8, 0.42, cup=0.03)
            inner = _ear_shape((0.16, 0.018, 0.145), 12, 6, 0.29)
            up = (out_dir + Vector((0.55 * s, 0, 0.1))).normalized()
            depth, lift, inner_fwd = 0.06, 0.0, 0.03
            inner_lift = 0.05
        elif kind == "puppy":
            # Soft floppy ears that hang beside the face and sway with the head.
            outer = _ear_shape((0.14, 0.055, 0.26), 12, 8, 0.52, cup=0.0)
            for v in outer.verts:
                u = v.co.z / 0.50
                v.co.x *= 0.75 + 0.45 * math.sin(math.pi * min(1.0, u * 0.9))  # wider low down
            inner = None
            up = (Vector((0.30 * s, 0.10, -1.0))).normalized()
            depth, lift, inner_fwd = 0.02, 0.06, 0.0
            inner_lift = 0.0
        else:
            raise ValueError(kind)
        k = K.HEAD_SCALE  # ears were drawn for the old head-sized body
        outer = _scaled(outer, k)
        inner = _scaled(inner, k) if inner is not None else None
        depth, lift, inner_fwd, inner_lift = depth * k, lift * k, inner_fwd * k, inner_lift * k
        side_vec = front.cross(up).normalized()
        f = up.cross(side_vec).normalized()
        if f.dot(FWD) < 0:
            f = -f
            side_vec = -side_vec
        rot = basis_rotation(side_vec, -f, up)
        root = loc - up * depth + UP * lift
        if kind == "puppy":
            # Hang from just above the anchor, tucked against the head.
            root = loc + Vector((0.03 * s, 0.0, 0.10)) * k
        o = place(_bm_to_obj(f"ear_{kind}.{side}", outer, mats["plush"]), rot, root)
        parts = [o]
        if inner is not None:
            i = place(_bm_to_obj(f"ear_{kind}_inner.{side}", inner, mats["inner"]), rot,
                      root + f * inner_fwd + up * inner_lift)
            parts.append(i)
        ear = join(parts, f"ears_{kind}.{side}")
        cull_inside(ear, body)
        rigid(ear, rig, f"ear.{side}")
        objs.append(ear)
    return objs


# --------------------------------------------------------------------------- #
# Tails (replace Kato's own; rigid to the tail bone)
# --------------------------------------------------------------------------- #

def tail_anchor(body):
    return K.tail_anchor(body)


# The tails were drawn for the old round body; on the hips they are smaller.
TAIL_SCALE = 0.62


def _curve(p0: Vector, p1: Vector, p2: Vector, p3: Vector, n: int) -> list[Vector]:
    out = []
    for i in range(n):
        t = i / (n - 1)
        a = (1 - t) ** 3
        b = 3 * (1 - t) ** 2 * t
        c = 3 * (1 - t) * t * t
        d = t ** 3
        out.append(p0 * a + p1 * b + p2 * c + p3 * d)
    return out


def build_tail(kind: str, body, rig, mats) -> list:
    loc, n = tail_anchor(body)
    root = loc - n * 0.06 * TAIL_SCALE
    objs = []
    if kind == "fox":
        # Big bushy brush that sweeps up and out, cream tip.
        pts = _curve(root, root + n * 0.55 - UP * 0.10, root + n * 0.72 + UP * 0.55 + Vector((0.12, 0, 0)),
                     root + n * 0.52 + UP * 0.98 + Vector((0.20, 0, 0)), 12)
        radii = [0.06 + 0.13 * math.sin(math.pi * min(1.0, (i / 11) ** 0.8)) ** 0.7 for i in range(12)]
        radii[-1] = 0.05
        # One seamless tube; the last three bands and the point are cream felt.
        brush = sweep("tail_fox", pts, radii, 10, cap_end=True, tip=1.3, up_hint=Vector((1, 0, 0)),
                      mat=mats["plush"])
        brush.data.materials.append(mats["felt"])
        for poly in brush.data.polygons:
            if poly.index >= 10 * 8:
                poly.material_index = 1
        objs = [brush]
    elif kind == "cat":
        # A long slim tail that rises behind him and curls at the tip.
        pts = _curve(root, root + n * 0.45 + UP * 0.05, root + n * 0.30 + UP * 0.95 + Vector((-0.10, 0, 0)),
                     root + n * 0.02 + UP * 0.80 + Vector((-0.30, 0, 0)), 14)
        radii = [0.065 - 0.022 * (i / 13) for i in range(14)]
        objs = [sweep("tail_cat", pts, radii, 8, cap_end=True, tip=1.0, up_hint=Vector((1, 0, 0)),
                      mat=mats["plush"])]
    elif kind == "dragon":
        # A chunky dragon tail resting on the floor, with candy spikes.
        floor_z = 0.04
        ts = TAIL_SCALE
        pts = _curve(root + UP * 0.02, root + n * 0.35 * ts - UP * 0.30,
                     root + n * 0.62 * ts + Vector((0.18 * ts, 0, floor_z - root.z)),
                     root + n * 0.72 * ts + Vector((0.45 * ts, 0, floor_z + 0.01 - root.z)), 10)
        radii = [(0.15 - 0.115 * (i / 9) ** 0.9) * ts for i in range(10)]
        objs = [sweep("tail_dragon", pts, radii, 9, cap_end=True, tip=1.4, up_hint=UP, mat=mats["plush"])]
        frames = frames_along(pts, UP)
        spikes = []
        for j, i in enumerate((2, 4, 6, 8)):
            t, nn, b = frames[i]
            up_dir = (UP - t * UP.dot(t)).normalized()
            h = (0.17 - 0.025 * j) * ts
            base = pts[i] + up_dir * radii[i] * 0.80
            cone = bmesh.new()
            bmesh.ops.create_cone(cone, cap_ends=False, segments=6, radius1=(0.075 - 0.01 * j) * ts, radius2=0.0,
                                  depth=h)
            for v in cone.verts:
                v.co.z += h / 2
                v.co.y *= 0.55  # flattened fin, wide along the tail
            obj = _bm_to_obj(f"tail_dragon_spike{j}", cone, mats["candy"])
            place(obj, basis_rotation(t.cross(up_dir), -t, up_dir) @ Quaternion((1, 0, 0), math.radians(-18)), base)
            spikes.append(obj)
        objs += spikes
    else:
        raise ValueError(kind)
    tail = join(objs, f"tail_{kind}")
    if kind != "dragon":  # drawn full size; shrink about the root
        for v in tail.data.vertices:
            v.co = root + (v.co - root) * TAIL_SCALE
    cull_inside(tail, body)
    rigid(tail, rig, "tail")
    return [tail]


# --------------------------------------------------------------------------- #
# Eyewear (rigid to the head)
# --------------------------------------------------------------------------- #

def _outline_star(r_out: float, r_in: float, points: int = 5, round_k: int = 1) -> list[tuple[float, float]]:
    pts = []
    for k in range(points * 2):
        a = math.pi / 2 + math.pi * k / points
        r = r_out if k % 2 == 0 else r_in
        pts.append((math.cos(a) * r, math.sin(a) * r))
    return pts


def _outline_heart(size: float, n: int = 18) -> list[tuple[float, float]]:
    pts = []
    for k in range(n):
        t = 2 * math.pi * k / n
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        pts.append((x * size / 17, (y + 2.5) * size / 17))
    return pts


def _outline_circle(r: float, n: int) -> list[tuple[float, float]]:
    return [(math.cos(2 * math.pi * k / n) * r, math.sin(2 * math.pi * k / n) * r) for k in range(n)]


def build_eyewear(kind: str, k: dict, rig, mats) -> list:
    body = k["body"]
    objs = []
    rim_pts = {}
    # Drawn for the old 0.215 m eyes: frames are sized to Kato's eyes now.
    g = K.ANATOMY["eye_radius"] * 1.5 / 0.235
    for side, s in (("L", 1), ("R", -1)):
        centre, direction = k["eye_pos"][side]
        d = direction.normalized()
        xa = UP.cross(d).normalized()  # across the face
        if xa.x * s < 0:
            xa = -xa
        ya = d.cross(xa).normalized()   # up the face
        if ya.z < 0:
            ya = -ya
        plane = centre + d * 0.135 * g
        if kind == "round":
            outline = _outline_circle(0.235, 14)
            tube, flat = 0.022, 0.55
        elif kind == "star":
            outline = _outline_star(0.30, 0.165)
            tube, flat = 0.020, 0.6
        elif kind == "heart":
            outline = _outline_heart(0.27, 14)
            tube, flat = 0.021, 0.6
        else:
            raise ValueError(kind)
        tube *= 0.75  # a touch chunkier than strict scale: they read as toy frames
        pts3 = [plane + xa * (x * s * g) + ya * (y * g) for (x, y) in outline]
        if s < 0:
            pts3.reverse()
        rim = sweep(f"glasses_{kind}_rim.{side}", pts3, tube, 4, closed=True, up_hint=d, flatten=flat,
                    mat=mats["candy"], twist=0.0)
        objs.append(rim)
        rim_pts[side] = (pts3, plane, xa, ya, d)
        if kind in ("star", "heart"):
            # Glossy tinted lens: a fan just behind the rim.
            # Domed so it clears the big eyes: a cap of radius 0.275 around
            # the eye centre, meeting the rim plane at the edge.
            def dome(p):
                rho = (p - plane).length
                return p + d * max(0.0, math.sqrt(max(0.0, (0.275 * g) ** 2 - rho ** 2)) - 0.135 * g)
            bm = bmesh.new()
            c = bm.verts.new(dome(plane))
            ring = [bm.verts.new(dome(p) - d * 0.002) for p in pts3]
            for i in range(len(ring)):
                bm.faces.new((c, ring[i], ring[(i + 1) % len(ring)]))
            lens = _bm_to_obj(f"glasses_{kind}_lens.{side}", bm, mats["lens"])
            # face the viewer
            if lens.data.polygons[0].normal.dot(d) < 0:
                K.activate(lens)
                bpy.ops.object.mode_set(mode="EDIT")
                bpy.ops.mesh.select_all(action="SELECT")
                bpy.ops.mesh.flip_normals()
                bpy.ops.object.mode_set(mode="OBJECT")
            objs.append(lens)
    # Bridge: an arch between the inner edges of the two rims.
    inner_l = min(rim_pts["L"][0], key=lambda p: p.x)
    inner_r = max(rim_pts["R"][0], key=lambda p: p.x)
    mid = (inner_l + inner_r) / 2 + Vector((0, -0.03, 0.05)) * g
    bridge = sweep(f"glasses_{kind}_bridge", _curve(inner_l, inner_l.lerp(mid, 0.6), inner_r.lerp(mid, 0.6), inner_r, 4),
                   0.011, 4, cap_end=False, up_hint=Vector((0, -1, 0)), flatten=0.7, mat=mats["candy"])
    objs.append(bridge)
    # Temples: from the outer edge of each rim back along the head, sinking
    # into it, so the glasses read as worn (not floating) from the side.
    for side, s in (("L", 1), ("R", -1)):
        pts3, plane, xa, ya, d = rim_pts[side]
        outer = max(pts3, key=lambda p: p.x * s)
        hinge = outer + Vector((0.0, 0.01, 0.0))
        back = []
        for i in range(3):
            u = i / 2
            target = Vector((outer.x + 0.06 * s * u, outer.y + 0.24 * u, outer.z + 0.02 * u))
            ok, loc, normal, _ = body.closest_point_on_mesh(target)
            p = loc + normal * (0.016 * (1 - u) - 0.01 * u) if ok else target
            back.append(hinge if i == 0 else p)
        objs.append(sweep(f"glasses_{kind}_temple.{side}", back, 0.010, 4, cap_end=False, up_hint=UP, flatten=0.8,
                          mat=mats["candy"]))
    g = join(objs, f"glasses_{kind}")
    cull_inside(g, body)
    rigid(g, rig, "head")
    return [g]


# --------------------------------------------------------------------------- #
# Neck: scarf, bow tie, star medal (weights copied from the body)
# --------------------------------------------------------------------------- #

# Where a collar sits round the base of Kato's neck: front, side, back (m).
NECK_LINE = (1.335, 1.36, 1.38)


def collar_ring(body, n: int, z_front: float, z_side: float, z_back: float, lift: float):
    """Points around Kato's neck line, `lift` off the plush, and normals."""
    pts, nrm = [], []
    for i in range(n):
        a = 2 * math.pi * i / n  # 0 = front
        dirv = Vector((math.sin(a), -math.cos(a), 0))
        c = math.cos(a)
        z = z_side + (z_front - z_side) * max(0.0, c) ** 1.5 + (z_back - z_side) * max(0.0, -c) ** 1.5
        loc, nn = K.surface_hit(body, Vector((0, 0.02, z)) + dirv * 3.0, -dirv)
        flat = Vector((nn.x, nn.y, nn.z * 0.4)).normalized()
        pts.append(loc + flat * lift)
        nrm.append(flat)
    return pts, nrm


def build_scarf(body, rig, mats) -> list:
    """A chunky knitted scarf: a rolled collar, a knot at the front left and
    two fringed tails that hang over the chest."""
    z = NECK_LINE
    pts, nrm = collar_ring(body, 18, z[0], z[1], z[2], 0.03)
    # A deep, soft band (taller than it is thick) with a gentle chunky ripple.
    # Ribbed knit: alternating fat and thin rings read as chunky ribs.
    roll = sweep("scarf_roll", pts, [0.056 if i % 2 == 0 else 0.047 for i in range(len(pts))], 6,
                 closed=True, up_hint=UP, flatten=0.6, mat=mats["knit"])
    # Knot sits a little left of centre on the front of the roll.
    ki = 16
    kp, kn = pts[ki], nrm[ki]
    knot = place(_bm_to_obj("scarf_knot", ellipsoid_bm((0.06, 0.042, 0.055), 8, 4), mats["knit"]),
                 basis_rotation(None, -kn, UP) @ Quaternion((0, 1, 0), math.radians(-12)), kp + kn * 0.038)
    objs = [roll, knot]
    # Two tails fall from the knot, following the chest with a little swing.
    for j, (dx, length) in enumerate(((-0.02, 0.30), (0.045, 0.23))):
        start = kp + kn * 0.038 + Vector((dx, 0, -0.03))
        trail = []
        for i in range(4):
            u = i / 3
            target = start + Vector((dx * 0.6 * u + 0.02 * math.sin(u * 2.4 + j), 0, -length * u))
            ok, loc, normal, _ = body.closest_point_on_mesh(target)
            trail.append(loc + normal * (0.032 + 0.01 * u) if ok else target)
        # The last band of each tail is knitted in the accent colour.
        trail.append(trail[-1] + (trail[-1] - trail[-2]).normalized() * 0.035)
        tail = sweep(f"scarf_tail{j}", trail, [0.045 - 0.002 * i for i in range(5)], 5, cap_end=False,
                     up_hint=Vector((1, 0, 0)), flatten=0.34, mat=mats["knit"])
        tail.data.materials.append(mats["accent"])
        for poly in tail.data.polygons:
            if poly.index >= 5 * 3:
                poly.material_index = 1
        objs.append(tail)
    scarf = join(objs, "scarf_knit")
    cull_inside(scarf, body)
    body_weights(scarf, body, rig)
    return [scarf]


def _front_point(body, x: float, z: float, lift: float):
    loc, n = K.front_hit(body, x, z)
    return loc + n * lift, n


def build_bowtie(body, rig, mats) -> list:
    """A glossy bow tie under the smile: two pinched lobes and a knot."""
    centre, n = _front_point(body, 0.0, NECK_LINE[0] - 0.015, 0.022)
    k = 0.55  # drawn for the old round body
    right = UP.cross(n).normalized() * -1
    up = n.cross(right).normalized() * -1
    if up.z < 0:
        up = -up
    objs = []
    for s in (-1, 1):
        bm = ellipsoid_bm((0.16, 0.055, 0.11), 10, 6)
        for v in bm.verts:
            x = v.co.x
            # pinch toward the knot and flare at the outer end: a bow-tie lobe
            k = 0.35 + 0.65 * (max(0.0, x + 0.16) / 0.32) ** 0.9 if s > 0 else 0.35 + 0.65 * (max(0.0, 0.16 - x) / 0.32) ** 0.9
            v.co.z *= k
            v.co.y *= 0.6 + 0.4 * k
            v.co.x += 0.135 * s
            v.co *= k
        lobe = place(_bm_to_obj(f"bowtie_lobe{s}", bm, mats["candy"]), basis_rotation(right, -n, up), centre)
        objs.append(lobe)
    knot = place(_bm_to_obj("bowtie_knot", ellipsoid_bm((0.045 * k, 0.045 * k, 0.05 * k), 8, 5), mats["accent"]),
                 basis_rotation(right, -n, up), centre + n * 0.02 * k)
    objs.append(knot)
    bow = join(objs, "bowtie")
    cull_inside(bow, body)
    body_weights(bow, body, rig)
    return [bow]


def build_medal(body, rig, mats) -> list:
    """A winner's medal: a satin ribbon around the neck and a gold star."""
    z = NECK_LINE
    pts, nrm = collar_ring(body, 18, z[0] + 0.01, z[1] + 0.01, z[2] + 0.01, 0.008)
    # Open the ribbon at the front into a V that meets at the medal.
    medal_c, mn = _front_point(body, 0.0, 1.14, 0.02)
    k = 0.6  # drawn for the old round body
    ring = [p for i, p in enumerate(pts) if i not in (0, 1, 17)]
    left = _curve(pts[2], pts[2] + Vector((0, -0.02, -0.06)) * k, medal_c + Vector((0.06, 0, 0.12)) * k,
                  medal_c + Vector((0.025, 0.0, 0.05)) * k, 4)
    right = _curve(medal_c + Vector((-0.025, 0.0, 0.05)) * k, medal_c + Vector((-0.06, 0, 0.12)) * k,
                   pts[16] + Vector((0, -0.02, -0.06)) * k, pts[16], 4)
    path = right[:-1] + list(reversed(ring[:]))[::-1][0:0]  # placeholder, replaced below
    # Ribbon runs: medal -> up the right side -> round the back -> down the left -> medal.
    loop = right + [pts[i] for i in range(15, 2, -1)] + left
    fixed = []
    for p in loop:
        ok, loc, normal, _ = body.closest_point_on_mesh(p)
        fixed.append(loc + normal * 0.010 if ok else p)
    ribbon = sweep("medal_ribbon", fixed, 0.0065, 4, cap_end=False, up_hint=Vector((0, -1, 0)), flatten=5.0,
                   mat=mats["candy"])
    del path
    # Star medal with a bevelled rim, slightly domed.
    outline = _outline_star(0.17 * k, 0.082 * k)
    right_v = UP.cross(mn).normalized() * -1
    up_v = mn.cross(right_v).normalized() * -1
    if up_v.z < 0:
        up_v = -up_v
    bm = bmesh.new()
    front_c = bm.verts.new(medal_c + mn * 0.045 * k)
    back_c = bm.verts.new(medal_c + mn * 0.0)
    fr = [bm.verts.new(medal_c + right_v * x + up_v * y + mn * 0.030 * k) for x, y in outline]
    bk = [bm.verts.new(medal_c + right_v * x + up_v * y + mn * 0.002) for x, y in outline]
    m = len(outline)
    for i in range(m):
        j = (i + 1) % m
        bm.faces.new((front_c, fr[i], fr[j]))
        bm.faces.new((fr[i], bk[i], bk[j], fr[j]))
        bm.faces.new((back_c, bk[j], bk[i]))
    star = _bm_to_obj("medal_star", bm, mats["gold"])
    # crisp star edges: flat shading on the rim faces reads as cut metal
    for p in star.data.polygons:
        p.use_smooth = len(p.vertices) == 3
    clasp = place(_bm_to_obj("medal_clasp", ellipsoid_bm((0.04 * k, 0.025 * k, 0.03 * k), 8, 5), mats["gold"]),
                  basis_rotation(right_v, -mn, up_v), medal_c + up_v * 0.15 * k + mn * 0.02 * k)
    medal = join([ribbon, star, clasp], "medal_star")
    cull_inside(medal, body)
    body_weights(medal, body, rig)
    return [medal]


# --------------------------------------------------------------------------- #
# Feet: trainers and wellies (weights: foot bone, a little body)
# --------------------------------------------------------------------------- #

FOOT = {"radii": K.ANATOMY["foot_radii"], "x": K.ANATOMY["foot_centre"].x, "y": K.ANATOMY["foot_centre"].y,
        "z": K.ANATOMY["foot_centre"].z, "yaw": K.ANATOMY["foot_yaw"]}


def _shoe_shell(s: int, grow: float, top_z: float, segs: int, rings: int, toe_up: float) -> bmesh.types.BMesh:
    rx, ry, rz = FOOT["radii"]
    bm = ellipsoid_bm((rx + grow, ry + grow * 1.2, rz + grow), segs, rings)
    for v in bm.verts:
        # toe spring: the front of the sole curls up a touch
        front = max(0.0, -v.co.y / (ry + grow))
        v.co.z += toe_up * front ** 2
        # tall boots rise straight up from the widest line
        if v.co.z > 0 and top_z > rz:
            v.co.z *= top_z / (rz + grow)
    rot = Matrix.Rotation(math.radians(-FOOT["yaw"] * s), 4, "Z")
    bmesh.ops.transform(bm, matrix=Matrix.Translation((FOOT["x"] * s, FOOT["y"], FOOT["z"])) @ rot, verts=bm.verts[:])
    for v in bm.verts:
        if v.co.z < 0.012:
            v.co.z = 0.004 + 0.3 * max(0.0, v.co.z)  # flat on the floor
    return bm


def build_shoes(kind: str, body, rig, mats) -> list:
    objs = []
    for side, s in (("L", 1), ("R", -1)):
        parts = []
        if kind == "trainers":
            bm = _shoe_shell(s, 0.022, 0.105, 12, 7, 0.015)
            shell = _bm_to_obj(f"shoe_trainer.{side}", bm, mats["candy"])
            shell.data.materials.append(mats["paper"])
            for p in shell.data.polygons:
                c = p.center
                if c.z < 0.045:          # chunky white sole
                    p.material_index = 1
            parts.append(shell)
            # Two plump laces across the top of the foot.
            for j, (dy, dz) in enumerate(((-0.085, 0.140), (-0.035, 0.158))):
                yaw = Matrix.Rotation(math.radians(-FOOT["yaw"] * s), 3, "Z")
                c = Vector((FOOT["x"] * s, FOOT["y"], 0)) + yaw @ Vector((0, dy, 0))
                c.z = dz
                ok, loc, normal, _ = body.closest_point_on_mesh(c)
                ax = yaw @ Vector((1, 0, 0))
                lace = sweep(f"shoe_lace{j}.{side}", [c - ax * 0.045 + Vector((0, 0, -0.008)), c, c + ax * 0.045 + Vector((0, 0, -0.008))],
                             0.011, 4, cap_start=True, cap_end=True, up_hint=UP, flatten=0.7, tip=0.6,
                             mat=mats["paper"])
                parts.append(lace)
        elif kind == "wellies":
            bm = _shoe_shell(s, 0.024, 0.30, 12, 7, 0.0)
            shell = _bm_to_obj(f"shoe_welly.{side}", bm, mats["candy"])
            shell.data.materials.append(mats["accent"])
            for p in shell.data.polygons:
                if p.center.z < 0.035:     # contrasting rubber sole
                    p.material_index = 1
            parts.append(shell)
            # A glossy star badge on the front of each boot.
            yaw = Matrix.Rotation(math.radians(-FOOT["yaw"] * s), 3, "Z")
            tip = Vector((FOOT["x"] * s, FOOT["y"], 0)) + yaw @ Vector((0, -0.06, 0))
            tip.z = 0.20
            ok, loc, normal, _ = shell.closest_point_on_mesh(tip + yaw @ Vector((0, -0.4, 0)))
            n = normal.normalized()
            r = UP.cross(n).normalized() * -1
            u = n.cross(r).normalized() * -1
            if u.z < 0:
                u = -u
            outline = _outline_star(0.042, 0.021)
            sb = bmesh.new()
            cf = sb.verts.new(loc + n * 0.014)
            ring = [sb.verts.new(loc + r * x + u * y + n * 0.006) for x, y in outline]
            for i in range(len(ring)):
                sb.faces.new((cf, ring[i], ring[(i + 1) % len(ring)]))
            badge = _bm_to_obj(f"shoe_badge.{side}", sb, mats["accent"])
            if badge.data.polygons[0].normal.dot(n) < 0:
                K.activate(badge)
                bpy.ops.object.mode_set(mode="EDIT")
                bpy.ops.mesh.select_all(action="SELECT")
                bpy.ops.mesh.flip_normals()
                bpy.ops.object.mode_set(mode="OBJECT")
            parts.append(badge)
        else:
            raise ValueError(kind)
        shoe = join(parts, f"shoes_{kind}.{side}")
        cull_inside(shoe, body)
        foot_weights(shoe, rig, side)
        objs.append(shoe)
    return objs


# --------------------------------------------------------------------------- #
# Catalogue
# --------------------------------------------------------------------------- #

P = K.PALETTE

# slot -> spec; parts: id -> (builder, default colour, accent, name, recolour)
SLOTS = {
    "ears": {
        "bone": "ear.L",
        "replaces": ["Kato_Ear.L", "Kato_Ear.R", "Kato_EarInner.L", "Kato_EarInner.R"],
        "builtin": ("ears_kato", "Kato's ears"),
        "parts": {
            "ears_bunny": (lambda k, r, m: build_ears("bunny", k["body"], r, m), P["coral"], P["inner_ear"], "Bunny ears", "body"),
            "ears_cat": (lambda k, r, m: build_ears("cat", k["body"], r, m), P["coral"], P["inner_ear"], "Cat ears", "body"),
            "ears_mouse": (lambda k, r, m: build_ears("mouse", k["body"], r, m), P["coral"], P["inner_ear"], "Mouse ears", "body"),
            "ears_puppy": (lambda k, r, m: build_ears("puppy", k["body"], r, m), P["coral"], P["inner_ear"], "Puppy ears", "body"),
        },
    },
    "eyewear": {
        "bone": "head",
        "parts": {
            "glasses_round": (lambda k, r, m: build_eyewear("round", k, r, m), P["violet"], P["paper"], "Round glasses", "part"),
            "glasses_star": (lambda k, r, m: build_eyewear("star", k, r, m), P["amber"], P["paper"], "Star shades", "part"),
            "glasses_heart": (lambda k, r, m: build_eyewear("heart", k, r, m), "#FF8EC6", P["paper"], "Heart shades", "part"),
        },
    },
    "neck": {
        "bone": "chest",
        "parts": {
            "scarf_knit": (lambda k, r, m: build_scarf(k["body"], r, m), P["teal"], P["paper"], "Scarf", "part"),
            "bowtie": (lambda k, r, m: build_bowtie(k["body"], r, m), P["violet"], P["gold"], "Bow tie", "part"),
            "medal_star": (lambda k, r, m: build_medal(k["body"], r, m), P["violet"], P["gold"], "Star medal", "part"),
        },
    },
    "feet": {
        "bone": "foot.L",
        "parts": {
            "shoes_trainers": (lambda k, r, m: build_shoes("trainers", k["body"], r, m), P["violet"], P["paper"], "Trainers", "part"),
            "shoes_wellies": (lambda k, r, m: build_shoes("wellies", k["body"], r, m), P["amber"], P["violet"], "Wellies", "part"),
        },
    },
    "tail": {
        "bone": "tail",
        "replaces": ["Kato_Tail"],
        "builtin": ("tail_kato", "Kato's tail"),
        "parts": {
            "tail_fox": (lambda k, r, m: build_tail("fox", k["body"], r, m), P["coral"], P["paper"], "Fox tail", "body"),
            "tail_cat": (lambda k, r, m: build_tail("cat", k["body"], r, m), P["coral"], P["paper"], "Cat tail", "body"),
            "tail_dragon": (lambda k, r, m: build_tail("dragon", k["body"], r, m), P["violet"], P["paper"], "Dragon tail", "part"),
        },
    },
}


def build_part(slot: str, part_id: str, k: dict, rig) -> tuple[list, dict]:
    builder, main, accent, _name, _recolour = SLOTS[slot]["parts"][part_id]
    mats = wear_materials(main, accent)
    mats.update(plush_materials())
    objs = builder(k, rig, mats)
    for o in objs:
        o.name = o.name  # keep
    return objs, mats


def builtin_triangles(k: dict, names) -> int:
    objs = {o.name: o for o in K.kato_objects(k)}
    return sum(K.tri_count(objs[n]) for n in names if n in objs)
