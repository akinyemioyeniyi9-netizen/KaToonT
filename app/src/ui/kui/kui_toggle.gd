class_name KuiToggle
extends Button
## On/off switch (KAT-004 actions). The state is spoken ("On" or "Off") and
## shown as words as well as the outline, never colour alone. Emits `feedback`
## with the state contract name so the brand runtime plays its sound and haptic.

signal feedback(state: StringName)
signal changed(on: bool)

@export var label: String = "":
	set(v):
		label = v
		_refresh()


func _init() -> void:
	toggle_mode = true  # in _init so the state can be set before the node enters the tree


func _ready() -> void:
	Kui.style_choice(self)
	toggled.connect(func(on: bool) -> void:
		_refresh()
		feedback.emit(&"selected")
		changed.emit(on))
	_refresh()


func _refresh() -> void:
	text = "%s: %s" % [label, "On" if button_pressed else "Off"]
	accessibility_name = label
	accessibility_description = "On" if button_pressed else "Off"


## Sets the state without emitting (for loading saved settings).
func set_on(on: bool) -> void:
	set_pressed_no_signal(on)
	_refresh()
