class_name KuiActionButton
extends Button
## A bar button with a drawn icon above a short label (KAT-004 actions). Both
## are always shown, so it never relies on the icon alone. Press feedback is a
## small scale dip (none under Reduce Motion).

enum Glyph { UNDO, REDO, WEAR, REMOVE, HELLO, SAVE, TUNE, GROUP, UNGROUP, COPY, DELETE }

signal feedback(sound: StringName, haptic: StringName)

var glyph := Glyph.UNDO
var label := ""
var _scale_tween: Tween
var _glass := false
var _attention := false


func setup(p_label: String, p_glyph: Glyph, test_id: String) -> void:
	label = p_label
	glyph = p_glyph
	Kui.identify(self, p_label, test_id)
	focus_mode = Control.FOCUS_ALL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(float(BrandSettings.min_touch()), maxf(64.0, float(BrandSettings.min_touch()) + 16.0))
	var normal := KuiTheme.box(Tokens.COLOR_BRAND_INK_PANEL, Tokens.RADIUS_MEDIUM, Tokens.COLOR_BRAND_INK_PANEL.lightened(0.15), 2)
	var pressed_box := KuiTheme.box(Tokens.COLOR_BRAND_INK_PANEL.lightened(0.1), Tokens.RADIUS_MEDIUM, BrandSettings.mode_colour(), 2)
	for st: StringName in [&"normal", &"hover", &"disabled"]:
		add_theme_stylebox_override(st, normal)
	add_theme_stylebox_override(&"pressed", pressed_box)
	add_theme_stylebox_override(&"hover_pressed", pressed_box)
	add_theme_stylebox_override(&"focus", KuiTheme.focus_ring())
	pivot_offset_ratio = Vector2(0.5, 0.5)
	button_down.connect(_dip.bind(0.95))
	button_up.connect(_dip.bind(1.0))
	pressed.connect(func() -> void: feedback.emit(&"ui.tap", &"haptic.tick"))


## Round glass look for floating rails over the stage.
func set_glass() -> void:
	var glass := Tokens.COLOR_BRAND_INK_PANEL
	glass.a = 0.78
	var edge := Tokens.COLOR_BRAND_PAPER
	edge.a = 0.16
	var normal := KuiTheme.box(glass, Tokens.RADIUS_CAPSULE, edge, 1)
	var on := KuiTheme.box(glass, Tokens.RADIUS_CAPSULE, BrandSettings.mode_colour(), 2)
	for st: StringName in [&"normal", &"hover", &"disabled"]:
		add_theme_stylebox_override(st, normal)
	for st: StringName in [&"pressed", &"hover_pressed"]:
		add_theme_stylebox_override(st, on)
	_glass = true


## A mode-coloured ring says "needs doing" (unsaved changes) without words.
func set_attention(on: bool) -> void:
	if _attention != on:
		_attention = on
		if _glass:
			var glass := Tokens.COLOR_BRAND_INK_PANEL
			glass.a = 0.78
			var edge := BrandSettings.mode_colour() if on else Tokens.COLOR_BRAND_PAPER
			if not on:
				edge.a = 0.16
			var box := KuiTheme.box(glass, Tokens.RADIUS_CAPSULE, edge, 2 if on else 1)
			for st: StringName in [&"normal", &"hover", &"disabled"]:
				add_theme_stylebox_override(st, box)
		queue_redraw()


func set_label(p_label: String, p_glyph: Glyph) -> void:
	label = p_label
	glyph = p_glyph
	accessibility_name = p_label
	tooltip_text = p_label
	queue_redraw()


func _dip(to: float) -> void:
	if BrandSettings.reduced_motion or not is_inside_tree():
		return
	if _scale_tween != null:
		_scale_tween.kill()
	_scale_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_scale_tween.tween_property(self, "scale", Vector2.ONE * to, 0.08)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	var colour := Tokens.COLOR_BRAND_PAPER
	if disabled:
		colour.a = 0.4
	var font := get_theme_default_font()
	var font_size := Tokens.FONT_SIZE_LABEL
	draw_string(font, Vector2(4.0, size.y - 10.0), label, HORIZONTAL_ALIGNMENT_CENTER, size.x - 8.0, font_size, colour)
	var centre := Vector2(size.x / 2.0, (size.y - 22.0) / 2.0)
	_draw_glyph(centre, 11.0, colour)
	if _attention:
		draw_circle(Vector2(size.x - 11.0, 11.0), 4.5, BrandSettings.mode_colour())


