"""Build the KaToonT editable vector masters (SVG) and their PNG renders.

The vector logo is drawn from the same geometry as the 3D master
(build_logo_3d.py): squircle tile, rounded play well and play triangle,
four-point spark, Fredoka Bold wordmark and Atkinson Hyperlegible Next Bold
tagline. Glyphs are converted to outlines so the SVG needs no fonts.
Depth is suggested with gradients and stacked extrusion layers, so the SVG
is a faithful 2.5D vector interpretation of the 3D render, not a trace.

Usage: python build_vector.py --out <dir>
Writes:
  KaToonT_Logo.svg              full-colour vector master (logo lock-up)
  KaToonT_Mark.svg              full-colour mark (tile, play, spark)
  KaToonT_Logo_Mono_White.svg   monochrome, white (for dark grounds)
  KaToonT_Logo_Mono_Ink.svg     monochrome, ink #0A0423 (for light grounds)
  KaToonT_Mark_Mono_White.svg / KaToonT_Mark_Mono_Ink.svg
  *.png                         2048 px renders of each SVG (transparent)
Requires: fontTools, shapely, cairosvg (all free, open source).
"""

from __future__ import annotations

import argparse
import math
import os
import tempfile

from fontTools.pens.basePen import BasePen
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
from shapely.geometry import Polygon
from shapely.ops import unary_union

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
FREDOKA = os.path.join(REPO, "app", "assets", "fonts", "Fredoka.ttf")
ATKINSON = os.path.join(REPO, "app", "assets", "fonts", "AtkinsonHyperlegibleNext.ttf")

INK = "#0A0423"
W = 1024
S = W / 6.0  # px per scene unit (matches the 3D logo camera framing)
CY = 1.02  # scene y at canvas centre

# Geometry shared with build_logo_3d.py (scene units, y up)
MARK_C = (0.0, 1.62)
MARK_S = 1.25
MARK_ROT = -4.0
TRI_WELL = [(-0.40, 0.62), (-0.40, -0.62), (0.70, 0.0)]
TRI_PLAY = [(-0.27, 0.46), (-0.27, -0.46), (0.55, 0.0)]
SPARK_C = (0.9, 0.88)
SPARK_R, SPARK_r = 0.52, 0.24
WORD_Y, WORD_SIZE, WORD_TRACK = -0.42, 1.34, 0.97
TAG_Y, TAG_SIZE, TAG_TRACK = -1.02, 0.235, 1.32
WORD = "KaToonT"
TAG = "CREATE. ANIMATE. TELL YOUR STORY."


def px(x, y):
    return (W / 2 + x * S, W / 2 - (y - CY) * S)


def fmt(v):
    return f"{v:.2f}".rstrip("0").rstrip(".")


def path_d(pts, close=True):
    d = "M" + " L".join(f"{fmt(x)} {fmt(y)}" for x, y in pts)
    return d + (" Z" if close else "")


def rounded_polygon(vertices, radius, seg=10):
    n = len(vertices)
    out = []
    for i in range(n):
        p0, p1, p2 = vertices[(i - 1) % n], vertices[i], vertices[(i + 1) % n]
        d1 = _norm((p0[0] - p1[0], p0[1] - p1[1]))
        d2 = _norm((p2[0] - p1[0], p2[1] - p1[1]))
        ang = math.acos(max(-1, min(1, d1[0] * d2[0] + d1[1] * d2[1])))
        t = radius / math.tan(ang / 2)
        a = (p1[0] + d1[0] * t, p1[1] + d1[1] * t)
        b = (p1[0] + d2[0] * t, p1[1] + d2[1] * t)
        bis = _norm((d1[0] + d2[0], d1[1] + d2[1]))
        h = radius / math.sin(ang / 2)
        c = (p1[0] + bis[0] * h, p1[1] + bis[1] * h)
        a0 = math.atan2(a[1] - c[1], a[0] - c[0])
        a1 = math.atan2(b[1] - c[1], b[0] - c[0])
        sweep = (a1 - a0 + math.pi) % (2 * math.pi) - math.pi
        for k in range(seg + 1):
            th = a0 + sweep * k / seg
            out.append((c[0] + radius * math.cos(th), c[1] + radius * math.sin(th)))
    return out


