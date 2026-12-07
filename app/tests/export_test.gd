extends GdUnitTestSuite
## PR-06: frame markers, offline audio mix, proof movie timing and the sink
## choice. The full render and the MP4 known-answer checks run in CI through
## tools/run_export_proof.sh (needs a GPU driver and ffmpeg).


func test_frame_marker_round_trips_every_frame_index() -> void:
	var img := Image.create_empty(FrameMarker.WIDTH + 8, FrameMarker.BLOCK + 8, false, Image.FORMAT_RGBA8)
	for f in [0, 1, 2, 29, 30, 255, 299, 4095]:
		FrameMarker.stamp(img, f, f % 2 == 1)
		assert_int(FrameMarker.read(img)).is_equal(f)
		assert_bool(FrameMarker.read_beep(img)).is_equal(f % 2 == 1)


func test_proof_movie_is_ten_seconds_at_thirty_fps() -> void:
	assert_int(ProofMovie.frame_count()).is_equal(300)
	assert_float(ProofMovie.time_of(150)).is_equal(5.0)
	assert_int(ProofMovie.tone_times().size()).is_equal(9)
	assert_bool(ProofMovie.is_tone_frame(30)).is_true()
	assert_bool(ProofMovie.is_tone_frame(31)).is_false()
	assert_bool(ProofMovie.is_tone_frame(0)).is_false()


func test_mixer_places_tone_sample_exactly() -> void:
	var m := OfflineMixer.new(2.0)
	m.add_tone(1.0, 0.1, 1000.0, 0.5)
	var pcm := m.to_pcm16()
	assert_int(pcm.size()).is_equal(2 * 48000 * 2 * 2)
	var before := absi(pcm.decode_s16((48000 - 1) * 4))
	assert_int(before).is_equal(0)
	var peak := 0
	for i in range(48000, 48000 + 4800):
		peak = maxi(peak, absi(pcm.decode_s16(i * 4)))
	assert_int(peak).is_between(14000, 17000)  # 0.5 of full scale
	assert_int(absi(pcm.decode_s16((48000 + 4800 + 10) * 4))).is_equal(0)


func test_mixer_limits_peaks_below_minus_one_dbfs() -> void:
	var m := OfflineMixer.new(0.5)
	for i in 5:
		m.add_tone(0.0, 0.4, 440.0, 0.9)  # sums far above full scale
	var pcm := m.to_pcm16()
	var peak := 0
	for i in range(0, pcm.size() / 2):
		peak = maxi(peak, absi(pcm.decode_s16(i * 2)))
	assert_float(peak / 32768.0).is_less_equal(db_to_linear(-1.0) + 0.001)


func test_stage_gains_pan_and_attenuate_like_the_live_stage() -> void:
	var listener := Transform3D(Basis(), Vector3(0, 0, 5))
	var centre := OfflineMixer.stage_gains(listener, Vector3(0, 0, 0))
	assert_float(centre.x).is_equal_approx(centre.y, 0.001)
	assert_float(centre.x).is_equal_approx(1.0, 0.01)  # 5 m is the unit size
	var right := OfflineMixer.stage_gains(listener, Vector3(3, 0, 0))
	assert_float(right.y).is_greater(right.x)
	var far := OfflineMixer.stage_gains(listener, Vector3(0, 0, -45))
	assert_float(far.x).is_less(centre.x)
	assert_float(far.x).is_greater(0.0)  # never inaudible


func test_mixer_accepts_the_bundled_sounds() -> void:
	var m := OfflineMixer.new(1.0)
	for id in [&"ui.land", &"kato.giggle", &"ui.snap"]:
		var stream := load(Sfx.file_for(id)) as AudioStreamWAV
		assert_object(stream).is_not_null()
		assert_bool(m.add_stream(stream, 0.1, Vector2(1, 1))).is_true()
	assert_float(m.peak()).is_greater(0.05)


func test_camera_path_is_smooth_and_pushes_in() -> void:
	var a := ProofMovie.camera_transform(0.0).origin
	var b := ProofMovie.camera_transform(10.0).origin
	assert_float(b.z).is_less(a.z)
	var mid := ProofMovie.camera_transform(5.0).origin
	assert_float(mid.z).is_between(b.z, a.z)


func test_sink_is_png_when_no_native_encoder() -> void:
	if MovieSink.native_available():
		return  # a device build; the native path is covered by the device proof
	assert_object(MovieExport.make_sink()).is_instanceof(PngSequenceSink)


func test_png_sink_writes_frames_and_audio() -> void:
	var dir := "user://export_test"
	var sink := PngSequenceSink.new()
	assert_bool(sink.begin(dir, Vector2i(8, 8), 30, 48000)).is_true()
	var img := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	assert_bool(sink.push_frame(img, 3)).is_true()
	assert_bool(sink.push_audio(PackedByteArray([0, 0, 0, 0]))).is_true()
	assert_bool(FileAccess.file_exists(dir + "/frame_00003.png")).is_true()
	assert_bool(FileAccess.file_exists(dir + "/audio.wav")).is_true()
