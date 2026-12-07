class_name NativeMp4Sink
extends MovieSink
## MP4 through the platform encoder (iOS AVAssetWriter, Android MediaCodec
## and MediaMuxer): H.264 video, 48 kHz stereo AAC audio.

const BITRATE_720P := 6_000_000

var _enc: Object


func begin(path: String, size: Vector2i, fps: int, sample_rate: int) -> bool:
	if not native_available():
		error = "The movie encoder is not in this build."
		return false
	_enc = ClassDB.instantiate(NATIVE_CLASS)
	var dir := path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	var ok: bool = _enc.call("begin", ProjectSettings.globalize_path(path), size.x, size.y, fps, sample_rate, 2, BITRATE_720P)
	if not ok:
		error = String(_enc.call("last_error"))
	return ok


func push_audio(pcm16_stereo: PackedByteArray) -> bool:
	return _check(_enc.call("push_audio", pcm16_stereo))


func push_frame(rgba: Image, index: int) -> bool:
	return _check(_enc.call("push_video_frame", rgba.get_data(), index))


func finish() -> bool:
	return _check(_enc.call("finish"))


func cancel() -> void:
	if _enc != null:
		_enc.call("cancel")


func _check(ok: bool) -> bool:
	if not ok:
		error = String(_enc.call("last_error"))
	return ok
