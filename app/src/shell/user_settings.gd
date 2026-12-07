class_name UserSettings
extends RefCounted
## The person's settings (PR-11): mode, sound, vibration, reduce motion and
## Kato's hello voice. Kept as one small JSON file in app-private storage,
## written atomically (temp file, then rename) so a crash never leaves half a
## file. Settings never touch
## projects: changing mode only changes what is shown (KAT-R10).

const FILE := "settings.json"
const VERSION := 1

var mode := BrandSettings.Mode.EXPLORER
var sound := true
var haptics := true
var reduce_motion := false  ## the person's own choice; the system setting also counts
var hello_voice := 0  ## which of Kato's "hi!" takes plays (Sfx.HELLO_VOICES)

var root: String
var ops: FileOps


func _init(p_root: String = "user://settings", p_ops: FileOps = null) -> void:
	root = p_root
	ops = p_ops if p_ops != null else FileOps.new()


func to_dict() -> Dictionary:
	return {"schemaVersion": VERSION, "mode": int(mode), "sound": sound, "haptics": haptics, "reduce_motion": reduce_motion, "hello_voice": hello_voice}


## Reads and validates; anything unknown or out of range falls back to the default.
func load_file() -> bool:
	var text := ops.read_text(root.path_join(FILE))
	if text == "":
		return false
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var m: Variant = data.get("mode")
	if typeof(m) in [TYPE_INT, TYPE_FLOAT] and int(m) >= 0 and int(m) < BrandSettings.Mode.size():
		mode = int(m) as BrandSettings.Mode
	for key in ["sound", "haptics", "reduce_motion"]:
		if typeof(data.get(key)) == TYPE_BOOL:
			set(key, data[key])
	var v: Variant = data.get("hello_voice")
	if typeof(v) in [TYPE_INT, TYPE_FLOAT] and int(v) >= 0 and int(v) < Sfx.HELLO_VOICES.size():
		hello_voice = int(v)
	return true


## Returns "" on success or a reason. The old file stays if anything fails.
func save() -> String:
	var err := ops.make_dir(root)
	if err != OK:
		return "cannot create folder (%d)" % err
	var tmp := root.path_join(FILE + ".tmp")
	err = ops.write_flushed(tmp, JSON.stringify(to_dict()))
	if err != OK:
		return "cannot write (%d)" % err
	err = ops.rename(tmp, root.path_join(FILE))
	return "" if err == OK else "cannot finish saving (%d)" % err


## Puts the settings into effect: mode, sound, vibration and motion.
func apply() -> void:
	BrandSettings.mode = mode
	Sfx.enabled = sound
	Sfx.hello_voice = hello_voice
	Haptics.enabled = haptics
	BrandSettings.reduced_motion = reduce_motion
	A11y.apply_system_preferences()  # the system setting can only add to it
