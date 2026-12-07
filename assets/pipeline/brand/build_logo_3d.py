"""Build the KaToonT Spark Play 3D logo in Blender from code.

Recreates the approved logo artwork (assets/brand/KaToonT Spark Play Logo.png)
as genuine, editable 3D: a glossy violet rounded-square tile with a recessed
play well, a raised pearl play triangle, a gold four-point spark and an
extruded "KaToonT" wordmark (Fredoka Bold) with the tagline.

Every object stays editable in the saved .blend: shapes are curve objects,
the play well is a live Boolean modifier, the wordmark is live text (one
object per letter so the launch animation can stagger them), materials are
Principled BSDF node trees and the studio lights are ordinary area lights.

Run with Blender 5.2 LTS as a Python module (pip install bpy==5.2.5) or
inside Blender:  python build_logo_3d.py --out <dir> [--preview]

Outputs (in --out):
  KaToonT_Logo_3D.blend            editable master (geometry, materials, lights, launch animation)
  KaToonT_Logo.glb                 runtime logo (static, final pose)
  KaToonT_Launch.glb               runtime launch identity (animated, 0 to 2.4 s at 30 fps)
  KaToonT_Mark.glb                 runtime mark only (tile, play, spark), for icons and UI
  render_logo_rgba.png             square logo render on transparency (logo framing)
  render_mark_rgba.png             square mark render on transparency (icon framing)
The PNG compositing (background, icon sizes) is done by compose_brand_png.py.
"""

from __future__ import annotations

import argparse
import math
import os
import sys
import tempfile

import bpy
from mathutils import Euler, Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
FONT_VARIABLE = os.path.join(REPO, "app", "assets", "fonts", "Fredoka.ttf")
TAGLINE_VARIABLE = os.path.join(REPO, "app", "assets", "fonts", "AtkinsonHyperlegibleNext.ttf")

# Brand colours (KAT-004 V2.3, sampled from the approved artwork).
GROUND = "#0A0423"
VIOLET = "#5A02E2"
VIOLET_TEXT = "#6608F0"
PEARL = "#C9BEDD"
GOLD = "#FFB01F"

FPS = 30
END_FRAME = 72  # 2.4 s launch; the final pose is the static logo.


# ---------------------------------------------------------------- helpers
def srgb_to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_rgba(h: str, a: float = 1.0):
    h = h.lstrip("#")
    return tuple(srgb_to_linear(int(h[i : i + 2], 16) / 255) for i in (0, 2, 4)) + (a,)


def rounded_polygon(vertices, radius, seg=12):
    """Points of a convex polygon with every corner rounded by `radius`."""
    n = len(vertices)
    pts = []
    for i in range(n):
        p0, p1, p2 = (Vector(vertices[(i - 1) % n]), Vector(vertices[i]), Vector(vertices[(i + 1) % n]))
        d1 = (p0 - p1).normalized()
        d2 = (p2 - p1).normalized()
        ang = d1.angle(d2)
        t = radius / math.tan(ang / 2)  # distance from corner to tangent point
        a = p1 + d1 * t
        b = p1 + d2 * t
        bis = (d1 + d2).normalized()
        centre = p1 + bis * (radius / math.sin(ang / 2))
        a0 = math.atan2(a.y - centre.y, a.x - centre.x)
        a1 = math.atan2(b.y - centre.y, b.x - centre.x)
        sweep = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
        for k in range(seg + 1):
            th = a0 + sweep * k / seg
            pts.append((centre.x + radius * math.cos(th), centre.y + radius * math.sin(th)))
    return pts


def superellipse_square(half, exponent=4.2, n=160):
    """A squircle: the softer, premium cousin of a rounded square."""
    pts = []
    for k in range(n):
        t = 2 * math.pi * k / n
        c, s = math.cos(t), math.sin(t)
        x = half * math.copysign(abs(c) ** (2 / exponent), c)
        y = half * math.copysign(abs(s) ** (2 / exponent), s)
        pts.append((x, y))
    return pts


