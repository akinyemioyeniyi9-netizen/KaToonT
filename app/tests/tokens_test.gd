extends GdUnitTestSuite


func test_brand_colours_match_kat004() -> void:
	assert_that(Tokens.COLOR_BRAND_INK).is_equal(Color.html("#18152B"))
	assert_that(Tokens.COLOR_BRAND_VIOLET).is_equal(Color.html("#6540C9"))
	assert_that(Tokens.COLOR_BRAND_CORAL).is_equal(Color.html("#FF6B5A"))
	assert_that(Tokens.COLOR_MODE_EXPLORER).is_equal(Color.html("#2DD4BF"))


func test_touch_targets_meet_minimums() -> void:
	assert_int(Tokens.TOUCH_MIN).is_equal(48)
	assert_int(Tokens.TOUCH_CREATOR_PRIMARY).is_equal(64)


func test_every_state_names_sound_haptic_and_quiet_twin() -> void:
	assert_int(Tokens.STATES.size()).is_equal(13)
	for state: StringName in Tokens.STATES:
		var spec: Dictionary = Tokens.STATES[state]
		assert_bool(spec.has("sound") and spec.has("haptic") and spec.has("reduced_motion")).is_true()
		var sound: StringName = spec["sound"]
		assert_bool(sound == &"none" or Tokens.SOUNDS.has(sound)).is_true()
		var haptic: StringName = spec["haptic"]
		assert_bool(haptic == &"none" or Tokens.HAPTICS.has(haptic)).is_true()


func test_haptic_patterns_are_short() -> void:
	for id: StringName in Tokens.HAPTICS:
		var total := 0
		for ms: int in Tokens.HAPTICS[id]:
			total += ms
		assert_int(total).is_less(600)
