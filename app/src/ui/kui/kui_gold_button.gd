class_name KuiGoldButton
extends Button
## KUI V2 primary action: the gold capsule of the concept images (Save,
## Preview, Start from scratch). `outlined` gives the Preview style: dark
## fill with a gold edge. Dark-on-gold text meets 4.5:1 (tokens contrast pair).

signal feedback(state: StringName)

var _icon: KuiLineIcon


static func make(label_text: String, icon_name: StringName, test_id: String, outlined := false) -> KuiGoldButton:
	var b := KuiGoldButton.new()
	b.text = label_text
	Kui.identify(b, label_text, test_id)
	var ink := Tokens.COLOR_LOGO_GOLD if outlined else Tokens.COLOR_STUDIO_ON_GOLD
	b._icon = KuiLineIcon.make(icon_name, 18.0, ink)
	b._icon.position = Vector2(Tokens.SPACE_4, 0)
	b.add_child(b._icon)
	b.add_theme_font_override(&"font", BrandFonts.display_semibold())
	b.add_theme_font_size_override(&"font_size", Tokens.FONT_SIZE_LABEL_CREATOR)
	for st: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		b.add_theme_color_override(st, ink)
	var fill := KuiTheme.fade(Tokens.COLOR_STUDIO_GLASS, 0.85) if outlined else Tokens.COLOR_LOGO_GOLD
	var sb := KuiTheme.box(fill, Tokens.RADIUS_CAPSULE, Tokens.COLOR_LOGO_GOLD if outlined else Tokens.COLOR_LOGO_GOLD.lightened(0.35), 2)
	sb.shadow_color = KuiTheme.fade(Tokens.COLOR_LOGO_GOLD, 0.35)
	sb.shadow_size = 10
	sb.content_margin_left = Tokens.SPACE_4 + 24
	sb.content_margin_right = Tokens.SPACE_5
	var down := sb.duplicate() as StyleBoxFlat
	down.bg_color = fill.darkened(0.12)
	b.add_theme_stylebox_override(&"normal", sb)
	b.add_theme_stylebox_override(&"hover", sb)
	b.add_theme_stylebox_override(&"pressed", down)
	b.add_theme_stylebox_override(&"focus", KuiTheme.focus_ring())
	b.custom_minimum_size = Vector2(0, Tokens.TOUCH_MIN)
	b.pressed.connect(func() -> void: b.feedback.emit(&"pressed"))
	return b


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _icon != null:
		_icon.position.y = (size.y - _icon.size.y) / 2.0