def _norm(v):
    l = math.hypot(*v)
    return (v[0] / l, v[1] / l)


def squircle(half, e=4.4, n=120):
    pts = []
    for k in range(n):
        t = 2 * math.pi * k / n
        c, s = math.cos(t), math.sin(t)
        pts.append((half * math.copysign(abs(c) ** (2 / e), c), half * math.copysign(abs(s) ** (2 / e), s)))
    return pts


def spark(R, r, n=128):
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n
        k = (1 - abs(math.sin(2 * a))) ** 1.25
        rad = r + (R - r) * k
        pts.append((rad * math.cos(a), rad * math.sin(a)))
    return pts


def mark_xf(pts, offset=(0.0, 0.0)):
    """Mark-local units -> canvas px (scale, in-plane rotation, translate)."""
    ca, sa = math.cos(math.radians(MARK_ROT)), math.sin(math.radians(MARK_ROT))
    out = []
    for x, y in pts:
        x, y = x * MARK_S, y * MARK_S
        x, y = x * ca - y * sa, x * sa + y * ca
        out.append(px(x + MARK_C[0] + offset[0], y + MARK_C[1] + offset[1]))
    return out


def hull(points):
    pts = sorted(set((round(x, 3), round(y, 3)) for x, y in points))
    if len(pts) < 3:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])

    lo, up = [], []
    for p in pts:
        while len(lo) >= 2 and cross(lo[-2], lo[-1], p) <= 0:
            lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(up) >= 2 and cross(up[-2], up[-1], p) <= 0:
            up.pop()
        up.append(p)
    return lo[:-1] + up[:-1]


def font_instance(src, wght, tmp):
    p = os.path.join(tmp, f"{os.path.basename(src)}-{wght}.ttf")
    if not os.path.exists(p):
        f = TTFont(src)
        axes = {"wght": wght}
        if any(a.axisTag == "wdth" for a in f["fvar"].axes):
            axes["wdth"] = 100
        instancer.instantiateVariableFont(f, axes, inplace=True)
        f.save(p)
    return TTFont(p)


def text_paths(font, text, size, track, baseline_y):
    """Return [(char, svg_d)] for centred text at scene baseline_y."""
    gs = font.getGlyphSet()
    cmap = font.getBestCmap()
    upm = font["head"].unitsPerEm
    k = size / upm
    advs = [font["hmtx"][cmap[ord(c)]][0] * k * track for c in text]
    x = -sum(advs) / 2
    out = []
    for c, adv in zip(text, advs):
        gname = cmap[ord(c)]
        # Blender centres each letter on its own advance; match that.
        gx = x + (adv - font["hmtx"][gname][0] * k) / 2
        pen = SVGPathPen(gs, ntos=fmt)
        ox, oy = px(gx, baseline_y)
        tp = TransformPen(pen, (k * S, 0, 0, -k * S, ox, oy))
        gs[gname].draw(tp)
        d = pen.getCommands()
        if d:
            out.append((c, d))
        x += adv
    return out


