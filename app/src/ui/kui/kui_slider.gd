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


## KUI V2 studio look (Sponsor's concept images): thin lavender track with a
## violet-to-lavender fill and a round pearl knob with a soft glow.
func studio_style() -> void:
	var track := KuiTheme.box(KuiTheme.fade(Tokens.COLOR_STUDIO_CONTROL, 0.95), Tokens.RADIUS_CAPSULE)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var fill := KuiTheme.box(Tokens.COLOR_BRAND_LAVENDER, Tokens.RADIUS_CAPSULE)
	fill.content_margin_top = 3
	fill.content_margin_bottom = 3
	add_theme_stylebox_override(&"slider", track)
	add_theme_stylebox_override(&"grabber_area", fill)
	add_theme_stylebox_override(&"grabber_area_highlight", fill)
	var knob := _knob(22)
	add_theme_icon_override(&"grabber", knob)
	add_theme_icon_override(&"grabber_highlight", knob)


static func _knob(px: int) -> ImageTexture:
	var img := Image.create_empty(px, px, false, Image.FORMAT_RGBA8)
	var r := px / 2.0
	for y in px:
		for x in px:
			var d := Vector2(x + 0.5 - r, y + 0.5 - r).length()
			var body := clampf(r - 3.0 - d + 0.5, 0.0, 1.0)
			var glow := clampf(1.0 - (d - (r - 3.0)) / 3.0, 0.0, 1.0) * 0.45
			var c := Tokens.COLOR_LOGO_PEARL if body > 0.0 else Tokens.COLOR_BRAND_LAVENDER
			img.set_pixel(x, y, KuiTheme.fade(c, maxf(body, glow)))
	return ImageTexture.create_from_image(img)
