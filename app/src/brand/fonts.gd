class_name BrandFonts
extends RefCounted
## Bundled OFL fonts (KAT-004 typography). Multi-channel signed distance
## fields keep text sharp at 200% scale; fallback is the system font.

static var _display: FontFile
static var _body: FontFile
static var _display_semibold: FontVariation


static func display() -> FontFile:
	if _display == null:
		_display = _load("res://assets/fonts/Fredoka.ttf")
	return _display


## Fredoka at semibold (600), the weight of the KUI V2 titles and labels.
static func display_semibold() -> Font:
	if _display_semibold == null:
		_display_semibold = FontVariation.new()
		_display_semibold.base_font = display()
		_display_semibold.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}
	return _display_semibold


static func body() -> FontFile:
	if _body == null:
		_body = _load("res://assets/fonts/AtkinsonHyperlegibleNext.ttf")
	return _body


static func _load(path: String) -> FontFile:
	var font: FontFile = load(path)
	if font != null:
		font.multichannel_signed_distance_field = true
		font.generate_mipmaps = false
	return font
