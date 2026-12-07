class_name KuiEmptyState
extends VBoxContainer
## Empty state (KAT-004 content): a title, one sentence of help and one clear
## action. Never a dead end.

signal action

var _button: Button


func setup(title: String, help: String, action_label: String, test_id: String) -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override(&"separation", Tokens.SPACE_3)
	Kui.identify(self, "%s. %s" % [title, help], test_id)
	var t := Label.new()
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override(&"font_size", Tokens.FONT_SIZE_SECTION)
	t.add_theme_color_override(&"font_color", Tokens.COLOR_BRAND_PAPER)
	add_child(t)
	var h := Label.new()
	h.text = help
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override(&"font_size", Kui.body_size())
	h.add_theme_color_override(&"font_color", Tokens.COLOR_THEME_DARK_TEXT_SECONDARY)
	add_child(h)
	_button = KuiButton.new()
	_button.text = action_label
	Kui.identify(_button, action_label, test_id + ".action")
	_button.pressed.connect(func() -> void: action.emit())
	add_child(_button)
