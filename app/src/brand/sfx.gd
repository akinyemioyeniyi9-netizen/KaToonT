class_name Sfx
extends Node
## Proof sound runtime (PR-05; the full brand runtime is PR-09). Plays sounds
## by token ID only. Interface sounds are centred and dry on the Interface bus;
## stage sounds are positioned in 3D on the Stage bus (KAT-004 spatial audio).
## A hard limiter on Master keeps true peaks under -1 dBFS (KAT-004 mix rules).

const AUDIO_DIR := "res://assets/audio/"
const UI_VOICES := 6
## ui.tap pitch varies between A5, F#5 and B5 so repeats never grate.
const TAP_PITCHES: Array[float] = [1.0, 0.8409, 1.1225]

static var enabled: bool = true
static var interface_volume: float = 0.6  ## KAT-004 default: on at 60%
## Kato's "hi!" greeting comes in three takes; the person picks one in Settings.
const HELLO_VOICES: Array[StringName] = [&"kato.hello.bright", &"kato.hello.bouncy", &"kato.hello.warm"]
static var hello_voice: int = 0


## The greeting the person picked (Settings > Kato's hello).
static func hello_id() -> StringName:
	return HELLO_VOICES[clampi(hello_voice, 0, HELLO_VOICES.size() - 1)]

var _streams: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _tap_index := 0


static func file_for(id: StringName) -> String:
	return AUDIO_DIR + String(id).replace(".", "_") + ".wav"


static func ensure_buses() -> void:
	var master := AudioServer.get_bus_index(&"Master")
	var has_limiter := false
	for i in AudioServer.get_bus_effect_count(master):
		if AudioServer.get_bus_effect(master, i) is AudioEffectHardLimiter:
			has_limiter = true
	if not has_limiter:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(master, limiter)
	for bus: StringName in [&"Interface", &"Stage"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus)
			AudioServer.set_bus_send(idx, &"Master")
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(&"Interface"), linear_to_db(interface_volume))


func _ready() -> void:
	ensure_buses()
	for id: StringName in Tokens.SOUNDS:
		var path := file_for(id)
		if ResourceLoader.exists(path):
			_streams[id] = load(path)
	for i in UI_VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = &"Interface"
		add_child(p)
		_voices.append(p)


func has_sound(id: StringName) -> bool:
	return _streams.has(id)


## Interface sound: centred, dry. Returns false if muted or unknown.
func play_ui(id: StringName) -> bool:
	if not enabled or id == &"none" or not _streams.has(id):
		return false
	var p := _voices[_next]
	_next = (_next + 1) % _voices.size()
	p.stream = _streams[id]
	p.pitch_scale = 1.0
	if id == &"ui.tap":
		p.pitch_scale = TAP_PITCHES[_tap_index]
		_tap_index = (_tap_index + 1) % TAP_PITCHES.size()
	p.play()
	return true


## Stage sound: plays from `player`, a 3D voice attached to a character.
func play_at(id: StringName, player: AudioStreamPlayer3D) -> bool:
	if not enabled or not _streams.has(id) or player == null:
		return false
	player.stream = _streams[id]
	player.play()
	return true


## A 3D voice with the KaToonT spatial limits: pans with position and gets
## quieter with distance, but never inaudible and never muffled.
static func make_stage_voice() -> AudioStreamPlayer3D:
	var v := AudioStreamPlayer3D.new()
	v.bus = &"Stage"
	v.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	v.unit_size = 5.0
	v.max_db = 0.0
	v.max_distance = 0.0  ## no cut-off: distant sounds stay audible
	v.panning_strength = 1.0
	v.attenuation_filter_cutoff_hz = 20500.0  ## no distance muffling
	v.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	return v