# ---------------------------------------------------------------- colour SVG
DEFS = """
  <linearGradient id="kt-face" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#B15CFF"/><stop offset="0.45" stop-color="#8A2DFB"/><stop offset="1" stop-color="#5A02E2"/>
  </linearGradient>
  <linearGradient id="kt-side" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#4A0CB8"/><stop offset="1" stop-color="#2A0478"/>
  </linearGradient>
  <linearGradient id="kt-well" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#3E0AA8"/><stop offset="1" stop-color="#6A1BEA"/>
  </linearGradient>
  <linearGradient id="kt-lip" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#D9B8FF"/><stop offset="0.5" stop-color="#9B4DFF"/><stop offset="1" stop-color="#6A12E8"/>
  </linearGradient>
  <linearGradient id="kt-pearl" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#E2DAEF"/>
  </linearGradient>
  <linearGradient id="kt-gold-a" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#FFF1B0"/><stop offset="1" stop-color="#FFB01F"/>
  </linearGradient>
  <linearGradient id="kt-gold-b" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#F39A12"/><stop offset="1" stop-color="#B35F00"/>
  </linearGradient>
  <linearGradient id="kt-word-violet" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#A65BFF"/><stop offset="1" stop-color="#6608F0"/>
  </linearGradient>
  <linearGradient id="kt-word-white" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#E2DAEF"/>
  </linearGradient>
  <radialGradient id="kt-glow" cx="0.5" cy="0.5" r="0.5">
    <stop offset="0" stop-color="#6A12E8" stop-opacity="0.35"/><stop offset="1" stop-color="#6A12E8" stop-opacity="0"/>
  </radialGradient>
"""

EXTRUDE = (-0.05, -0.085)  # scene units: sides show to the lower left, as in the render


def mark_colour():
    g = []
    tile = squircle(1.0)
    face = mark_xf(tile)
    side = hull(face + mark_xf(tile, (EXTRUDE[0] * 2, EXTRUDE[1] * 2)))
    g.append(f'<path id="kt-tile-side" d="{path_d(side)}" fill="url(#kt-side)"/>')
    g.append(f'<path id="kt-tile-face" d="{path_d(face)}" fill="url(#kt-face)"/>')
    # top-edge gloss
    gloss = mark_xf([(x * 0.92, y * 0.92) for x, y in squircle(1.0)])
    g.append(
        f'<path d="{path_d(gloss)}" fill="none" stroke="#FFFFFF" stroke-opacity="0.28" '
        f'stroke-width="{fmt(0.035 * S)}" stroke-dasharray="{fmt(0.9 * S)} {fmt(20 * S)}" stroke-dashoffset="{fmt(-3.9 * S)}" stroke-linecap="round"/>'
    )
    well = mark_xf(rounded_polygon(TRI_WELL, 0.2))
    g.append(f'<path id="kt-well-lip" d="{path_d(well)}" fill="url(#kt-lip)"/>')
    inner = mark_xf(rounded_polygon([(x * 0.9 + 0.02, y * 0.9) for x, y in TRI_WELL], 0.16))
    g.append(f'<path id="kt-well" d="{path_d(inner)}" fill="url(#kt-well)"/>')
    play = rounded_polygon(TRI_PLAY, 0.12)
    pf = mark_xf(play)
    ps = hull(pf + mark_xf(play, (EXTRUDE[0], EXTRUDE[1])))
    g.append(f'<path id="kt-play-side" d="{path_d(ps)}" fill="#B9AED0"/>')
    g.append(f'<path id="kt-play" d="{path_d(pf)}" fill="url(#kt-pearl)"/>')
    g.append(spark_colour())
    return "\n    ".join(g)


def spark_pts(local=False):
    pts = [(x + SPARK_C[0], y + SPARK_C[1]) for x, y in spark(SPARK_R, SPARK_r)]
    return mark_xf(pts)


def spark_colour():
    pts = spark_pts()
    n = len(pts)
    cx, cy = mark_xf([SPARK_C])[0]
    # eight facets: each tip split into a light and a shaded half
    facets = []
    q = n // 8
    for i in range(8):
        seg = pts[i * q : (i + 1) * q + 1] if i < 7 else pts[7 * q :] + [pts[0]]
        fill = "url(#kt-gold-a)" if i % 2 == 0 else "url(#kt-gold-b)"
        facets.append(f'<path d="{path_d([(cx, cy)] + seg)}" fill="{fill}"/>')
    shadow = [(x - 0.04 * S, y + 0.06 * S) for x, y in pts]
    return (
        '<g id="kt-spark">'
        f'<path d="{path_d(shadow)}" fill="#7A3E00" fill-opacity="0.55"/>'
        + "".join(facets)
        + f'<path d="{path_d(pts)}" fill="none" stroke="#FFE7A0" stroke-width="{fmt(0.012 * S)}" stroke-opacity="0.8"/>'
        + "</g>"
    )


