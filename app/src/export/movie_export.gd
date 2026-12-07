class_name MovieExport
extends RefCounted
## Picks the movie sink for this build: the native MP4 encoder where the
## platform has one (iOS, Android), otherwise PNG frames for the CI proof.


static func make_sink() -> MovieSink:
	if MovieSink.native_available():
		var probe: Object = ClassDB.instantiate(MovieSink.NATIVE_CLASS)
		if probe != null and bool(probe.call("is_supported")):
			return NativeMp4Sink.new()
	return PngSequenceSink.new()
