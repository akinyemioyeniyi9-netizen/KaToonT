class_name ShapePreview
extends Button
## A tile that shows one shape preset (a button, so it works with touch, focus
## and screen readers). Press to choose it.

var shape_id := ""
var fill := Color.WHITE
var outline := Color.BLACK


func setup(p_shape_id: String, label: String, p_fill: Color, p_outline: Color) -> void:
	shape_id = p_shape_id
	fill = p_fill
	outline = p_outline
	toggle_mode = true
	accessibility_name = label
	tooltip_text = label
	var side := float(maxi(BrandSettings.min_touch(), 64))
	custom_minimum_size = Vector2(side, side)
	var normal := KuiTheme.box(Tokens.COLOR_BRAND_INK, Tokens.RADIUS_MEDIUM, Tokens.COLOR_BRAND_INK_PANEL.lightened(0.15), 2)
	var ring := KuiTheme.box(Tokens.COLOR_BRAND_INK, Tokens.RADIUS_MEDIUM, BrandSettings.mode_colour(), 4)
	for st: StringName in [&"normal", &"hover", &"disabled"]:
		add_theme_stylebox_override(st, normal)
	add_theme_stylebox_override(&"pressed", ring)
	add_theme_stylebox_override(&"hover_pressed", ring)
	add_theme_stylebox_override(&"focus", KuiTheme.focus_ring())


func _draw() -> void:
	ShapeDraw.draw(self, shape_id, size / 2.0, minf(size.x, size.y) * 0.62, 0.0, fill, outline)
