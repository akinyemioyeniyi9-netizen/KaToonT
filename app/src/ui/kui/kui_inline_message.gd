class_name KuiInlineMessage
extends PanelContainer
## Inline message (KAT-004 feedback): info, success or error, always with a
## word prefix so the kind is not shown by colour alone, and always a polite
## live region. Errors say what happened and give a retry button if asked.

signal retry
signal feedback(state: StringName)

enum Kind { INFO, SUCCESS, ERROR }

var kind := Kind.INFO
var _label: Label
var _retry: Button


func setup(p_kind: Kind, message: String, test_id: String, retry_label := "") -> void:
	kind = p_kind
	var prefix := ["Note", "Done", "Problem"][kind] as String
	var spoken := "%s: %s" % [prefix, message]
	var fill := Tokens.COLOR_BRAND_INK_PANEL
	var edge := Tokens.COLOR_SEMANTIC_ERROR_DARK if kind == Kind.ERROR else (Tokens.COLOR_SEMANTIC_SUCCESS_DARK if kind == Kind.SUCCESS else Tokens.COLOR_BRAND_LAVENDER)
	add_theme_stylebox_override(&"panel", KuiTheme.box(fill, Tokens.RADIUS_MEDIUM, edge, 2))
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", Tokens.SPACE_3)
	add_child(row)
	_label = Label.new()
	_label.text = spoken
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.add_theme_font_size_override(&"font_size", Kui.body_size())
	_label.add_theme_color_override(&"font_color", Tokens.COLOR_BRAND_PAPER)
	row.add_child(_label)
	Kui.identify(self, spoken, test_id)
	accessibility_live = AccessibilityServer.LIVE_POLITE
	if retry_label != "":
		_retry = Button.new()
		_retry.text = retry_label
		Kui.style_choice(_retry)
		Kui.identify(_retry, retry_label, test_id + ".retry")
		_retry.pressed.connect(func() -> void: retry.emit())
		row.add_child(_retry)
	feedback.emit(&"error" if kind == Kind.ERROR else (&"success" if kind == Kind.SUCCESS else &"default"))


func message() -> String:
	return _label.text
