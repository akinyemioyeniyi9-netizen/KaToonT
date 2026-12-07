class_name KuiGallery
extends Control
## Component gallery (KAT-004): every KUI component in one place, built in the
## current mode. Tests audit it for names, test IDs and touch targets; a
## screenshot of it in each mode is the visual record.

var column: VBoxContainer
var brand: BrandRuntime


func _ready() -> void:
	theme = KuiTheme.build(true)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	brand = BrandRuntime.new()
	add_child(brand)
	var bg := ColorRect.new()
	bg.color = Tokens.COLOR_BRAND_INK
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		pad.add_theme_constant_override(side, Tokens.SPACE_4)
	scroll.add_child(pad)
	column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", Tokens.SPACE_5)
	pad.add_child(column)
	_section("Actions")
	var primary := KuiButton.new()
	primary.text = "Play"
	Kui.identify(primary, "Play", "gallery.primary")
	column.add_child(primary)
	var secondary := KuiButton.new()
	secondary.style = KuiButton.Style.SECONDARY
	secondary.text = "Not now"
	Kui.identify(secondary, "Not now", "gallery.secondary")
	column.add_child(secondary)
	var toggle := KuiToggle.new()
	toggle.label = "Sound"
	Kui.identify(toggle, "Sound", "gallery.toggle")
	column.add_child(toggle)
	var seg := KuiSegmented.new()
	seg.setup("Mode", ["Creator", "Explorer", "Director"] as Array[String], "gallery.mode", 1)
	column.add_child(seg)
	var step := KuiStepper.new()
	step.setup("Scenes", "gallery.scenes", 1, 5, 2)
	column.add_child(step)
	var slider := KuiSlider.new()
	slider.setup("Volume", "gallery.volume", 0.0, 1.0, 0.05, 0.6)
	column.add_child(slider)
	_section("Content")
	var swatches := HFlowContainer.new()
	swatches.add_theme_constant_override(&"h_separation", Tokens.TOUCH_GAP)
	swatches.add_theme_constant_override(&"v_separation", Tokens.TOUCH_GAP)
	column.add_child(swatches)
	var cat := PartCatalog.load_default()
	for i in cat.colours.size():
		var sw := KuiSwatch.new()
		sw.setup(cat.colours[i], "gallery.swatch.%d" % i)
		swatches.add_child(sw)
	var empty := KuiEmptyState.new()
	empty.setup("Nothing here yet", "Make your first character to see it here.", "Make a character", "gallery.empty")
	column.add_child(empty)
	_section("Feedback")
	var ok := KuiInlineMessage.new()
	ok.setup(KuiInlineMessage.Kind.SUCCESS, "Saved.", "gallery.ok")
	column.add_child(ok)
	var bad := KuiInlineMessage.new()
	bad.setup(KuiInlineMessage.Kind.ERROR, "Could not save. Your last change is safe.", "gallery.error", "Try again")
	column.add_child(bad)
	for c in Kui.controls_in(self):
		if c.has_signal(&"feedback"):
			c.connect(&"feedback", func(state: StringName) -> void: brand.play_state(state))


func _section(title: String) -> void:
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override(&"font_size", Tokens.FONT_SIZE_SECTION)
	l.add_theme_color_override(&"font_color", Tokens.COLOR_BRAND_LAVENDER)
	column.add_child(l)
