class_name KuiSegmented
extends HBoxContainer
## Pick one of a few options (KAT-004 actions). Each segment is a named radio
## button; the chosen one is outlined in the mode colour and says "Selected".

signal feedback(state: StringName)
signal chosen(index: int, value: String)

var index := 0
var _group := ButtonGroup.new()
var _buttons: Array[Button] = []


func setup(group_name: String, options: Array[String], test_id: String, start := 0) -> void:
	add_theme_constant_override(&"separation", Tokens.TOUCH_GAP)
	Kui.identify(self, group_name, test_id)
	for i in options.size():
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = _group
		b.text = options[i]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		Kui.style_choice(b)
		Kui.identify(b, "%s: %s" % [group_name, options[i]], "%s.%d" % [test_id, i])
		b.pressed.connect(_on_pressed.bind(i))
		add_child(b)
		_buttons.append(b)
	select(start, false)


func select(i: int, announce := true) -> void:
	index = clampi(i, 0, _buttons.size() - 1)
	for j in _buttons.size():
		_buttons[j].set_pressed_no_signal(j == index)
		_buttons[j].accessibility_description = "Selected" if j == index else ""
	if announce:
		feedback.emit(&"selected")
		chosen.emit(index, _buttons[index].text)


func _on_pressed(i: int) -> void:
	select(i)


func button(i: int) -> Button:
	return _buttons[i]