def curve_from_points(name, pts, extrude, bevel, bevel_res=6, offset=None):
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "2D"
    cu.fill_mode = "BOTH"
    cu.extrude = extrude
    cu.bevel_depth = bevel
    cu.bevel_resolution = bevel_res
    cu.offset = -bevel if offset is None else offset
    sp = cu.splines.new("POLY")
    sp.points.add(len(pts) - 1)
    for p, (x, y) in zip(sp.points, pts):
        p.co = (x, y, 0.0, 1.0)
    sp.use_cyclic_u = True
    ob = bpy.data.objects.new(name, cu)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def to_mesh(ob):
    """Convert a curve object to an editable mesh object (same name)."""
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    name = ob.name
    mw = ob.matrix_world.copy()
    parent = ob.parent
    bpy.data.objects.remove(ob)
    new = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(new)
    new.parent = parent
    new.matrix_world = mw
    return new


def smooth_by_angle(ob, deg=40):
    me = ob.data
    me.shade_smooth()
    # Mark hard edges by angle so flat caps stay crisp and bevels stay smooth.
    import bmesh

    bm = bmesh.new()
    bm.from_mesh(me)
    lim = math.radians(deg)
    for e in bm.edges:
        e.smooth = not (len(e.link_faces) == 2 and e.calc_face_angle(0) > lim)
    bm.to_mesh(me)
    bm.free()


def smooth_by_angle_group(angle):
    """Geometry-nodes 'smooth by angle' so faces made by the live Boolean shade cleanly."""
    ng = bpy.data.node_groups.get("KT_SmoothByAngle")
    if ng:
        return ng
    ng = bpy.data.node_groups.new("KT_SmoothByAngle", "GeometryNodeTree")
    ng.interface.new_socket("Geometry", in_out="INPUT", socket_type="NodeSocketGeometry")
    ng.interface.new_socket("Geometry", in_out="OUTPUT", socket_type="NodeSocketGeometry")
    n = ng.nodes
    gi = n.new("NodeGroupInput")
    go = n.new("NodeGroupOutput")
    ea = n.new("GeometryNodeInputMeshEdgeAngle")
    lt = n.new("ShaderNodeMath")
    lt.operation = "LESS_THAN"
    lt.inputs[1].default_value = angle
    ss = n.new("GeometryNodeSetShadeSmooth")
    ss.domain = "EDGE"
    ng.links.new(ea.outputs["Unsigned Angle"], lt.inputs[0])
    ng.links.new(gi.outputs[0], ss.inputs["Geometry"])
    ng.links.new(lt.outputs[0], ss.inputs["Shade Smooth"])
    ss2 = n.new("GeometryNodeSetShadeSmooth")
    ss2.domain = "FACE"
    ng.links.new(ss.outputs[0], ss2.inputs["Geometry"])
    ng.links.new(ss2.outputs[0], go.inputs[0])
    return ng