func _draw_glyph(c: Vector2, r: float, colour: Color) -> void:
	var w := 2.5
	match glyph:
		Glyph.UNDO, Glyph.REDO:
			var flip := -1.0 if glyph == Glyph.REDO else 1.0
			var points := PackedVector2Array()
			for i in 17:
				var a := deg_to_rad(lerpf(-20.0, 200.0, i / 16.0))
				points.append(c + Vector2(cos(a) * flip, -sin(a)) * r * 0.85 + Vector2(0, r * 0.15))
			draw_polyline(points, colour, w, true)
			var tip := points[points.size() - 1]
			var dir := (tip - points[points.size() - 2]).normalized()
			var side := Vector2(-dir.y, dir.x)
			draw_colored_polygon(PackedVector2Array([tip + dir * 6.0, tip - dir * 2.0 + side * 5.0, tip - dir * 2.0 - side * 5.0]), colour)
		Glyph.WEAR:
			draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), colour, w, true)
			draw_line(c + Vector2(0, -r), c + Vector2(0, r), colour, w, true)
		Glyph.REMOVE:
			draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), colour, w, true)
		Glyph.GROUP, Glyph.UNGROUP:
			var gap := r * 0.5 if glyph == Glyph.UNGROUP else 0.0
			draw_rect(Rect2(c + Vector2(-r - gap, -r - gap), Vector2.ONE * r * 1.4), colour, false, w)
			draw_rect(Rect2(c + Vector2(-r * 0.4 + gap, -r * 0.4 + gap), Vector2.ONE * r * 1.4), colour, false, w)
		Glyph.COPY:
			draw_rect(Rect2(c + Vector2(-r, -r * 0.6), Vector2.ONE * r * 1.3), colour, false, w)
			draw_rect(Rect2(c + Vector2(-r * 0.3, -r), Vector2.ONE * r * 1.3), colour, false, w)
		Glyph.DELETE:
			draw_line(c + Vector2(-r * 0.7, -r * 0.7), c + Vector2(r * 0.7, r * 0.7), colour, w, true)
			draw_line(c + Vector2(r * 0.7, -r * 0.7), c + Vector2(-r * 0.7, r * 0.7), colour, w, true)
		Glyph.HELLO:
			var bubble := Rect2(c + Vector2(-r, -r * 0.8), Vector2(r * 2.0, r * 1.4))
			draw_rect(bubble, colour, false, w)
			draw_polyline(PackedVector2Array([c + Vector2(-r * 0.4, r * 0.6), c + Vector2(-r * 0.7, r * 1.1), c + Vector2(0.0, r * 0.6)]), colour, w, true)
			for dx in [-0.45, 0.0, 0.45]:
				draw_circle(c + Vector2(dx * r, -r * 0.1), 1.8, colour)
		Glyph.SAVE:
			# A tray with an arrow dropping into it.
			draw_polyline(PackedVector2Array([c + Vector2(-r, r * 0.1), c + Vector2(-r, r * 0.9), c + Vector2(r, r * 0.9), c + Vector2(r, r * 0.1)]), colour, w, true)
			draw_line(c + Vector2(0, -r), c + Vector2(0, r * 0.45), colour, w, true)
			draw_polyline(PackedVector2Array([c + Vector2(-r * 0.5, -r * 0.05), c + Vector2(0, r * 0.5), c + Vector2(r * 0.5, -r * 0.05)]), colour, w, true)
		Glyph.TUNE:
			# Two sliders.
			for row in [-0.5, 0.5]:
				draw_line(c + Vector2(-r, r * row), c + Vector2(r, r * row), colour, w, true)
			draw_circle(c + Vector2(-r * 0.35, -r * 0.5), 3.4, colour)
			draw_circle(c + Vector2(r * 0.4, r * 0.5), 3.4, colour)
