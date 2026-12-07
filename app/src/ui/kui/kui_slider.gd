class_name KuiSlider
extends HSlider
## Slider (KAT-004 actions). Has a visible number and keyboard or screen-reader
## stepping (increment and decrement actions come from the engine).

signal feedback(state: StringName)


func setup(spoken_name: String, test_id: String, p_min: float, p_max: float, p_step: float, start: float) -> void:
	min_value = p_min
	max_value = p_max
	step = p_step
	value = start
	custom_minimum_size = Vector2(Kui.touch().x * 3.0, Kui.touch().y)
	Kui.identify(self, spoken_name, test_id)
	focus_mode = Control.FOCUS_ALL
	add_theme_stylebox_override(&"slider", KuiTheme.box(Tokens.COLOR_BRAND_INK_PANEL, Tokens.RADIUS_CAPSULE, Tokens.COLOR_BRAND_LAVENDER.darkened(0.45), 2))
	add_theme_stylebox_override(&"grabber_area", KuiTheme.box(BrandSettings.mode_colour(), Tokens.RADIUS_CAPSULE))
	add_theme_stylebox_override(&"grabber_area_highlight", KuiTheme.box(BrandSettings.mode_colour(), Tokens.RADIUS_CAPSULE))
	add_theme_stylebox_override(&"focus", KuiTheme.focus_ring())
	value_changed.connect(func(_v: float) -> void: feedback.emit(&"pressed"))
