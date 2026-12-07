class_name KuiButton
extends Button
## KUI primary and secondary button (KAT-004 actions group).
## Press scales to 0.9 on spring.snap and releases on spring.bounce.
## Sound and haptic are requested through the `feedback` signal so the brand
## runtime (PR-09) plays them; this component never names a sound file.

signal feedback(sound: StringName, haptic: StringName)

enum Style { PRIMARY, SECONDARY }

@export var style: Style = Style.PRIMARY:
	set(value):
		style = value
		theme_type_variation = &"KuiPrimary" if value == Style.PRIMARY else &"KuiSecondary"

var _scale_spring: Spring = Spring.from_token(&"spring.snap", 1.0)


func _ready() -> void:
	theme_type_variation = &"KuiPrimary" if style == Style.PRIMARY else &"KuiSecondary"
	custom_minimum_size.y = maxf(custom_minimum_size.y, BrandSettings.min_touch())
	custom_minimum_size.x = maxf(custom_minimum_size.x, BrandSettings.min_touch())
	pivot_offset = size / 2.0
	resized.connect(func() -> void: pivot_offset = size / 2.0)
	button_down.connect(_on_down)
	button_up.connect(_on_up)
	set_process(false)


func _on_down() -> void:
	var spec: Dictionary = Tokens.STATES[&"pressed"]
	feedback.emit(spec["sound"], spec["haptic"])
	_animate_to(Tokens.MOTION_PRESS_SCALE, &"spring.snap")


func _on_up() -> void:
	_animate_to(1.0, &"spring.bounce")


func _animate_to(target: float, token: StringName) -> void:
	if BrandSettings.reduced_motion:
		# Quiet twin: no motion, state still readable through the pressed style.
		_scale_spring.snap_to(1.0)
		scale = Vector2.ONE
		return
	var current := _scale_spring.position
	var spec: Dictionary = Tokens.SPRINGS[token]
	_scale_spring.stiffness = spec["stiffness"]
	_scale_spring.damping_ratio = spec["damping_ratio"]
	_scale_spring.position = current
	_scale_spring.target = target
	set_process(true)


func _process(delta: float) -> void:
	var value := _scale_spring.step(delta)
	scale = Vector2(value, value)
	if _scale_spring.is_settled():
		_scale_spring.snap_to(_scale_spring.target)
		scale = Vector2(_scale_spring.target, _scale_spring.target)
		set_process(false)
