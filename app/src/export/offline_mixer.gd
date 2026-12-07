class_name OfflineMixer
extends RefCounted
## Offline audio mix for movie export (PR-06, KAT-D22). Export renders frames
## faster or slower than real time, so the live AudioServer mix cannot be
## captured in sync. Instead every timed sound is mixed here, sample-exact,
## with the same rules as the live stage (app/src/brand/sfx.gd): stage sounds
## get inverse-distance attenuation (5 m unit size, never louder than 0 dB)
## and constant-power panning from the camera's point of view; interface
## sounds are centred at the interface volume. A hard ceiling at -1 dBFS
## stands in for the Master bus limiter.

const SAMPLE_RATE := 48000
const CHANNELS := 2
const CEILING_DB := -1.0
const RELEASE_S := 0.05

var frames: int
var _buf := PackedFloat32Array()


func _init(duration_s: float) -> void:
	frames = int(round(duration_s * SAMPLE_RATE))
	_buf.resize(frames * CHANNELS)


## Left and right gains for a stage sound at `source` heard from `listener`
## (the camera). Mirrors Sfx.make_stage_voice: unit size 5 m, max 0 dB.
static func stage_gains(listener: Transform3D, source: Vector3, unit_size: float = 5.0) -> Vector2:
	var local := listener.affine_inverse() * source
	var dist := maxf(local.length(), 0.001)
	var gain := minf(1.0, 1.0 / (dist / unit_size))
	var pan := clampf(local.x / dist, -1.0, 1.0)  # -1 left, +1 right
	var theta := (pan + 1.0) * PI / 4.0
	# Constant power, normalised so a centred sound keeps unity gain.
	return Vector2(cos(theta), sin(theta)) * sqrt(2.0) * gain


static func centre_gains(volume: float) -> Vector2:
	return Vector2(volume, volume)


## Adds a 16-bit PCM AudioStreamWAV starting at `at_s`. Returns false if the
## stream is not uncompressed 16-bit PCM (audio imports use compress/mode=0).
func add_stream(stream: AudioStreamWAV, at_s: float, gains: Vector2) -> bool:
	if stream == null or stream.format != AudioStreamWAV.FORMAT_16_BITS:
		return false
	var data := stream.data
	var ch := 2 if stream.stereo else 1
	var src_frames := data.size() / (2 * ch)
	var ratio := float(stream.mix_rate) / SAMPLE_RATE
	var start := int(round(at_s * SAMPLE_RATE))
	var out_frames := int(floor((src_frames - 1) / ratio)) + 1
	for i in out_frames:
		var dst := start + i
		if dst < 0:
			continue
		if dst >= frames:
			break
		var pos := i * ratio
		var i0 := int(pos)
		var f := pos - i0
		var i1 := mini(i0 + 1, src_frames - 1)
		for c in CHANNELS:
			var sc := mini(c, ch - 1)
			var a := data.decode_s16((i0 * ch + sc) * 2) / 32768.0
			var b := data.decode_s16((i1 * ch + sc) * 2) / 32768.0
			_buf[dst * CHANNELS + c] += (a + (b - a) * f) * gains[c]
	return true


## Adds a sine tone burst with 2 ms fades (test tones for known-answer tests).
func add_tone(at_s: float, length_s: float, freq_hz: float, amplitude: float) -> void:
	var start := int(round(at_s * SAMPLE_RATE))
	var n := int(round(length_s * SAMPLE_RATE))
	var fade := int(0.002 * SAMPLE_RATE)
	for i in n:
		var dst := start + i
		if dst < 0 or dst >= frames:
			continue
		var env := minf(1.0, minf(float(i) / fade, float(n - 1 - i) / fade))
		var s := sin(TAU * freq_hz * i / SAMPLE_RATE) * amplitude * env
		for c in CHANNELS:
			_buf[dst * CHANNELS + c] += s


func peak() -> float:
	var p := 0.0
	for s in _buf:
		p = maxf(p, absf(s))
	return p


## Interleaved signed 16-bit little-endian PCM, limited to the ceiling.
func to_pcm16() -> PackedByteArray:
	var ceiling := db_to_linear(CEILING_DB)
	var release := exp(-1.0 / (RELEASE_S * SAMPLE_RATE))
	var gain := 1.0
	var out := PackedByteArray()
	out.resize(_buf.size() * 2)
	for i in frames:
		var l := _buf[i * 2]
		var r := _buf[i * 2 + 1]
		var need := ceiling / maxf(maxf(absf(l), absf(r)), ceiling)
		gain = need if need < gain else need + (gain - need) * release
		out.encode_s16(i * 4, int(clampf(l * gain, -ceiling, ceiling) * 32767.0))
		out.encode_s16(i * 4 + 2, int(clampf(r * gain, -ceiling, ceiling) * 32767.0))
	return out