def wordmark_colour(fred, atk):
    out = ['<g id="kt-wordmark">']
    letters = text_paths(fred, WORD, WORD_SIZE, WORD_TRACK, WORD_Y)
    defs = []
    for i, (c, d) in enumerate(letters):
        defs.append(f'<path id="kt-l{i}" d="{d}"/>')
    steps = 7
    for i, (c, _) in enumerate(letters):
        violet = 2 <= i <= 5
        dark = "#3A0A9A" if violet else "#9C90B8"
        for s in range(steps, 0, -1):
            dx, dy = EXTRUDE[0] * S * s / steps, -EXTRUDE[1] * S * s / steps
            out.append(f'<use href="#kt-l{i}" transform="translate({fmt(dx)} {fmt(dy)})" fill="{dark}"/>')
        out.append(f'<use href="#kt-l{i}" fill="{"url(#kt-word-violet)" if violet else "url(#kt-word-white)"}"/>')
    out.append("</g>")
    tag = text_paths(atk, TAG, TAG_SIZE, TAG_TRACK, TAG_Y)
    out.append('<g id="kt-tagline" fill="#F2EEF9">' + "".join(f'<path d="{d}"/>' for _, d in tag) + "</g>")
    return defs, "\n    ".join(out)


def svg_doc(body, defs="", title="KaToonT", vb=f"0 0 {W} {W}"):
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="{vb}" width="{W}" height="{W}">\n'
        f"  <title>{title}</title>\n"
        f"  <defs>{defs}\n  </defs>\n"
        f"  {body}\n</svg>\n"
    )


def mark_viewbox():
    pts = mark_xf(squircle(1.0)) + spark_pts()
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    side = max(max(xs) - min(xs), max(ys) - min(ys)) * 1.08
    return f"{fmt(cx - side / 2)} {fmt(cy - side / 2)} {fmt(side)} {fmt(side)}"


# ---------------------------------------------------------------- monochrome
class _FlattenPen(BasePen):
    """Glyph outline -> list of closed polygons (curves sampled)."""

    def __init__(self, glyphset, steps=8):
        super().__init__(glyphset)
        self.polys, self.cur, self.steps = [], [], steps

    def _moveTo(self, p):
        self.cur = [p]

    def _lineTo(self, p):
        self.cur.append(p)

    def _curveToOne(self, p1, p2, p3):
        p0 = self.cur[-1]
        for i in range(1, self.steps + 1):
            t = i / self.steps
            mt = 1 - t
            self.cur.append(tuple(mt**3 * a + 3 * mt * mt * t * b + 3 * mt * t * t * c + t**3 * d for a, b, c, d in zip(p0, p1, p2, p3)))

    def _qCurveToOne(self, p1, p2):
        p0 = self.cur[-1]
        for i in range(1, self.steps + 1):
            t = i / self.steps
            mt = 1 - t
            self.cur.append(tuple(mt * mt * a + 2 * mt * t * b + t * t * c for a, b, c in zip(p0, p1, p2)))

    def _closePath(self):
        if len(self.cur) > 2:
            self.polys.append(self.cur)
        self.cur = []

    _endPath = _closePath


