class_name ShapeDraw
extends RefCounted
## Draws a shape preset onto any CanvasItem. Colours come from the project
## (data), never from interface tokens.


static func draw(canvas: CanvasItem, shape_id: String, centre: Vector2, size_px: float, rotation_deg: float, fill: Color, outline: Color, alpha: float = 1.0) -> void:
	var pts := ShapeGeometry.outline(shape_id)
	if pts.size() < 3:
		return
	var t := Transform2D(deg_to_rad(rotation_deg), Vector2.ONE * size_px, 0.0, centre)
	var world := t * pts
	var f := fill
	f.a = fill.a * alpha
	var o := outline
	o.a = outline.a * alpha
	var line_w := maxf(2.0, size_px * 0.04)
	if ShapeGeometry.has_hole(shape_id):
		var r := size_px * 0.38
		canvas.draw_arc(centre, r, 0.0, TAU, 64, f, size_px * 0.24, true)
		canvas.draw_arc(centre, r + size_px * 0.12, 0.0, TAU, 64, o, line_w, true)
		canvas.draw_arc(centre, r - size_px * 0.12, 0.0, TAU, 64, o, line_w, true)
		return
	canvas.draw_colored_polygon(world, f)
	var closed := world.duplicate()
	closed.append(world[0])
	canvas.draw_polyline(closed, o, line_w, true)
