class_name KuiTheme
extends RefCounted
## Builds the Godot Theme for KUI components from generated Tokens only.


## A token colour at a given opacity (glass tints, glows, hover fills).
static func fade(c: Color, alpha: float) -> Color:
	var out := c
	out.a = alpha
	return out


static func box(fill: Color, radius: int, border: Color = Color.TRANSPARENT, border_width: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.content_margin_left = Tokens.SPACE_4
	sb.content_margin_right = Tokens.SPACE_4
	sb.content_margin_top = Tokens.SPACE_2
	sb.content_margin_bottom = Tokens.SPACE_2
	sb.anti_aliasing = true
	return sb


## Two-tone focus ring (lavender and Ink, 3 px), never removed (KAT-004).
static func focus_ring() -> StyleBoxFlat:
	var sb := box(Color.TRANSPARENT, Tokens.RADIUS_MEDIUM + 3, Tokens.COLOR_BRAND_LAVENDER, 3)
	sb.expand_margin_left = 3
	sb.expand_margin_right = 3
	sb.expand_margin_top = 3
	sb.expand_margin_bottom = 3
	# A transparent centre: the button's own fill must stay visible under the ring.
	sb.draw_center = false
	return sb


static func build(dark: bool = true) -> Theme:
	var theme := Theme.new()
	var text := Tokens.COLOR_BRAND_PAPER if dark else Tokens.COLOR_THEME_LIGHT_TEXT_PRIMARY
	theme.default_font_size = Tokens.FONT_SIZE_BODY
	if BrandFonts.body() != null:
		theme.default_font = BrandFonts.body()

	# Primary: violet fill, white text, lavender boundary on dark (2.65:1 rule).
	var boundary := Tokens.COLOR_BRAND_LAVENDER if dark else Tokens.COLOR_BRAND_VIOLET
	theme.set_stylebox(&"normal", &"KuiPrimary", box(Tokens.COLOR_BRAND_VIOLET, Tokens.RADIUS_MEDIUM, boundary, 2))
	theme.set_stylebox(&"hover", &"KuiPrimary", box(Tokens.COLOR_BRAND_VIOLET.lightened(0.08), Tokens.RADIUS_MEDIUM, boundary, 2))
	theme.set_stylebox(&"pressed", &"KuiPrimary", box(Tokens.COLOR_BRAND_VIOLET.darkened(0.12), Tokens.RADIUS_MEDIUM, boundary, 2))
	theme.set_stylebox(&"disabled", &"KuiPrimary", box(Tokens.COLOR_BRAND_INK_PANEL, Tokens.RADIUS_MEDIUM, Tokens.COLOR_THEME_DARK_TEXT_SECONDARY, 1))
	theme.set_stylebox(&"focus", &"KuiPrimary", focus_ring())
	theme.set_color(&"font_color", &"KuiPrimary", Tokens.COLOR_BRAND_WHITE)
	theme.set_color(&"font_hover_color", &"KuiPrimary", Tokens.COLOR_BRAND_WHITE)
	theme.set_color(&"font_pressed_color", &"KuiPrimary", Tokens.COLOR_BRAND_WHITE)
	theme.set_color(&"font_disabled_color", &"KuiPrimary", Tokens.COLOR_THEME_DARK_TEXT_SECONDARY)
	theme.set_font_size(&"font_size", &"KuiPrimary", Tokens.FONT_SIZE_LABEL)
	theme.set_type_variation(&"KuiPrimary", &"Button")

	# Secondary: transparent with a boundary in the text colour.
	var outline := Tokens.COLOR_BRAND_LAVENDER if dark else Tokens.COLOR_BRAND_VIOLET
	theme.set_stylebox(&"normal", &"KuiSecondary", box(Color.TRANSPARENT, Tokens.RADIUS_MEDIUM, outline, 2))
	theme.set_stylebox(&"hover", &"KuiSecondary", box(Tokens.COLOR_BRAND_INK_PANEL, Tokens.RADIUS_MEDIUM, outline, 2))
	theme.set_stylebox(&"pressed", &"KuiSecondary", box(Tokens.COLOR_BRAND_INK_PANEL, Tokens.RADIUS_MEDIUM, outline, 2))
	theme.set_stylebox(&"disabled", &"KuiSecondary", box(Color.TRANSPARENT, Tokens.RADIUS_MEDIUM, Tokens.COLOR_THEME_DARK_TEXT_SECONDARY, 1))
	theme.set_stylebox(&"focus", &"KuiSecondary", focus_ring())
	theme.set_color(&"font_color", &"KuiSecondary", text)
	theme.set_color(&"font_hover_color", &"KuiSecondary", text)
	theme.set_color(&"font_pressed_color", &"KuiSecondary", text)
	theme.set_font_size(&"font_size", &"KuiSecondary", Tokens.FONT_SIZE_LABEL)
	theme.set_type_variation(&"KuiSecondary", &"Button")

	# Card: Ink panel, panel radius.
	var card_fill := Tokens.COLOR_BRAND_INK_PANEL if dark else Tokens.COLOR_BRAND_WHITE
	theme.set_stylebox(&"panel", &"KuiCard", box(card_fill, Tokens.RADIUS_PANEL))
	theme.set_type_variation(&"KuiCard", &"PanelContainer")
	return theme
