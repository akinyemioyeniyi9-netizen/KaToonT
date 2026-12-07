class_name KuiButton
extends Button
## KUI primary and secondary button (KAT-004 actions group).
## Press scales to 0.9 on spring.snap and releases on spring.bounce.
## Sound and haptic are requested through the `feedback` signal so the brand
## runtime (PR-09) plays them; this component never names a sound file.
## With `glow` on, a press also blooms a soft lavender halo that fades out; a
## light change rather than motion, so it stays under reduced motion.

signal feedback(sound: StringName, haptic: StringName)

enum Style { PRIMARY, SECONDARY }

@export var style: Style = Style.PRIMARY:
	set(value):
		style = value
		theme_type_variation = &"KuiPrimary" if value == Style.PRIMARY else &"KuiSecondary"

## Soft halo on press (used by Say hello).
@export var glow := false
## How far a press scales the button (Tokens.MOTION_PRESS_SCALE by default).
@export var press_scale := Tokens.MOTION_PRESS_SCALE

const GLOW_SECONDS := 0.6
const GLOW_SIZE := 16
const GLOW_ALPHA := 0.55
const GLOW_STATES: Array[StringName] = [&"normal", &"hover", &"pressed"]

## 1 at the press, easing to 0 over GLOW_SECONDS. Read by tests.
var glow_amount := 0.0

var _scale_spring: Spring = Spring.from_token(&"spring.snap", 1.0)
var _scaling := false
var _glow_boxes: Dictionary = {}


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
	_animate_to(press_scale, &"spring.snap")
	if glow:
		_start_glow()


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
	_scaling = true
	set_process(true)


func _start_glow() -> void:
	if _glow_boxes.is_empty():
		for st in GLOW_STATES:
			var base := get_theme_stylebox(st) as StyleBoxFlat
			if base == null:
				continue
			var sb := base.duplicate() as StyleBoxFlat
			sb.shadow_size = GLOW_SIZE
			_glow_boxes[st] = sb
			add_theme_stylebox_override(st, sb)
	glow_amount = 1.0
	_apply_glow()
	set_process(true)


func _apply_glow() -> void:
	var c := Tokens.COLOR_BRAND_LAVENDER
	c.a = GLOW_ALPHA * glow_amount
	for sb: StyleBoxFlat in _glow_boxes.values():
		sb.shadow_color = c


func _end_glow() -> void:
	glow_amount = 0.0
	for st: StringName in _glow_boxes:
		remove_theme_stylebox_override(st)
	_glow_boxes.clear()


func _process(delta: float) -> void:
	if _scaling:
		var value := _scale_spring.step(delta)
		scale = Vector2(value, value)
		if _scale_spring.is_settled():
			_scale_spring.snap_to(_scale_spring.target)
			scale = Vector2(_scale_spring.target, _scale_spring.target)
			_scaling = false
	if not _glow_boxes.is_empty():
		# Ease out: quick bloom, slow fade.
		glow_amount = maxf(0.0, glow_amount - delta / GLOW_SECONDS)
		if glow_amount <= 0.0:
			_end_glow()
		else:
			var e := glow_amount * glow_amount * (3.0 - 2.0 * glow_amount)
			var c := Tokens.COLOR_BRAND_LAVENDER
			c.a = GLOW_ALPHA * e
			for sb: StyleBoxFlat in _glow_boxes.values():
				sb.shadow_color = c
	if not _scaling and _glow_boxes.is_empty():
		set_process(false)
