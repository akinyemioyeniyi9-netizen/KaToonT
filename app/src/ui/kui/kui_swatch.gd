class_name KuiSwatch
extends Button
## Colour swatch (KAT-004 content, ColourSwatch). Always shows and says the
## colour's name, never only the colour. The selected swatch gets a thick ring
## and a tick mark, so selection is not colour-only either.

signal feedback(state: StringName)

var hex := ""


func setup(p_hex: String, test_id: String) -> void:
	hex = p_hex
	toggle_mode = true
	var spoken := A11y.colour_name(p_hex)
	Kui.identify(self, "Colour: %s" % spoken if spoken != "" else "Colour", test_id)
	custom_minimum_size = Kui.touch()
	var fill := PartCatalog.colour_of(p_hex)
	var ring := KuiTheme.box(fill, Tokens.RADIUS_CAPSULE, Tokens.COLOR_BRAND_PAPER, 5)
	var plain := KuiTheme.box(fill, Tokens.RADIUS_CAPSULE, Tokens.COLOR_BRAND_INK_PANEL, 2)
	for st: StringName in [&"normal", &"hover", &"disabled"]:
		add_theme_stylebox_override(st, plain)
	for st: StringName in [&"pressed", &"hover_pressed"]:
		add_theme_stylebox_override(st, ring)
	add_theme_stylebox_override(&"focus", KuiTheme.focus_ring())
	add_theme_color_override(&"font_pressed_color", Tokens.COLOR_BRAND_INK)
	toggled.connect(func(on: bool) -> void:
		text = "✓" if on else ""
		accessibility_description = "Selected" if on else ""
		feedback.emit(&"selected"))
