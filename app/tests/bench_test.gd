extends GdUnitTestSuite
## Frame statistics used by the performance gate (G07).


func test_percentile_nearest_rank() -> void:
	var v := PackedFloat64Array([5.0, 1.0, 3.0, 2.0, 4.0, 10.0, 9.0, 8.0, 7.0, 6.0])
	assert_float(FrameStats.percentile(v, 50.0)).is_equal(5.0)
	assert_float(FrameStats.percentile(v, 95.0)).is_equal(10.0)
	assert_float(FrameStats.percentile(v, 0.0)).is_equal(1.0)
	assert_float(FrameStats.percentile(PackedFloat64Array(), 95.0)).is_equal(0.0)


func test_summary_counts_jank_and_judges_tiers() -> void:
	var v := PackedFloat64Array()
	for i in 98:
		v.append(16.0)
	v.append(50.0)
	v.append(60.0)
	var s := FrameStats.summarise(v)
	assert_int(s["frames"]).is_equal(100)
	assert_int(s["jank_frames"]).is_equal(2)
	assert_float(s["median_ms"]).is_equal(16.0)
	assert_bool(FrameStats.meets_target(s, "capable")).is_true()
	assert_bool(FrameStats.meets_target(s, "lower")).is_true()
	var slow := FrameStats.summarise(PackedFloat64Array([30.0, 30.0, 30.0]))
	assert_bool(FrameStats.meets_target(slow, "capable")).is_false()
	assert_bool(FrameStats.meets_target(slow, "lower")).is_true()
	assert_bool(FrameStats.meets_target(FrameStats.summarise(PackedFloat64Array()), "lower")).is_false()
