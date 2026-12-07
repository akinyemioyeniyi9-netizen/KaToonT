class_name Haptics
extends Node
## Haptic patterns from the tokens (KAT-004 haptic system): on, off, on... in
## milliseconds. Uses the engine's handheld vibration (Android VibrationEffect,
## iOS Core Haptics). Never continuous, never the only cue: every caller also
## shows the event on screen. PR-09 adds richer native patterns.

static var enabled: bool = true

## Last pattern requested, for tests and the debug overlay.
var last_played: StringName = &""


## Converts a token pattern into [start_ms, duration_ms] pulses.
static func schedule(pattern: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var t := 0
	for i in pattern.size():
		var ms := int(pattern[i])
		if i % 2 == 0:
			out.append(Vector2i(t, ms))
		t += ms
	return out


func play(id: StringName, strength: float = 0.6) -> bool:
	if not enabled or id == &"none" or not Tokens.HAPTICS.has(id):
		return false
	last_played = id
	var pulses := schedule(Tokens.HAPTICS[id])
	_run(pulses, clampf(strength, 0.1, 1.0))
	return true


func _run(pulses: Array[Vector2i], amplitude: float) -> void:
	var elapsed := 0
	for p in pulses:
		if p.x > elapsed:
			await get_tree().create_timer((p.x - elapsed) / 1000.0).timeout
			elapsed = p.x
		if OS.has_feature("mobile"):
			Input.vibrate_handheld(p.y, amplitude)