def text_shape(font, text, size, track, baseline_y):
    """Centred text as one shapely geometry in canvas px (even-odd per glyph)."""
    gs = font.getGlyphSet()
    cmap = font.getBestCmap()
    k = size / font["head"].unitsPerEm
    advs = [font["hmtx"][cmap[ord(c)]][0] * k * track for c in text]
    x = -sum(advs) / 2
    shapes = []
    for c, adv in zip(text, advs):
        g = cmap[ord(c)]
        gx = x + (adv - font["hmtx"][g][0] * k) / 2
        pen = _FlattenPen(gs)
        gs[g].draw(pen)
        geom = None
        for poly in pen.polys:
            pts = [px(gx + u * k, baseline_y + v * k) for u, v in poly]
            pg = Polygon(pts).buffer(0)
            geom = pg if geom is None else geom.symmetric_difference(pg)
        if geom is not None:
            shapes.append(geom)
        x += adv
    return unary_union(shapes)


def geom_d(geom):
    polys = [geom] if geom.geom_type == "Polygon" else list(getattr(geom, "geoms", []))
    parts = []
    for pg in polys:
        if pg.is_empty or pg.geom_type != "Polygon":
            continue
        for ring in [pg.exterior] + list(pg.interiors):
            parts.append(path_d(list(ring.coords)[:-1]))
    return " ".join(parts)


def mono_geometry(fred, atk, with_words):
    """Single-colour logo as true shapes: knock-outs are real holes, not masks."""
    tile = Polygon(mark_xf(squircle(1.0)))
    well = Polygon(mark_xf(rounded_polygon(TRI_WELL, 0.2)))
    play = Polygon(mark_xf(rounded_polygon(TRI_PLAY, 0.12)))
    spk = Polygon(spark_pts())
    gap = 0.06 * S
    mark = tile.difference(well).difference(spk.buffer(gap, join_style="round"))
    mark = unary_union([mark, play, spk])
    if not with_words:
        return mark
    word = text_shape(fred, WORD, WORD_SIZE, WORD_TRACK, WORD_Y)
    tag = text_shape(atk, TAG, TAG_SIZE, TAG_TRACK, TAG_Y)
    mark = mark.difference(word.buffer(gap, join_style="round"))
    return unary_union([mark, word, tag])


def build(out):
    tmp = tempfile.mkdtemp(prefix="kt_vec_")
    fred = font_instance(FREDOKA, 700, tmp)
    atk = font_instance(ATKINSON, 700, tmp)
    os.makedirs(out, exist_ok=True)
    files = {}

    wdefs, word = wordmark_colour(fred, atk)
    mark = mark_colour()
    files["KaToonT_Logo.svg"] = svg_doc(
        f'<g id="kt-mark">\n    {mark}\n  </g>\n  {word}',
        DEFS + "\n  " + "\n  ".join(wdefs),
        "KaToonT logo (full colour vector master)",
    )
    files["KaToonT_Mark.svg"] = svg_doc(f'<g id="kt-mark">\n    {mark}\n  </g>', DEFS, "KaToonT mark", mark_viewbox())

    logo_mono = geom_d(mono_geometry(fred, atk, True))
    mark_mono = geom_d(mono_geometry(fred, atk, False))
    for name, colour in (("White", "#FFFFFF"), ("Ink", INK)):
        files[f"KaToonT_Logo_Mono_{name}.svg"] = svg_doc(
            f'<path id="kt-logo-mono" fill="{colour}" fill-rule="evenodd" d="{logo_mono}"/>', "", f"KaToonT logo, monochrome {name.lower()}"
        )
        files[f"KaToonT_Mark_Mono_{name}.svg"] = svg_doc(
            f'<path id="kt-mark-mono" fill="{colour}" fill-rule="evenodd" d="{mark_mono}"/>', "", f"KaToonT mark, monochrome {name.lower()}", mark_viewbox()
        )

    import cairosvg

    for fn, doc in files.items():
        p = os.path.join(out, fn)
        with open(p, "w", encoding="utf-8") as f:
            f.write(doc)
        cairosvg.svg2png(bytestring=doc.encode(), write_to=p[:-4] + ".png", output_width=2048, output_height=2048)
    return list(files)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    print("\n".join(build(ap.parse_args().out)))
