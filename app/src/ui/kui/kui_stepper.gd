class_name KuiStepper
extends HBoxContainer
## Whole-number stepper with minus and plus buttons (KAT-004 actions). The
## value is a live region, so a screen reader says each new number.

signal feedback(state: StringName)
signal value_changed(value: int)

var value := 0
## Shown number = offset + value * unit, then suffix (e.g. 100 + 2 * 5 + "%" shows 110%).
var unit := 1
var offset := 0
var suffix := ""
var min_value := 0
var max_value := 10
var _minus: Button
var _plus: Button
var _label: Label
var _name := ""


func setup(spoken_name: String, test_id: String, p_min: int, p_max: int, start: int) -> void:
	_name = spoken_name
	min_value = p_min
	max_value = p_max
	add_theme_constant_override(&"separation", Tokens.TOUCH_GAP)
	Kui.identify(self, spoken_name, test_id)
	_minus = _step_button("−", "Less %s" % spoken_name, test_id + ".minus", -1)
	_label = Label.new()
	_label.custom_minimum_size.x = Kui.touch().x
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override(&"font_size", Kui.body_size())
	_label.accessibility_live = AccessibilityServer.LIVE_POLITE
	add_child(_label)
	_plus = _step_button("+", "More %s" % spoken_name, test_id + ".plus", 1)
	set_value(start, false)


func _step_button(glyph: String, spoken: String, test_id: String, delta: int) -> Button:
	var b := Button.new()
	b.text = glyph
	Kui.style_choice(b)
	Kui.identify(b, spoken, test_id)
	b.pressed.connect(func() -> void: set_value(value + delta))
	add_child(b)
	return b


func set_value(v: int, announce := true) -> void:
	var clamped := clampi(v, min_value, max_value)
	var moved := clamped != value
	value = clamped
	var shown := "%d%s" % [offset + value * unit, suffix]
	_label.text = shown
	_label.accessibility_name = "%s: %s" % [_name, shown]
	_minus.disabled = value <= min_value
	_plus.disabled = value >= max_value
	if announce and moved:
		feedback.emit(&"selected")
		value_changed.emit(value)
