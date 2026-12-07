class_name PngSequenceSink
extends MovieSink
## Desktop and CI sink: frame_00000.png ... plus audio.wav in a folder.

var _dir := ""
var _sample_rate := 48000


func begin(path: String, _size: Vector2i, _fps: int, sample_rate: int) -> bool:
	_dir = path
	_sample_rate = sample_rate
	return DirAccess.make_dir_recursive_absolute(_dir) == OK


func push_audio(pcm16_stereo: PackedByteArray) -> bool:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = true
	wav.mix_rate = _sample_rate
	wav.data = pcm16_stereo
	return wav.save_to_wav(_dir.path_join("audio.wav")) == OK


func push_frame(rgba: Image, index: int) -> bool:
	return rgba.save_png(_dir.path_join("frame_%05d.png" % index)) == OK


func finish() -> bool:
	return true
