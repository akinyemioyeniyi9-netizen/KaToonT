class_name MovieSink
extends RefCounted
## Where rendered frames and the mixed soundtrack go. On iOS and Android the
## native encoder (KaToonTMedia, from the katoont_native GDExtension) writes
## an H.264 and AAC MP4 with AVAssetWriter or MediaCodec and MediaMuxer. On
## desktop and in CI, PngSequenceSink writes numbered PNGs plus a WAV, which
## the CI proof muxes with ffmpeg. All sinks take audio first, then frames in
## order; the native encoders interleave audio with the frames themselves.

const NATIVE_CLASS := &"KaToonTMedia"

var error := ""


static func native_available() -> bool:
	return ClassDB.class_exists(NATIVE_CLASS)


func begin(_path: String, _size: Vector2i, _fps: int, _sample_rate: int) -> bool:
	return false


func push_audio(_pcm16_stereo: PackedByteArray) -> bool:
	return false


func push_frame(_rgba: Image, _index: int) -> bool:
	return false


func finish() -> bool:
	return false


func cancel() -> void:
	pass
