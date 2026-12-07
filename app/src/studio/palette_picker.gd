class_name PalettePicker
extends VBoxContainer
## The 48-colour palette: six groups, eight colours each, the same in every mode
## (AC-F02.3). Colour is never the only cue: each swatch has a spoken name and
## the chosen one gets a tick and "Selected".

signal picked(hex: String)

var palette: PaletteCatalog
var chosen := ""
var _groups: KuiChoices
var _flow: HFlowContainer
var _label: String
var _swatches: Array[Button] = []


func setup(p_palette: PaletteCatalog, p_label: String, test_id: String) -> void:
	palette = p_palette
	_label = p_label
	add_theme_constant_override(&"separation", Tokens.SPACE_2)
	var names: Array[String] = []
	for g in palette.groups:
		names.append(g["name"])
	_groups = KuiChoices.new()
	_groups.setup(p_label + " colour group", names, test_id + ".group", 0)
	_groups.chosen.connect(func(i: int, _v: String) -> void: show_group(palette.groups[i]["id"]))
	add_child(_groups)
	_flow = HFlowContainer.new()
	_flow.add_theme_constant_override(&"h_separation", Tokens.TOUCH_GAP)
	_flow.add_theme_constant_override(&"v_separation", Tokens.TOUCH_GAP)
	_flow.alignment = FlowContainer.ALIGNMENT_CENTER
	add_child(_flow)
	show_group(palette.groups[0]["id"])


func show_group(group_id: String) -> void:
	for c in _flow.get_children():
		c.queue_free()
	_swatches.clear()
	for entry in palette.in_group(group_id):
		var sw := Button.new()
		sw.custom_minimum_size = Vector2.ONE * BrandSettings.min_touch()
		sw.accessibility_name = "%s: %s" % [_label, entry["name"]]
		sw.tooltip_text = entry["name"]
		sw.set_meta(&"hex", entry["hex"])
		var style := KuiTheme.box(PartCatalog.colour_of(entry["hex"]), Tokens.RADIUS_CAPSULE, Tokens.COLOR_BRAND_PAPER, 2)
		for st: StringName in [&"normal", &"hover", &"pressed"]:
			sw.add_theme_stylebox_override(st, style)
		sw.add_theme_stylebox_override(&"focus", KuiTheme.focus_ring())
		sw.pressed.connect(func() -> void: picked.emit(entry["hex"]))
		_flow.add_child(sw)
		_swatches.append(sw)
	mark(chosen)


## Shows which colour is in use: a tick on its swatch and "Selected" for a screen reader.
func mark(hex: String) -> void:
	chosen = hex.to_upper()
	for sw in _swatches:
		var on := String(sw.get_meta(&"hex")) == chosen
		sw.text = "✓" if on else ""
		sw.accessibility_description = "Selected" if on else ""
		sw.add_theme_color_override(&"font_color", Tokens.COLOR_BRAND_INK if _is_light(String(sw.get_meta(&"hex"))) else Tokens.COLOR_BRAND_PAPER)


func swatch_count() -> int:
	return _swatches.size()


static func _is_light(hex: String) -> bool:
	return PartCatalog.colour_of(hex).get_luminance() > 0.5
