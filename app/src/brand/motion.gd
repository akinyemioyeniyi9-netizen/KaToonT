class_name Motion
extends RefCounted
## Interface motion for state changes, each with its quiet twin (KAT-004 motion
## rules and Tokens.STATES). `apply` returns the name of what ran so tests and
## the debug overlay can see it: "bounce", "wobble", "pulse", "fade", "none".
## Quiet twin (Reduce Motion): nothing moves; invalid fades back, the rest are
## static (the state is still shown by its style).

static func apply(c: Control, state: StringName) -> StringName:
	match state:
		&"selected", &"dropped", &"success":
			return bounce(c)
		&"invalid", &"error":
			return wobble(c)
		&"validTarget":
			return pulse(c)
	return &"none"


static func bounce(c: Control) -> StringName:
	if BrandSettings.reduced_motion:
		return &"none"
	c.pivot_offset = c.size / 2.0
	var t := c.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(c, "scale", Vector2.ONE * 1.12, Tokens.DURATION_SELECTION_MAX / 2.0)
	t.tween_property(c, "scale", Vector2.ONE, Tokens.DURATION_SELECTION_MAX)
	return &"bounce"


static func wobble(c: Control) -> StringName:
	if BrandSettings.reduced_motion:
		# Fade back: dim and return, no sideways movement.
		var f := c.create_tween()
		f.tween_property(c, "modulate:a", 0.5, Tokens.DURATION_TAP_MAX)
		f.tween_property(c, "modulate:a", 1.0, Tokens.DURATION_SELECTION_MAX)
		return &"fade"
	var x := c.position.x
	var t := c.create_tween()
	for dx in [10.0, -8.0, 5.0, 0.0]:
		t.tween_property(c, "position:x", x + dx, 0.06)
	return &"wobble"


static func pulse(c: Control) -> StringName:
	if BrandSettings.reduced_motion:
		return &"none"  # static glow comes from the focused or target style
	c.pivot_offset = c.size / 2.0
	var t := c.create_tween()
	t.tween_property(c, "scale", Vector2.ONE * 1.06, Tokens.DURATION_SELECTION_MAX)
	t.tween_property(c, "scale", Vector2.ONE, Tokens.DURATION_SELECTION_MAX)
	return &"pulse"
