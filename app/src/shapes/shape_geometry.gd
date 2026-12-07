class_name ShapeGeometry
extends RefCounted
## Outlines of the 20 shape presets in a unit box (-0.5 to 0.5, y down). The
## Ring is the one shape with a hole; the view draws it as a thick arc, so
## `outline()` returns its outer circle and `has_hole()` is true for it.
## Curved shapes are built from circles with Geometry2D, so there is no art file.

const CIRCLE_POINTS := 48


static func has_hole(shape_id: String) -> bool:
	return shape_id == "shape.ring"


static func outline(shape_id: String) -> PackedVector2Array:
	match shape_id:
		"shape.circle", "shape.ring":
			return _ellipse(0.5, 0.5)
		"shape.oval":
			return _ellipse(0.5, 0.32)
		"shape.square":
			return _poly([[-0.42, -0.42], [0.42, -0.42], [0.42, 0.42], [-0.42, 0.42]])
		"shape.rectangle":
			return _poly([[-0.5, -0.3], [0.5, -0.3], [0.5, 0.3], [-0.5, 0.3]])
		"shape.triangle":
			return _poly([[0.0, -0.46], [0.5, 0.4], [-0.5, 0.4]])
		"shape.diamond":
			return _poly([[0.0, -0.5], [0.4, 0.0], [0.0, 0.5], [-0.4, 0.0]])
		"shape.pentagon":
			return _regular(5, 0.5, -90.0)
		"shape.hexagon":
			return _regular(6, 0.5, 0.0)
		"shape.octagon":
			return _regular(8, 0.5, 22.5)
		"shape.trapezoid":
			return _poly([[-0.28, -0.3], [0.28, -0.3], [0.5, 0.3], [-0.5, 0.3]])
		"shape.semicircle":
			return _semicircle()
		"shape.crescent":
			return _crescent()
		"shape.teardrop":
			return _teardrop()
		"shape.cloud":
			return _cloud()
		"shape.star":
			return _star(5, 0.5, 0.22)
		"shape.heart":
			return _heart()
		"shape.arrow":
			return _poly([[-0.5, -0.12], [0.1, -0.12], [0.1, -0.4], [0.5, 0.0], [0.1, 0.4], [0.1, 0.12], [-0.5, 0.12]])
		"shape.cross":
			return _poly([[-0.17, -0.5], [0.17, -0.5], [0.17, -0.17], [0.5, -0.17], [0.5, 0.17], [0.17, 0.17], [0.17, 0.5], [-0.17, 0.5], [-0.17, 0.17], [-0.5, 0.17], [-0.5, -0.17], [-0.17, -0.17]])
		"shape.lightning-bolt":
			return _poly([[0.1, -0.5], [-0.34, 0.08], [-0.04, 0.08], [-0.12, 0.5], [0.34, -0.1], [0.04, -0.1]])
	return PackedVector2Array()


static func _poly(points: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in points:
		out.append(Vector2(p[0], p[1]))
	return out


static func _ellipse(rx: float, ry: float, centre := Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in CIRCLE_POINTS:
		var a := TAU * i / CIRCLE_POINTS
		out.append(centre + Vector2(cos(a) * rx, sin(a) * ry))
	return out


static func _regular(sides: int, radius: float, start_deg: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in sides:
		var a := deg_to_rad(start_deg) + TAU * i / sides
		out.append(Vector2(cos(a), sin(a)) * radius)
	return out


static func _star(points: int, outer: float, inner: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points * 2:
		var r := outer if i % 2 == 0 else inner
		var a := deg_to_rad(-90.0) + PI * i / points
		out.append(Vector2(cos(a), sin(a)) * r)
	return out


static func _semicircle() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in CIRCLE_POINTS / 2 + 1:
		var a := PI + PI * i / (CIRCLE_POINTS / 2)
		out.append(Vector2(cos(a) * 0.5, sin(a) * 0.5 + 0.25))
	return out


static func _crescent() -> PackedVector2Array:
	var pieces := Geometry2D.clip_polygons(_ellipse(0.5, 0.5), _ellipse(0.42, 0.42, Vector2(0.22, -0.04)))
	return _largest(pieces)


static func _teardrop() -> PackedVector2Array:
	# A circle with a point at the top, joined along the two tangent lines.
	var c := Vector2(0, 0.14)
	var r := 0.36
	var tip := Vector2(0, -0.5)
	var phi := acos(r / (tip - c).length())
	var base := -PI / 2.0
	var out := PackedVector2Array([tip])
	var a0 := base + phi
	var a1 := base + TAU - phi
	for i in CIRCLE_POINTS + 1:
		var a := lerpf(a0, a1, float(i) / CIRCLE_POINTS)
		out.append(c + Vector2(cos(a), sin(a)) * r)
	return out


static func _cloud() -> PackedVector2Array:
	var merged := _ellipse(0.2, 0.2, Vector2(-0.27, 0.1))
	merged = _largest(Geometry2D.merge_polygons(merged, _ellipse(0.28, 0.28, Vector2(0.0, -0.02))))
	merged = _largest(Geometry2D.merge_polygons(merged, _ellipse(0.2, 0.2, Vector2(0.28, 0.08))))
	var base := _poly([[-0.27, 0.0], [0.28, 0.0], [0.28, 0.28], [-0.27, 0.28]])
	return _largest(Geometry2D.merge_polygons(merged, base))


static func _heart() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 64:
		var t := TAU * i / 64.0
		var x := 16.0 * pow(sin(t), 3.0)
		var y := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
		out.append(Vector2(x, -y) / 34.0 + Vector2(0, -0.02))
	return out


static func _largest(pieces: Array[PackedVector2Array]) -> PackedVector2Array:
	var best := PackedVector2Array()
	var best_area := -1.0
	for p in pieces:
		var area := absf(_area(p))
		if area > best_area:
			best = p
			best_area = area
	return best


static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		a += p[i].cross(p[(i + 1) % p.size()])
	return a / 2.0
