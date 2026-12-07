class_name Kui
extends RefCounted
## Shared rules for every KUI component (KAT-004 component specifications):
## an accessible name, a test ID, a touch target sized for the current mode,
## and the same feedback signal shape. Components call these instead of
## repeating them.

const TEST_ID_META := &"test_id"


## Mandatory on every component: spoken name and a stable test ID.
static func identify(c: Control, spoken_name: String, test_id: String, description: String = "") -> void:
	c.accessibility_name = spoken_name
	c.tooltip_text = spoken_name
	if description != "":
		c.accessibility_description = description
	c.set_meta(TEST_ID_META, test_id)


static func test_id(c: Control) -> String:
	return String(c.get_meta(TEST_ID_META, ""))


## Smallest touch target for the current mode (64 for Creator, otherwise 48).
static func touch() -> Vector2:
	var m := float(BrandSettings.min_touch())
	return Vector2(m, m)


## Mode density: Creator shows bigger text; Explorer and Director use body size.
static func body_size() -> int:
	return Tokens.FONT_SIZE_BODY_CREATOR if BrandSettings.mode == BrandSettings.Mode.CREATOR else Tokens.FONT_SIZE_BODY


static func selected_style() -> StyleBoxFlat:
	return KuiTheme.box(Tokens.COLOR_BRAND_INK_PANEL, Tokens.RADIUS_MEDIUM, BrandSettings.mode_colour(), 3)


static func idle_style() -> StyleBoxFlat:
	return KuiTheme.box(Tokens.COLOR_BRAND_INK_PANEL, Tokens.RADIUS_MEDIUM, Tokens.COLOR_BRAND_LAVENDER.darkened(0.45), 2)


static func style_choice(b: Button) -> void:
	b.custom_minimum_size = touch()
	b.add_theme_font_size_override(&"font_size", Tokens.FONT_SIZE_LABEL_CREATOR if BrandSettings.mode == BrandSettings.Mode.CREATOR else Tokens.FONT_SIZE_LABEL)
	b.add_theme_color_override(&"font_color", Tokens.COLOR_BRAND_PAPER)
	b.add_theme_color_override(&"font_pressed_color", Tokens.COLOR_BRAND_PAPER)
	b.add_theme_color_override(&"font_hover_color", Tokens.COLOR_BRAND_PAPER)
	b.add_theme_color_override(&"font_hover_pressed_color", Tokens.COLOR_BRAND_PAPER)
	b.add_theme_color_override(&"font_disabled_color", Tokens.COLOR_THEME_DARK_TEXT_SECONDARY)
	for st: StringName in [&"normal", &"hover", &"disabled"]:
		b.add_theme_stylebox_override(st, idle_style())
	for st: StringName in [&"pressed", &"hover_pressed"]:
		b.add_theme_stylebox_override(st, selected_style())
	b.add_theme_stylebox_override(&"focus", KuiTheme.focus_ring())


## Every KUI control in `root`, for audits and the gallery.
static func controls_in(root: Node) -> Array[Control]:
	var out: Array[Control] = []
	for n in root.find_children("*", "Control", true, false):
		var c := n as Control
		if c.has_meta(TEST_ID_META):
			out.append(c)
	return out
