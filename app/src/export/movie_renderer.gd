class_name MovieRenderer
extends Node
## Offscreen movie render (PR-06, F11 proof). Builds its own SubViewport and
## stage, so the screen the child is using is not touched, mixes the
## soundtrack offline, then draws the proof movie frame by frame from the
## frame clock and hands each frame to a MovieSink.

signal progress(done: int, total: int)

## 720p portrait, the export size KAT-002 F11 sets for every tier.
const SIZE_720P := Vector2i(720, 1280)

var size := SIZE_720P
var test_pattern := false  ## frame markers and test tones instead of sounds
var max_frames := -1  ## for tests: stop early
var catalog: PartCatalog

var _viewport: SubViewport
var _cancelled := false


func cancel() -> void:
	_cancelled = true


## Renders the proof movie into `sink` at `path`. Returns a result
## dictionary: ok, frames, seconds, error.
func render(sink: MovieSink, path: String) -> Dictionary:
	var started := Time.get_ticks_msec()
	_cancelled = false
	_viewport = SubViewport.new()
	_viewport.size = size
	_viewport.own_world_3d = true
	_viewport.audio_listener_enable_3d = false
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	var stage := StudioStage.new(KatoView.new(catalog if catalog != null else PartCatalog.load_default()))
	_viewport.add_child(stage)
	var movie := ProofMovie.new()
	movie.setup(stage)

	var total := ProofMovie.frame_count() if max_frames < 0 else mini(max_frames, ProofMovie.frame_count())
	var result := {"ok": false, "frames": 0, "seconds": 0.0, "error": ""}
	if not sink.begin(path, size, ProofMovie.FPS, OfflineMixer.SAMPLE_RATE):
		result["error"] = sink.error
		_viewport.queue_free()
		return result
	if not sink.push_audio(movie.mix(test_pattern).to_pcm16()):
		result["error"] = "audio: " + sink.error
		sink.cancel()
		_viewport.queue_free()
		return result
	for f in total:
		if _cancelled:
			sink.cancel()
			result["error"] = "cancelled"
			_viewport.queue_free()
			return result
		movie.step(f)
		_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var img := _viewport.get_texture().get_image()
		if img == null or img.is_empty():
			img = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)  # headless
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		if test_pattern:
			FrameMarker.stamp(img, f, ProofMovie.is_tone_frame(f))
		if not sink.push_frame(img, f):
			result["error"] = "frame %d: %s" % [f, sink.error]
			sink.cancel()
			_viewport.queue_free()
			return result
		result["frames"] = f + 1
		progress.emit(f + 1, total)
	result["ok"] = sink.finish()
	if not result["ok"]:
		result["error"] = sink.error
	result["seconds"] = (Time.get_ticks_msec() - started) / 1000.0
	_viewport.queue_free()
	return result
