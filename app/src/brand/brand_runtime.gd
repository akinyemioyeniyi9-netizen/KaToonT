class_name BrandRuntime
extends Node
## Brand runtime (PR-09): turns a UI state into its feedback recipe (look,
## spring, sound, haptic, quiet twin) from the KAT-004 state contract in
## Tokens.STATES, and plays it. Components ask for a state; they never name a
## sound file, haptic pattern or motion. Quiet twin: with Reduce Motion on, the
## recipe's motion is the token's `reduced_motion` entry; sound and haptic stay
## (separate switches, PR-30 adds Quiet ears).

signal played(state: StringName, recipe: Dictionary)

var sfx: Sfx
var haptics: Haptics


func _ready() -> void:
	sfx = Sfx.new()
	add_child(sfx)
	haptics = Haptics.new()
	add_child(haptics)
	sync_system()


## Reads the system Reduce Motion setting. Call again when the app resumes.
func sync_system() -> bool:
	return A11y.apply_system_preferences()


## The effective recipe for a state; unknown states fall back to "default".
static func recipe(state: StringName) -> Dictionary:
	var spec: Dictionary = Tokens.STATES.get(state, Tokens.STATES[&"default"])
	var quiet := BrandSettings.reduced_motion
	return {
		"state": state if Tokens.STATES.has(state) else &"default",
		"sound": spec["sound"],
		"haptic": spec["haptic"],
		"motion": spec["reduced_motion"] if quiet else spec["motion"],
		"quiet": quiet,
	}


## Plays the sound and haptic for `state` and, if `target` is given, its motion.
## Returns the recipe that was used.
func play_state(state: StringName, target: Control = null, strength: float = 0.5) -> Dictionary:
	var r := recipe(state)
	sfx.play_ui(r["sound"])
	haptics.play(r["haptic"], strength)
	if target != null:
		r["applied"] = Motion.apply(target, state)
	played.emit(r["state"], r)
	return r
