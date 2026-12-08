class_name KuiRoundButton
extends Button
## KUI V2 round glass icon button (the column beside the 3D view: rotate,
## reset, frame; undo and redo; back; settings).

signal feedback(state: StringName)


static func make(icon_name: StringName, spoken: String, test_id: String, diameter := float(Tokens.TOUCH_MIN)) -> KuiRoundButton:
	var b := KuiRoundButton.new()
	Kui.identify(b, spoken, test_id)
	b.custom_minimum_size = Vector2(diameter, diameter)
	var ic := KuiLineIcon.make(icon_name, diameter * 0.46)
	ic.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	b.add_child(ic)
	var sb := KuiTheme.box(KuiTheme.fade(Tokens.COLOR_STUDIO_CONTROL, 0.88), Tokens.RADIUS_CAPSULE, KuiTheme.fade(Tokens.COLOR_STUDIO_GLASS_EDGE, 0.3), 1)
	var down := KuiTheme.box(KuiTheme.fade(Tokens.COLOR_LOGO_VIOLET, 0.6), Tokens.RADIUS_CAPSULE, Tokens.COLOR_LOGO_GOLD, 2)
	b.add_theme_stylebox_override(&"normal", sb)
	b.add_theme_stylebox_override(&"hover", sb)
	b.add_theme_stylebox_override(&"pressed", down)
	var off := KuiTheme.box(KuiTheme.fade(Tokens.COLOR_STUDIO_CONTROL, 0.45), Tokens.RADIUS_CAPSULE, KuiTheme.fade(Tokens.COLOR_STUDIO_GLASS_EDGE, 0.15), 1)
	b.add_theme_stylebox_override(&"disabled", off)
	b.add_theme_stylebox_override(&"focus", KuiTheme.focus_ring())
	b.pressed.connect(func() -> void: b.feedback.emit(&"pressed"))
	return b