def principled(name, color, rough, metallic=0.0, coat=0.0, coat_rough=0.05, sss=0.0, spec=0.5, emission=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = hex_rgba(color)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metallic
    b.inputs["Coat Weight"].default_value = coat
    b.inputs["Coat Roughness"].default_value = coat_rough
    b.inputs["Specular IOR Level"].default_value = spec
    if sss:
        b.inputs["Subsurface Weight"].default_value = sss
        b.inputs["Subsurface Radius"].default_value = (0.4, 0.3, 0.6)
        b.inputs["Subsurface Scale"].default_value = 0.05
    if emission:
        b.inputs["Emission Color"].default_value = hex_rgba(emission[0])
        b.inputs["Emission Strength"].default_value = emission[1]
    m.diffuse_color = hex_rgba(color)
    return m


def font_instance(src, wght, out_dir, tag):
    from fontTools.ttLib import TTFont
    from fontTools.varLib import instancer

    path = os.path.join(out_dir, f"{tag}-{int(wght)}.ttf")
    if not os.path.exists(path):
        f = TTFont(src)
        axes = {"wght": wght}
        if any(a.axisTag == "wdth" for a in f["fvar"].axes):
            axes["wdth"] = 100
        instancer.instantiateVariableFont(f, axes, inplace=True)
        f.save(path)
    return path


def advances(font_path, text):
    from fontTools.ttLib import TTFont

    f = TTFont(font_path)
    cmap = f.getBestCmap()
    upm = f["head"].unitsPerEm
    return [f["hmtx"][cmap[ord(ch)]][0] / upm for ch in text]


# ---------------------------------------------------------------- scene
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.name = "KaToonT"
    sc.render.fps = FPS
    sc.frame_start = 0
    sc.frame_end = END_FRAME
    sc.unit_settings.system = "METRIC"
    return sc


def build(font_dir):
    sc = bpy.context.scene
    col_logo = bpy.data.collections.new("Logo")
    sc.collection.children.link(col_logo)

    mat_violet = principled("KT_Violet_Gloss", VIOLET, 0.24, coat=1.0, coat_rough=0.1, spec=0.6)
    mat_violet_text = principled("KT_Violet_Text", VIOLET_TEXT, 0.26, coat=0.8, coat_rough=0.06, spec=0.6)
    mat_pearl = principled("KT_Pearl", PEARL, 0.3, coat=0.7, coat_rough=0.08, sss=0.15)
    mat_gold = principled("KT_Gold", GOLD, 0.16, metallic=1.0, coat=0.3, coat_rough=0.05)
    mat_tag = principled("KT_Tagline", "#EDE8F6", 0.45)

    # Root: logo is authored in the XY plane facing +Z, root turns it to face -Y
    # (Blender front view), which glTF exports as facing +Z (towards the viewer).
    root = bpy.data.objects.new("KaToonT_Logo", None)
    root.empty_display_type = "PLAIN_AXES"
    col_logo.objects.link(root)
    root.rotation_euler = (math.radians(90), 0, 0)

    def adopt(ob, parent):
        for c in ob.users_collection:
            c.objects.unlink(ob)
        col_logo.objects.link(ob)
        ob.parent = parent
        return ob

    # ---- Mark: tile + play well + play triangle + spark
    mark = bpy.data.objects.new("KT_Mark", None)
    col_logo.objects.link(mark)
    mark.parent = root
    mark.location = (0.0, 1.62, 0.0)
    mark.scale = (1.25, 1.25, 1.25)
    mark.rotation_euler = (math.radians(-9), math.radians(13), math.radians(-4))

    T = 0.46  # tile thickness
    tile = curve_from_points("KT_Tile", superellipse_square(1.0, 4.4), extrude=T / 2, bevel=0.13, bevel_res=8)
    tile = to_mesh(tile)
    adopt(tile, mark)
    tile.location = (0, 0, 0)
    tile.data.materials.append(mat_violet)

    tri = [(-0.40, 0.62), (-0.40, -0.62), (0.70, 0.0)]
    well = curve_from_points("KT_PlayWell_Cutter", rounded_polygon(tri, 0.2, 14), extrude=0.12, bevel=0.06, bevel_res=6)
    well = to_mesh(well)
    adopt(well, mark)
    well.location = (0.0, 0.0, T / 2 + 0.02)
    well.display_type = "WIRE"
    well.hide_render = True
    well.hide_set(True)
    mod = tile.modifiers.new("PlayWell", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.solver = "EXACT"
    mod.object = well
    sm = tile.modifiers.new("SmoothByAngle", "NODES")
    sm.node_group = smooth_by_angle_group(math.radians(35))
    wn = tile.modifiers.new("FlatCaps", "WEIGHTED_NORMAL")
    wn.mode = "FACE_AREA"
    wn.weight = 100
    wn.keep_sharp = True

    # soft lip around the well
    lip_pts = rounded_polygon([(x * 1.0, y * 1.0) for x, y in tri], 0.2, 14)
    lipc = bpy.data.curves.new("KT_PlayLip", "CURVE")
    lipc.dimensions = "3D"
    lipc.bevel_depth = 0.035
    lipc.bevel_resolution = 4
    sp = lipc.splines.new("POLY")
    sp.points.add(len(lip_pts) - 1)
    for p, (x, y) in zip(sp.points, lip_pts):
        p.co = (x, y, 0.0, 1.0)
    sp.use_cyclic_u = True
    lip = bpy.data.objects.new("KT_PlayLip", lipc)
    col_logo.objects.link(lip)
    lip.parent = mark
    lip.location = (0, 0, T / 2 - 0.035)
    lip.data.materials.append(mat_violet)

    ptri = [(-0.27, 0.46), (-0.27, -0.46), (0.55, 0.0)]
    play = curve_from_points("KT_Play", rounded_polygon(ptri, 0.12, 14), extrude=0.06, bevel=0.07, bevel_res=8)
    adopt(play, mark)
    play.location = (0.0, 0.0, T / 2 - 0.02)
    play.data.materials.append(mat_pearl)

    # spark: four-point star, puffy, gold
    star = make_spark("KT_Spark", 0.52, 0.24, 0.18)
    adopt(star, mark)
    star.location = (0.9, 0.88, T / 2 + 0.12)
    star.rotation_euler = (0, 0, math.radians(4))
    star.data.materials.append(mat_gold)

    # ---- Wordmark: one live text object per letter
    bold = font_instance(FONT_VARIABLE, 700, font_dir, "Fredoka")
    tagf = font_instance(TAGLINE_VARIABLE, 700, font_dir, "AtkinsonHyperlegibleNext")
    vf = bpy.data.fonts.load(bold)
    vf.name = "Fredoka Bold"
    tf = bpy.data.fonts.load(tagf)
    tf.name = "Atkinson Hyperlegible Next Bold"

    word = bpy.data.objects.new("KT_Wordmark", None)
    col_logo.objects.link(word)
    word.parent = root
    word.location = (0, -0.42, 0.35)

    text = "KaToonT"
    mats = [mat_pearl, mat_pearl, mat_violet_text, mat_violet_text, mat_violet_text, mat_violet_text, mat_pearl]
    size = 1.34
    track = 0.97
    adv = [a * size * track for a in advances(bold, text)]
    total = sum(adv)
    x = -total / 2
    for i, ch in enumerate(text):
        cu = bpy.data.curves.new(f"KT_Letter_{i}_{ch}", "FONT")
        cu.body = ch
        cu.font = vf
        cu.size = size
        cu.extrude = 0.13
        cu.bevel_depth = 0.04
        cu.bevel_resolution = 5
        cu.offset = -0.035
        cu.resolution_u = 8
        cu.align_x = "CENTER"
        cu.align_y = "BOTTOM_BASELINE"
        ob = bpy.data.objects.new(f"KT_Letter_{i}_{ch}", cu)
        col_logo.objects.link(ob)
        ob.parent = word
        ob.location = (x + adv[i] / 2, 0, 0)
        cu.materials.append(mats[i])
        x += adv[i]

    tag = bpy.data.curves.new("KT_Tagline", "FONT")
    tag.body = "CREATE. ANIMATE. TELL YOUR STORY."
    tag.font = tf
    tag.size = 0.235
    tag.space_character = 1.32
    tag.extrude = 0.012
    tag.bevel_depth = 0.004
    tag.align_x = "CENTER"
    tag.resolution_u = 6
    tago = bpy.data.objects.new("KT_Tagline", tag)
    col_logo.objects.link(tago)
    tago.parent = root
    tago.location = (0, -1.02, 0.35)
    tag.materials.append(mat_tag)

    for ob in col_logo.objects:
        if ob.type == "MESH" and ob.name != "KT_PlayWell_Cutter":
            smooth_by_angle(ob)
    return root, mark, star, play, word, tago


def make_spark(name, R, r, h, n_rings=14, n_ang=8):
    """Puffy four-point star: concave outline lofted to a soft dome, both sides."""
    import bmesh

    # Polar four-point star: tips at 0/90/180/270 degrees, concave flanks.
    N = 4 * 32
    ring = []
    for i in range(N):
        a = 2 * math.pi * i / N
        k = (1 - abs(math.sin(2 * a))) ** 1.25
        rad = r + (R - r) * k
        ring.append((rad * math.cos(a), rad * math.sin(a)))

    bm = bmesh.new()
    rings = []
    for side in (1, -1):
        layer = []
        for j in range(n_rings):
            t = j / n_rings  # 0 = outline, ->1 = centre
            sc = 1 - t
            z = side * h * math.sin(t * math.pi / 2) ** 0.75
            layer.append([bm.verts.new((x * sc, y * sc, z)) for x, y in ring])
        rings.append(layer)
    top = bm.verts.new((0, 0, h))
    bot = bm.verts.new((0, 0, -h))
    # top side faces
    for side_i, layer in enumerate(rings):
        for j in range(n_rings - 1):
            a, b = layer[j], layer[j + 1]
            for i in range(N):
                q = (a[i], a[(i + 1) % N], b[(i + 1) % N], b[i])
                bm.faces.new(q if side_i == 0 else q[::-1])
        tip = top if side_i == 0 else bot
        last = layer[-1]
        for i in range(N):
            tr = (last[i], last[(i + 1) % N], tip)
            bm.faces.new(tr if side_i == 0 else tr[::-1])
    # stitch outline (shared ring 0 of both sides)
    up, dn = rings[0][0], rings[1][0]
    for i in range(N):
        bm.faces.new((dn[i], dn[(i + 1) % N], up[(i + 1) % N], up[i]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    sub = ob.modifiers.new("Soften", "SUBSURF")
    sub.levels = 1
    sub.render_levels = 2
    return ob


def studio(sc):
    """Studio lighting tuned for glossy toy plastic and polished gold."""
    world = bpy.data.worlds.new("KT_Studio")
    sc.world = world
    world.use_nodes = True
    nt = world.node_tree
    bg = nt.nodes["Background"]
    bg.inputs["Color"].default_value = hex_rgba("#1A0F3D")
    bg.inputs["Strength"].default_value = 0.3
    # Reflections see a soft studio sweep (bright ceiling, violet horizon, dark
    # floor); the camera sees only the dark ground. Cycles only: lighting is
    # not part of the GLB, the app lights the runtime assets itself.
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    cr = ramp.color_ramp
    cr.elements[0].position = 0.35
    cr.elements[0].color = hex_rgba("#0A0423")
    e = cr.elements.new(0.52)
    e.color = hex_rgba("#3A1E86")
    cr.elements[1].position = 0.9
    cr.elements[1].color = hex_rgba("#FFF6EE")
    mapr = nt.nodes.new("ShaderNodeMapRange")
    mapr.inputs["From Min"].default_value = -1.0
    mapr.inputs["From Max"].default_value = 1.0
    sweep = nt.nodes.new("ShaderNodeBackground")
    sweep.inputs["Strength"].default_value = 1.2
    lp = nt.nodes.new("ShaderNodeLightPath")
    mix = nt.nodes.new("ShaderNodeMixShader")
    out = nt.nodes["World Output"]
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], mapr.inputs["Value"])
    nt.links.new(mapr.outputs["Result"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], sweep.inputs["Color"])
    nt.links.new(lp.outputs["Is Camera Ray"], mix.inputs["Fac"])
    nt.links.new(sweep.outputs[0], mix.inputs[1])
    nt.links.new(bg.outputs[0], mix.inputs[2])
    nt.links.new(mix.outputs[0], out.inputs["Surface"])

    def area(name, loc, size, energy, color, shape="RECTANGLE", sy=None, target=(0, 0, 0.9)):
        ld = bpy.data.lights.new(name, "AREA")
        ld.shape = shape
        ld.size = size
        if sy:
            ld.size_y = sy
        ld.energy = energy
        ld.color = hex_rgba(color)[:3]
        ob = bpy.data.objects.new(name, ld)
        sc.collection.objects.link(ob)
        ob.location = loc
        d = Vector(target) - Vector(loc)
        ob.rotation_euler = d.to_track_quat("-Z", "Y").to_euler()
        return ob

    area("KT_Key", (-4.5, -6.0, 5.5), 4.0, 1250, "#FFF4EA", shape="DISK")
    area("KT_Fill", (5.5, -7.0, 0.5), 9.0, 300, "#C9B8FF", shape="ELLIPSE", sy=6.0)
    area("KT_Rim_Magenta", (5.0, 3.0, 4.0), 2.5, 2200, "#FF4FD8")
    area("KT_Rim_Blue", (-5.5, 3.0, 1.0), 2.5, 1600, "#5A6BFF")
    area("KT_Under", (0.0, -5.0, -4.0), 8.0, 350, "#7A5CFF", shape="ELLIPSE", sy=3.0)


def camera(sc, name, target, dist, lens, aspect_square=True):
    cd = bpy.data.cameras.new(name)
    cd.lens = lens
    cd.sensor_fit = "HORIZONTAL"
    ob = bpy.data.objects.new(name, cd)
    sc.collection.objects.link(ob)
    ob.location = Vector(target) + Vector((0, -dist, 0))
    ob.rotation_euler = (math.radians(90), 0, 0)
    return ob


def animate(root, mark, star, play, word, tago):
    """Launch identity: tile spins in, play pops, spark flares, letters drop, tagline settles."""
    sc = bpy.context.scene

    def key(ob, frame, **kw):
        for k, v in kw.items():
            setattr(ob, k, v)
            ob.keyframe_insert(k, frame=frame)

    def ease(ob, interp="BEZIER", easing="AUTO"):
        ad = ob.animation_data
        if ad and ad.action:
            for fc in iter_fcurves(ad.action):
                for kp in fc.keyframe_points:
                    kp.interpolation = interp
                    kp.easing = easing

    # mark
    loc = mark.location.copy()
    rot = mark.rotation_euler.copy()
    s0 = mark.scale.x
    key(mark, 0, scale=(0.001,) * 3, location=(loc.x, loc.y - 0.4, loc.z - 1.5), rotation_euler=(rot.x, rot.y - math.radians(150), rot.z))
    key(mark, 14, scale=(1.08 * s0,) * 3, location=loc, rotation_euler=(rot.x, rot.y + math.radians(6), rot.z))
    key(mark, 22, scale=(0.97 * s0,) * 3, location=loc, rotation_euler=rot)
    key(mark, 28, scale=(s0,) * 3, location=loc, rotation_euler=rot)

    # play
    key(play, 0, scale=(0.001, 0.001, 0.001))
    key(play, 12, scale=(0.001, 0.001, 0.001))
    key(play, 20, scale=(1.18, 1.18, 1.18))
    key(play, 26, scale=(1, 1, 1))

    # spark
    sr = star.rotation_euler.copy()
    key(star, 0, scale=(0.001, 0.001, 0.001), rotation_euler=(sr.x, sr.y, sr.z - math.pi))
    key(star, 18, scale=(0.001, 0.001, 0.001), rotation_euler=(sr.x, sr.y, sr.z - math.pi))
    key(star, 28, scale=(1.3, 1.3, 1.3), rotation_euler=(sr.x, sr.y, sr.z + math.radians(10)))
    key(star, 36, scale=(1, 1, 1), rotation_euler=sr)

    # letters
    for i, ob in enumerate(sorted([c for c in word.children], key=lambda o: o.name)):
        l = ob.location.copy()
        f0 = 24 + i * 3
        key(ob, 0, scale=(0.001, 0.001, 0.001), location=(l.x, l.y + 0.9, l.z))
        key(ob, f0, scale=(0.001, 0.001, 0.001), location=(l.x, l.y + 0.9, l.z))
        key(ob, f0 + 8, scale=(1.06, 0.94, 1.0), location=(l.x, l.y - 0.04, l.z))
        key(ob, f0 + 13, scale=(0.98, 1.03, 1.0), location=l)
        key(ob, f0 + 17, scale=(1, 1, 1), location=l)

    # tagline
    tl = tago.location.copy()
    key(tago, 0, scale=(0.001, 0.001, 0.001), location=(tl.x, tl.y - 0.15, tl.z))
    key(tago, 48, scale=(0.001, 0.001, 0.001), location=(tl.x, tl.y - 0.15, tl.z))
    key(tago, 52, scale=(0.9, 0.2, 0.9), location=(tl.x, tl.y - 0.1, tl.z))
    key(tago, 62, scale=(1, 1, 1), location=tl)

    for ob in [mark, play, star, tago] + list(word.children):
        ease(ob)
    sc.frame_set(END_FRAME)


def iter_fcurves(action):
    """F-curves of an action in Blender 4.4+ (layered actions) and older."""
    if hasattr(action, "fcurves") and len(getattr(action, "fcurves", [])):
        yield from action.fcurves
        return
    for layer in getattr(action, "layers", []):
        for strip in layer.strips:
            for bag in strip.channelbags:
                yield from bag.fcurves


def render_setup(sc, res, samples):
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_adaptive_sampling = True
    sc.cycles.adaptive_threshold = 0.015
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 8
    sc.cycles.glossy_bounces = 6
    sc.cycles.transparent_max_bounces = 8
    sc.render.film_transparent = True
    sc.render.resolution_x = res
    sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.image_settings.color_depth = "16"
    sc.view_settings.view_transform = "Standard"
    sc.view_settings.look = "None"


def export_glb(path, objects, animations):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.hide_set(False)
        ob.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_animations=animations,
        export_animation_mode="SCENE" if animations else "ACTIONS",
        export_anim_scene_split_object=False,
        export_optimize_animation_size=True,
        export_frame_range=True,
        export_force_sampling=True,
        export_lights=False,
        export_cameras=False,
        export_texcoords=True,
        export_normals=True,
        export_extras=False,
    )


def set_detail(runtime: bool):
    """Runtime GLBs use lighter curve tessellation than the 4K renders."""
    for cu in bpy.data.curves:
        if cu.name == "KT_Tagline":
            cu.resolution_u = 2 if runtime else 6
            cu.bevel_resolution = 0 if runtime else 1
        elif cu.name.startswith("KT_Letter_"):
            cu.resolution_u = 3 if runtime else 8
            cu.bevel_resolution = 2 if runtime else 5
        elif cu.name in ("KT_Play", "KT_PlayLip"):
            cu.bevel_resolution = 3 if runtime else (8 if cu.name == "KT_Play" else 4)
    sp = bpy.data.objects.get("KT_Spark")
    if sp:
        sp.modifiers["Soften"].levels = 0 if runtime else 1


def descendants(ob):
    out = [ob]
    for c in ob.children:
        out += descendants(c)
    return out


def main(argv):
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--logo-res", type=int, default=4096)
    ap.add_argument("--mark-res", type=int, default=2048)
    ap.add_argument("--samples", type=int, default=160)
    ap.add_argument("--skip-render", action="store_true")
    ap.add_argument("--only", default="", help="comma list: logo,mark")
    a = ap.parse_args(argv)
    os.makedirs(a.out, exist_ok=True)
    font_dir = tempfile.mkdtemp(prefix="kt_fonts_")

    sc = reset()
    root, mark, star, play, word, tago = build(font_dir)
    studio(sc)
    cam_logo = camera(sc, "KT_Cam_Logo", (0, 0, 1.02), 14.4, 85)
    cam_mark = camera(sc, "KT_Cam_Mark", (0.06, 0, 1.68), 8.4, 85)
    animate(root, mark, star, play, word, tago)
    sc.camera = cam_logo

    cutter = bpy.data.objects["KT_PlayWell_Cutter"]
    logo_objs = [o for o in descendants(root) if o is not cutter]
    mark_objs = [o for o in descendants(mark) if o is not cutter]

    sc.frame_set(END_FRAME)
    set_detail(runtime=True)
    export_glb(os.path.join(a.out, "KaToonT_Logo.glb"), logo_objs, False)
    export_glb(os.path.join(a.out, "KaToonT_Mark.glb"), mark_objs, False)
    sc.name = "launch"  # SCENE-mode export names the single merged animation after the scene
    export_glb(os.path.join(a.out, "KaToonT_Launch.glb"), logo_objs, True)
    sc.name = "KaToonT"
    set_detail(runtime=False)
    cutter.hide_set(True)
    sc.frame_set(END_FRAME)

    render_setup(sc, a.logo_res, a.samples)
    bpy.ops.file.pack_all()
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(a.out, "KaToonT_Logo_3D.blend"), compress=True)

    if a.skip_render:
        return
    only = set(filter(None, a.only.split(","))) or {"logo", "mark"}
    if "logo" in only:
        sc.camera = cam_logo
        sc.render.resolution_x = sc.render.resolution_y = a.logo_res
        sc.render.filepath = os.path.join(a.out, "render_logo_rgba.png")
        bpy.ops.render.render(write_still=True)
    if "mark" in only:
        sc.camera = cam_mark
        for o in descendants(word) + [tago]:
            o.hide_render = True
        sc.render.resolution_x = sc.render.resolution_y = a.mark_res
        sc.render.filepath = os.path.join(a.out, "render_mark_rgba.png")
        bpy.ops.render.render(write_still=True)
        for o in descendants(word) + [tago]:
            o.hide_render = False


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    main(argv)
