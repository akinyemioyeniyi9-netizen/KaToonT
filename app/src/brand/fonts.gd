class_name BrandFonts
extends RefCounted
## Bundled OFL fonts (KAT-004 typography). Multi-channel signed distance
## fields keep text sharp at 200% scale; fallback is the system font.

static var _display: FontFile
static var _body: FontFile


static func display() -> FontFile:
	if _display == null:
		_display = _load("res://assets/fonts/Fredoka.ttf")
	return _display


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
