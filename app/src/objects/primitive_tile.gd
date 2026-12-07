class_name PrimitiveTile
extends Button
## A tile that shows one primitive as a drawn symbol; press it to add that
## piece. Every tile has a spoken name.

var primitive := ""


func setup(p_primitive: String, label: String) -> void:
	primitive = p_primitive
	accessibility_name = "Add %s" % label.to_lower()
	tooltip_text = accessibility_name
	var side := float(maxi(BrandSettings.min_touch(), 64))
	custom_minimum_size = Vector2(side, side)
	var normal := KuiTheme.box(Tokens.COLOR_BRAND_INK, Tokens.RADIUS_MEDIUM, Tokens.COLOR_BRAND_INK_PANEL.lightened(0.15), 2)
	var pressed_box := KuiTheme.box(Tokens.COLOR_BRAND_INK, Tokens.RADIUS_MEDIUM, BrandSettings.mode_colour(), 4)
	for st: StringName in [&"normal", &"hover", &"disabled"]:
		add_theme_stylebox_override(st, normal)
	add_theme_stylebox_override(&"pressed", pressed_box)
	add_theme_stylebox_override(&"hover_pressed", pressed_box)
	add_theme_stylebox_override(&"focus", KuiTheme.focus_ring())


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) * 0.28
	var fill := Tokens.COLOR_BRAND_VIOLET
	var edge := Tokens.COLOR_BRAND_PAPER
	var w := 2.0
	match primitive:
		"prim.cube":
			draw_rect(Rect2(c - Vector2.ONE * r, Vector2.ONE * r * 2.0), fill)
			draw_rect(Rect2(c - Vector2.ONE * r, Vector2.ONE * r * 2.0), edge, false, w)
		"prim.sphere":
			draw_circle(c, r * 1.05, fill)
			draw_arc(c, r * 1.05, 0.0, TAU, 40, edge, w, true)
		"prim.cylinder":
			draw_rect(Rect2(c + Vector2(-r, -r * 0.8), Vector2(r * 2.0, r * 1.6)), fill)
			draw_arc(c + Vector2(0, -r * 0.8), r, 0.0, TAU, 32, edge, w, true)
			draw_arc(c + Vector2(0, r * 0.8), r, 0.0, PI, 24, edge, w, true)
		"prim.cone":
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 1.1), c + Vector2(r, r), c + Vector2(-r, r)]), fill)
			draw_polyline(PackedVector2Array([c + Vector2(0, -r * 1.1), c + Vector2(r, r), c + Vector2(-r, r), c + Vector2(0, -r * 1.1)]), edge, w, true)
		"prim.capsule":
			draw_rect(Rect2(c + Vector2(-r * 0.6, -r * 0.8), Vector2(r * 1.2, r * 1.6)), fill)
			draw_circle(c + Vector2(0, -r * 0.8), r * 0.6, fill)
			draw_circle(c + Vector2(0, r * 0.8), r * 0.6, fill)
			draw_arc(c + Vector2(0, -r * 0.8), r * 0.6, PI, TAU, 16, edge, w, true)
			draw_arc(c + Vector2(0, r * 0.8), r * 0.6, 0.0, PI, 16, edge, w, true)
		"prim.torus":
			draw_arc(c, r * 0.8, 0.0, TAU, 40, fill, r * 0.5, true)
			draw_arc(c, r * 1.05, 0.0, TAU, 40, edge, w, true)
			draw_arc(c, r * 0.55, 0.0, TAU, 40, edge, w, true)
