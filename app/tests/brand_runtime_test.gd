extends GdUnitTestSuite
## Brand runtime (PR-09): recipes from the state contract, quiet twins, effects registry.


func after_test() -> void:
	BrandSettings.reduced_motion = false


func test_every_state_has_a_recipe_with_a_quiet_twin() -> void:
	for state: StringName in Tokens.STATES:
		BrandSettings.reduced_motion = false
		var normal := BrandRuntime.recipe(state)
		BrandSettings.reduced_motion = true
		var quiet := BrandRuntime.recipe(state)
		assert_bool(normal["quiet"]).is_false()
		assert_bool(quiet["quiet"]).is_true()
		assert_str(String(quiet["motion"])).is_equal(String(Tokens.STATES[state]["reduced_motion"]))
		# Reduce Motion never changes sound or haptic.
		assert_str(String(quiet["sound"])).is_equal(String(normal["sound"]))
		assert_str(String(quiet["haptic"])).is_equal(String(normal["haptic"]))


func test_unknown_state_falls_back_to_default() -> void:
	assert_str(String(BrandRuntime.recipe(&"nonsense")["state"])).is_equal("default")


func test_play_state_plays_sound_and_haptic_and_motion() -> void:
	var rt: BrandRuntime = auto_free(BrandRuntime.new())
	add_child(rt)
	var target: Control = auto_free(Control.new())
	target.size = Vector2(80, 40)
	add_child(target)
	var seen := []
	rt.played.connect(func(state: StringName, _r: Dictionary) -> void: seen.append(state))
	var r := rt.play_state(&"selected", target)
	assert_str(String(rt.haptics.last_played)).is_equal("haptic.snap")
	assert_str(String(r["applied"])).is_equal("bounce")
	assert_array(seen).contains_exactly([&"selected"])


func test_quiet_twins_do_not_move_anything() -> void:
	BrandSettings.reduced_motion = true
	var c: Control = auto_free(Control.new())
	add_child(c)
	assert_str(String(Motion.apply(c, &"selected"))).is_equal("none")
	assert_str(String(Motion.apply(c, &"dropped"))).is_equal("none")
	assert_str(String(Motion.apply(c, &"validTarget"))).is_equal("none")
	assert_str(String(Motion.apply(c, &"invalid"))).is_equal("fade")
	assert_str(String(Motion.apply(c, &"hover"))).is_equal("none")


func test_motion_runs_when_motion_is_allowed() -> void:
	var c: Control = auto_free(Control.new())
	add_child(c)
	assert_str(String(Motion.apply(c, &"invalid"))).is_equal("wobble")
	assert_str(String(Motion.apply(c, &"validTarget"))).is_equal("pulse")


func test_every_effect_has_a_quiet_twin() -> void:
	assert_int(FxRegistry.ids().size()).is_greater(0)
	for id in FxRegistry.ids():
		assert_str(FxRegistry.quiet_twin(id)).override_failure_message("no quiet twin for " + String(id)).is_not_empty()


func test_haptic_and_sound_ids_in_states_exist() -> void:
	for state: StringName in Tokens.STATES:
		var spec: Dictionary = Tokens.STATES[state]
		if spec["haptic"] != &"none":
			assert_bool(Tokens.HAPTICS.has(spec["haptic"])).is_true()
		if spec["sound"] != &"none":
			assert_bool(Tokens.SOUNDS.has(spec["sound"])).is_true()
