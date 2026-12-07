class_name PartTile
extends Button
## An asset tile with a real 3D thumbnail (KAT-004 asset icons). Drag it onto
## Kato, or tap to select it and then tap "Put on" or Kato himself: every drag
## has a tap alternative (KAT-004 accessibility rules).

signal picked_up(part_id: String)

var part_id := ""
var slot := ""
var label_text := ""
## False where the tile sits in a swiping carousel: a swipe scrolls instead of dragging.
var drag_enabled := true
var _ring: StyleBoxFlat


func setup(p_slot: String, p_part_id: String, p_label: String, thumbnail: Texture2D) -> void:
	slot = p_slot
	part_id = p_part_id
	label_text = p_label
	toggle_mode = true
	icon = thumbnail
	expand_icon = true
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text = ""
	tooltip_text = p_label
	accessibility_name = p_label
	focus_mode = Control.FOCUS_ALL
	var size_px := float(maxi(BrandSettings.min_touch(), 64))
	custom_minimum_size = Vector2(size_px, size_px)
	var normal := KuiTheme.box(Tokens.COLOR_BRAND_INK, Tokens.RADIUS_MEDIUM, Tokens.COLOR_BRAND_INK_PANEL.lightened(0.15), 2)
	_ring = KuiTheme.box(Tokens.COLOR_BRAND_INK, Tokens.RADIUS_MEDIUM, BrandSettings.mode_colour(), 4)
	for st: StringName in [&"normal", &"hover", &"disabled"]:
		add_theme_stylebox_override(st, normal)
	add_theme_stylebox_override(&"pressed", _ring)
	add_theme_stylebox_override(&"hover_pressed", _ring)
	add_theme_stylebox_override(&"focus", KuiTheme.focus_ring())
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		normal.set_content_margin(side, 6)
		_ring.set_content_margin(side, 6)


func _get_drag_data(_at: Vector2) -> Variant:
	if not drag_enabled:
		return null
	var preview := TextureRect.new()
	preview.texture = icon
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.size = custom_minimum_size * 1.3
	preview.position = -preview.size / 2
	preview.scale = Vector2(1.0, 1.08) if not BrandSettings.reduced_motion else Vector2.ONE  # dragging: stretch
	var holder := Control.new()
	holder.add_child(preview)
	set_drag_preview(holder)
	picked_up.emit(part_id)
	return {"kind": "part", "slot": slot, "part_id": part_id}
