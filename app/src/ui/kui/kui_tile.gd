class_name KuiTile
extends Button
## KUI V2 selectable tile for parts, presets, hairstyles, materials and
## library items. Shows a picture (a texture or any live Control such as a 3D
## thumbnail). Selected tiles get the gold frame and a gold check badge, so the
## state is shown by shape as well as colour, and are announced as selected.

signal feedback(state: StringName)

var _badge: Control


static func make(spoken: String, test_id: String, picture: Control = null) -> KuiTile:
	var t := KuiTile.new()
	Kui.identify(t, spoken, test_id)
	t.toggle_mode = true
	t.custom_minimum_size = Vector2(Tokens.TOUCH_CREATOR_PRIMARY, Tokens.TOUCH_CREATOR_PRIMARY)
	var idle := KuiTheme.box(KuiTheme.fade(Tokens.COLOR_STUDIO_CONTROL, 0.7), Tokens.RADIUS_MEDIUM, KuiTheme.fade(Tokens.COLOR_STUDIO_GLASS_EDGE, 0.18), 1)
	var on := KuiTheme.box(KuiTheme.fade(Tokens.COLOR_LOGO_VIOLET, 0.3), Tokens.RADIUS_MEDIUM, Tokens.COLOR_LOGO_GOLD, 3)
	on.shadow_color = KuiTheme.fade(Tokens.COLOR_LOGO_GOLD, 0.3)
	on.shadow_size = 10
	t.add_theme_stylebox_override(&"normal", idle)
	t.add_theme_stylebox_override(&"hover", idle)
	t.add_theme_stylebox_override(&"disabled", idle)
	t.add_theme_stylebox_override(&"pressed", on)
	t.add_theme_stylebox_override(&"hover_pressed", on)
	t.add_theme_stylebox_override(&"focus", KuiTheme.focus_ring())
	if picture != null:
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var inset := float(Tokens.SPACE_1)
		picture.offset_left = inset
		picture.offset_top = inset
		picture.offset_right = -inset
		picture.offset_bottom = -inset
		t.add_child(picture)
	t._badge = KuiLineIcon.make(&"check", 14.0, Tokens.COLOR_STUDIO_ON_GOLD)
	var dot := Panel.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.add_theme_stylebox_override(&"panel", KuiTheme.box(Tokens.COLOR_LOGO_GOLD, Tokens.RADIUS_CAPSULE))
	dot.custom_minimum_size = Vector2(20, 20)
	dot.size = Vector2(20, 20)
	dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 4)
	t._badge.position = Vector2(3, 3)
	dot.add_child(t._badge)
	t._badge = dot
	t.add_child(dot)
	t.toggled.connect(func(on_now: bool) -> void:
		t._refresh()
		if on_now:
			t.feedback.emit(&"selected"))
	t._refresh()
	return t


func _refresh() -> void:
	_badge.visible = button_pressed
	accessibility_description = "Selected" if button_pressed else ""


func set_selected(on: bool) -> void:
	set_pressed_no_signal(on)
	_refresh()


func is_selected() -> bool:
	return button_pressed
