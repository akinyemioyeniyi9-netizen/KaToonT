class_name KuiNavItem
extends Button
## One item of a KUI V2 tool rail or tab bar: line icon plus label. Selected
## items get the gold frame of the concept images, and are also announced as
## selected (pressed), so the state never relies on colour alone.

signal feedback(state: StringName)

enum Layout { ROW, STACK, ICON }

var id: StringName
var layout := Layout.ROW
var _icon: KuiLineIcon
var _label: Label


static func make(item_id: StringName, label_text: String, icon_name: StringName, item_layout: Layout) -> KuiNavItem:
	var n := KuiNavItem.new()
	n.id = item_id
	n.layout = item_layout
	n._build(label_text, icon_name)
	return n


func _init() -> void:
	toggle_mode = true
	focus_mode = Control.FOCUS_ALL


func _build(label_text: String, icon_name: StringName) -> void:
	Kui.identify(self, label_text, "nav.%s" % id)
	var box: BoxContainer = VBoxContainer.new() if layout == Layout.STACK else HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_BEGIN if layout == Layout.ROW else BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", Tokens.SPACE_1 if layout == Layout.STACK else Tokens.SPACE_3)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if layout == Layout.ROW:
		box.offset_left = Tokens.SPACE_4
	var px := 26.0 if layout == Layout.ICON else 22.0
	_icon = KuiLineIcon.make(icon_name, px)
	_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_icon)
	if layout != Layout.ICON:
		_label = Label.new()
		_label.text = label_text
		_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_label.add_theme_font_override(&"font", BrandFonts.display_semibold())
		_label.add_theme_font_size_override(&"font_size", Tokens.FONT_SIZE_CAPTION if layout == Layout.STACK else Tokens.FONT_SIZE_LABEL)
		_label.add_theme_color_override(&"font_color", Tokens.COLOR_LOGO_PEARL)
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if layout == Layout.STACK else HORIZONTAL_ALIGNMENT_LEFT
		box.add_child(_label)
	add_child(box)
	var m := float(Tokens.TOUCH_MIN)
	match layout:
		Layout.ROW:
			custom_minimum_size = Vector2(m * 2.6, m)
		Layout.STACK:
			custom_minimum_size = Vector2(m * 1.3, m * 1.25)
		Layout.ICON:
			custom_minimum_size = Vector2(m, m)
	var idle := KuiTheme.box(KuiTheme.fade(Tokens.COLOR_STUDIO_CONTROL, 0.0), Tokens.RADIUS_MEDIUM)
	var hover := KuiTheme.box(KuiTheme.fade(Tokens.COLOR_STUDIO_CONTROL, 0.6), Tokens.RADIUS_MEDIUM)
	var on := KuiTheme.box(KuiTheme.fade(Tokens.COLOR_LOGO_VIOLET, 0.35), Tokens.RADIUS_MEDIUM, Tokens.COLOR_LOGO_GOLD, 2)
	on.shadow_color = KuiTheme.fade(Tokens.COLOR_LOGO_GOLD, 0.25)
	on.shadow_size = 8
	add_theme_stylebox_override(&"normal", idle)
	add_theme_stylebox_override(&"disabled", idle)
	add_theme_stylebox_override(&"hover", hover)
	add_theme_stylebox_override(&"pressed", on)
	add_theme_stylebox_override(&"hover_pressed", on)
	add_theme_stylebox_override(&"focus", KuiTheme.focus_ring())
	toggled.connect(func(is_on: bool) -> void:
		_tint()
		if is_on:
			feedback.emit(&"selected"))
	_tint()


func _tint() -> void:
	var c := Tokens.COLOR_LOGO_GOLD if button_pressed and layout != Layout.ROW else Tokens.COLOR_LOGO_PEARL
	_icon.colour = c
	if _label != null:
		_label.add_theme_color_override(&"font_color", c)
	accessibility_description = "Selected" if button_pressed else ""


func set_selected(on: bool) -> void:
	set_pressed_no_signal(on)
	_tint()
