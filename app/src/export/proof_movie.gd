class_name ProofMovie
extends RefCounted
## The 10-second export proof (PR-06, F11 proof): Kato waves, a crown drops
## onto his head with fx.land, he changes colour, giggles when poked, then
## swaps to the clapper hat, under a slow camera push-in. Everything is driven
## from the frame clock, never from wall time, so a frame renders the same
## however long the device takes to draw it.

const DURATION := 10.0
const FPS := 30
const DROP_HEIGHT := 1.6
const DROP_TIME := 0.45  ## fall time before the hat lands
## Known-answer test tones: 1 kHz, 100 ms, one at each whole second 1..9.
const TONE_HZ := 1000.0
const TONE_LENGTH := 0.1

## Timed events. Hats land at t + DROP_TIME. Sounds are token IDs.
const EVENTS: Array[Dictionary] = [
	{"t": 0.6, "do": "wave", "sound": &"kato.giggle"},
	{"t": 2.6, "do": "drop_hat", "part": "hat_crown"},
	{"t": 5.0, "do": "colour", "index": 2, "sound": &"ui.snap"},
	{"t": 6.2, "do": "react", "sound": &"kato.giggle"},
	{"t": 7.9, "do": "drop_hat", "part": "hat_clapper"},
]

var stage: StudioStage
var frame := -1
var _fired := 0
var _drop_start := -1.0
var _land_at := -1.0
var _landed := true
var _tweens: Array[Tween] = []


static func frame_count() -> int:
	return int(DURATION * FPS)


static func time_of(f: int) -> float:
	return float(f) / FPS


static func tone_times() -> PackedFloat32Array:
	var t := PackedFloat32Array()
	for s in range(1, int(DURATION)):
		t.append(float(s))
	return t


static func is_tone_frame(f: int) -> bool:
	return f > 0 and f % FPS == 0 and f < frame_count()


## Camera path: a slow push-in with a slight orbit, eased at both ends.
static func camera_transform(t: float) -> Transform3D:
	var u := smoothstep(0.0, DURATION, t)
	var pos := Vector3(1.1, 2.0, 7.6).lerp(Vector3(0.45, 1.75, 5.9), u)
	return Transform3D(Basis(), pos).looking_at(StudioStage.KATO_CENTRE + Vector3(0, 0.05, 0))


## Kato's voice position for an event (he stays on his mark).
static func voice_position() -> Vector3:
	return Vector3(0, 1.4, 0)


## Hands the stage to the frame clock: animation, face and effects are
## stepped manually from now on.
func setup(p_stage: StudioStage) -> void:
	stage = p_stage
	var kato := stage.kato
	kato.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	kato.face.set_process(false)
	kato.set_process(false)
	kato.set_hat("")
	kato.start_idle()
	stage.camera.global_transform = camera_transform(0.0)


## Advances the scene to frame `f` (call with 0, 1, 2, ... in order).
func step(f: int) -> void:
	var dt := 0.0 if frame < 0 else time_of(f) - time_of(frame)
	frame = f
	var t := time_of(f)
	while _fired < EVENTS.size() and float(EVENTS[_fired]["t"]) <= t:
		_fire(EVENTS[_fired])
		_fired += 1
	var kato := stage.kato
	kato.anim.advance(dt)
	kato.face._process(dt)
	for tw in _tweens:
		if tw.is_valid():
			tw.custom_step(dt)
	_update_hat(t)
	stage.camera.global_transform = camera_transform(t)


func _fire(e: Dictionary) -> void:
	var kato := stage.kato
	match String(e["do"]):
		"wave":
			kato.wave()
		"react":
			kato.react()
		"colour":
			var colours: Array = kato.catalog.colours
			kato.set_body_colour(PartCatalog.colour_of(colours[int(e["index"]) % colours.size()]))
		"drop_hat":
			var spec := kato.catalog.part("hat", e["part"])
			kato.set_hat(e["part"], PartCatalog.colour_of(spec.get("default_colour", "#" + Tokens.COLOR_BRAND_WHITE.to_html(false))))
			_drop_start = float(e["t"])
			_land_at = _drop_start + DROP_TIME
			_landed = false


func _update_hat(t: float) -> void:
	var kato := stage.kato
	var root := kato.hat_root
	root.position = Vector3.ZERO
	root.scale = Vector3.ONE
	if _drop_start < 0.0:
		return
	if t < _land_at:
		var u := (t - _drop_start) / DROP_TIME
		root.global_position += Vector3.UP * DROP_HEIGHT * (1.0 - u * u)
		return
	var since := t - _land_at
	if not _landed:
		_landed = true
		kato.land()
		var fx := FxLand.spawn(stage, Vector3(0, kato.hat_socket_position().y - 0.02, 0), 0.45)
		if fx.tween != null:
			fx.tween.pause()
			_tweens.append(fx.tween)
	# Squash and settle: a damped spring, matching the live fx.land squash.
	var s := 1.0 - 0.22 * exp(-7.0 * since) * cos(17.0 * since)
	root.scale = Vector3(1.0 / sqrt(maxf(0.3, s)), s, 1.0 / sqrt(maxf(0.3, s)))


## Mixes this movie's soundtrack (or, for tests, only the test tones).
func mix(test_tones: bool) -> OfflineMixer:
	var mixer := OfflineMixer.new(DURATION)
	if test_tones:
		for t in tone_times():
			mixer.add_tone(t, TONE_LENGTH, TONE_HZ, 0.5)
		return mixer
	for e in EVENTS:
		var sounds: Array[Dictionary] = []
		if e.has("sound"):
			sounds.append({"id": e["sound"], "t": float(e["t"])})
		if e["do"] == "drop_hat":
			sounds.append({"id": &"ui.land", "t": float(e["t"]) + DROP_TIME})
		for s in sounds:
			var stream := load(Sfx.file_for(s["id"])) as AudioStreamWAV
			var g: Vector2
			if String(s["id"]).begins_with("kato.") or s["id"] == &"ui.land":
				g = OfflineMixer.stage_gains(camera_transform(s["t"]), voice_position())
			else:
				g = OfflineMixer.centre_gains(Sfx.interface_volume)
			mixer.add_stream(stream, s["t"], g)
	return mixer
