extends GdUnitTestSuite
## PR-05: Kato asset, part catalogue, assembly through the CommandBus, fx.land,
## haptic patterns and the spatial audio set-up. Runs headless.


func _catalog() -> PartCatalog:
	return PartCatalog.load_default()


func _proof() -> AssemblyProof:
	var p: AssemblyProof = auto_free(AssemblyProof.new())
	add_child(p)
	return p


func test_manifest_lists_kato_and_four_hats() -> void:
	var cat := _catalog()
	assert_bool(cat.is_empty()).is_false()
	assert_bool(cat.has_part("body", "kato_bean")).is_true()
	assert_array(cat.parts_in("hat")).contains_exactly(["hat_clapper", "hat_cap", "hat_crown", "hat_bow"])
	assert_bool(cat.is_required("body")).is_true()
	assert_bool(cat.is_required("hat")).is_false()
	for id in cat.parts_in("hat"):
		var spec := cat.part("hat", id)
		assert_bool(ResourceLoader.exists(spec["file"])).is_true()
		assert_bool(ResourceLoader.exists(spec["thumbnail"])).is_true()


func test_kato_glb_has_rig_clips_and_socket_within_budget() -> void:
	var cat := _catalog()
	var scene: Node = auto_free((load(cat.character["file"]) as PackedScene).instantiate())
	var sk: Skeleton3D = scene.find_child("Skeleton3D", true, false)
	assert_object(sk).is_not_null()
	assert_int(sk.get_bone_count()).is_less_equal(int(cat.character.get("bones", 64)))
	assert_int(sk.get_bone_count()).is_less_equal(64)
	for bone in ["hat_socket", "eye.L", "eye.R", "lid.L", "lid.R", "head", "body", "tuft", "ear.L", "ear.R"]:
		assert_int(sk.find_bone(bone)).is_greater_equal(0)
	var anim: AnimationPlayer = scene.find_child("AnimationPlayer", true, false)
	for clip in ["idle", "react", "land", "wave", "wave_quiet"]:
		assert_bool(anim.has_animation(clip)).is_true()
	assert_float(anim.get_animation(&"wave").length).is_equal_approx(1.5, 0.05)


func test_view_triangles_within_hero_budget() -> void:
	var view: KatoView = auto_free(KatoView.new(_catalog(), 0))
	add_child(view)
	assert_int(view.triangle_count()).is_less_equal(8500)
	assert_bool(view.anim.get_animation(&"idle").loop_mode == Animation.LOOP_LINEAR).is_true()


func test_plush_body_gets_fur_shells_per_tier() -> void:
	var view: KatoView = auto_free(KatoView.new(_catalog(), KatoView.SHELLS_TIER_B))
	add_child(view)
	var body: MeshInstance3D = view.find_child("Kato_Body", true, false)
	var m: Material = body.get_surface_override_material(0)
	assert_object(m).is_instanceof(ShaderMaterial)
	var shells := 0
	while m.next_pass != null:
		m = m.next_pass
		shells += 1
	assert_int(shells).is_equal(KatoView.SHELLS_TIER_B)


func test_catalog_rejects_unknown_parts_without_changing_project() -> void:
	var cat := _catalog()
	var project := Project.new("p", "P")
	var c := Character.new("kato", "Kato")
	c.parts.append({"slot": "body", "part_id": "kato_bean", "colour": "#FF6B5A"})
	project.characters["kato"] = c
	var bus := CommandBus.new(project)
	var before := project.to_json()
	assert_str(bus.execute(Commands.SetPart.new("kato", {"slot": "hat", "part_id": "hat_nope", "colour": "#FFFFFF"}, cat))).is_not_empty()
	assert_str(bus.execute(Commands.SetPart.new("kato", {"slot": "wings", "part_id": "hat_cap", "colour": "#FFFFFF"}, cat))).is_not_empty()
	assert_str(bus.execute(Commands.RemovePart.new("kato", "body", cat))).is_not_empty()
	assert_str(project.to_json()).is_equal(before)


func test_tap_alternative_puts_hat_on_and_undo_takes_it_off() -> void:
	var proof := _proof()
	await get_tree().process_frame
	assert_bool(proof.put_on("hat_crown")).is_true()
	assert_str(proof.stage.kato.hat_id).is_equal("hat_crown")
	assert_str(proof.last_feedback).is_equal("land")
	var hat_parts := proof.character().parts.filter(func(p: Dictionary) -> bool: return p["slot"] == "hat")
	assert_int(hat_parts.size()).is_equal(1)
	proof.undo()
	assert_str(proof.stage.kato.hat_id).is_equal("")
	proof.redo()
	assert_str(proof.stage.kato.hat_id).is_equal("hat_crown")


func test_drop_on_kato_is_valid_and_off_kato_is_refused() -> void:
	var proof := _proof()
	await get_tree().process_frame
	var rect := proof.stage.kato_screen_rect()
	var data := {"kind": "part", "slot": "hat", "part_id": "hat_cap"}
	var before := proof.project.to_json()
	assert_bool(proof.drop_part(data, rect.position - Vector2(200, 200))).is_false()
	assert_str(proof.last_feedback).is_equal("nope")
	assert_str(proof.project.to_json()).is_equal(before)
	assert_bool(proof.drop_part(data, rect.get_center())).is_true()
	assert_str(proof.stage.kato.hat_id).is_equal("hat_cap")


func test_body_colour_is_projected_and_undoable() -> void:
	var proof := _proof()
	await get_tree().process_frame
	assert_bool(proof.set_body_colour("#2DD4BF")).is_true()
	assert_str(proof.stage.kato.body_colour.to_html(false)).is_equal("2dd4bf")
	proof.undo()
	assert_str(proof.stage.kato.body_colour.to_html(false)).is_equal("ff6b5a")


func test_fx_land_spawns_twelve_puffs_and_none_under_reduced_motion() -> void:
	var root: Node3D = auto_free(Node3D.new())
	add_child(root)
	var fx := FxLand.spawn(root, Vector3.ZERO)
	assert_int(fx.puff_count()).is_equal(12)
	BrandSettings.reduced_motion = true
	var quiet := FxLand.spawn(root, Vector3.ZERO)
	assert_bool(quiet.is_queued_for_deletion()).is_true()
	BrandSettings.reduced_motion = false


func test_haptic_patterns_follow_tokens() -> void:
	assert_array(Haptics.schedule(Tokens.HAPTICS[&"haptic.land"])).is_equal([Vector2i(0, 18)])
	assert_array(Haptics.schedule(Tokens.HAPTICS[&"haptic.snap"])).is_equal([Vector2i(0, 10), Vector2i(40, 10)])
	assert_array(Haptics.schedule(Tokens.HAPTICS[&"haptic.tada"])).is_equal(
		[Vector2i(0, 10), Vector2i(50, 14), Vector2i(104, 22)])


func test_audio_buses_limiter_and_spatial_voice() -> void:
	var proof := _proof()
	await get_tree().process_frame
	assert_int(AudioServer.get_bus_index(&"Interface")).is_greater(0)
	assert_int(AudioServer.get_bus_index(&"Stage")).is_greater(0)
	var master := AudioServer.get_bus_index(&"Master")
	var limited := false
	for i in AudioServer.get_bus_effect_count(master):
		limited = limited or AudioServer.get_bus_effect(master, i) is AudioEffectHardLimiter
	assert_bool(limited).is_true()
	var voice := proof.stage.kato.voice
	assert_str(String(voice.bus)).is_equal("Stage")
	assert_float(voice.panning_strength).is_equal(1.0)
	assert_float(voice.max_distance).is_equal(0.0)
	for id in [&"ui.tap", &"ui.pickup", &"ui.land", &"ui.snap", &"ui.nope", &"ui.undo", &"kato.giggle"]:
		assert_bool(proof.sfx.has_sound(id)).is_true()
	for id in Sfx.HELLO_VOICES:
		assert_bool(proof.sfx.has_sound(id)).is_true()


func test_blink_curve_and_interval() -> void:
	assert_float(KatoFace.blink_curve(-0.1)).is_equal(0.0)
	assert_float(KatoFace.blink_curve(KatoFace.BLINK_SECONDS / 2.0)).is_equal_approx(1.0, 0.001)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for i in 20:
		var d := KatoFace.next_blink_delay(rng)
		assert_float(d).is_between(3.0, 6.0)


func test_tapping_kato_reacts() -> void:
	var proof := _proof()
	await get_tree().process_frame
	proof.tap_kato()
	assert_str(proof.last_feedback).is_equal("react")
	assert_str(String(proof.stage.kato.anim.current_animation)).is_equal("react")


func after_test() -> void:
	BrandSettings.reduced_motion = false
	Sfx.enabled = true
	Sfx.hello_voice = 0


## Pose of a bone in the wave at `t` seconds, for checking it ends at rest.
func _pose_at(view: KatoView, clip: StringName, t: float, bone: String) -> Quaternion:
	view.anim.play(clip)
	view.anim.seek(t, true)
	return view.skeleton.get_bone_pose_rotation(view.skeleton.find_bone(bone))


func test_say_hello_waves_looks_and_speaks_the_chosen_voice() -> void:
	Sfx.hello_voice = 1
	var proof := _proof()
	await get_tree().process_frame
	proof.say_hello()
	var kato := proof.stage.kato
	assert_str(String(kato.anim.current_animation)).is_equal("wave")
	assert_bool(kato.face.is_greeting()).is_true()
	assert_str(proof.last_feedback).is_equal("hello")
	await get_tree().create_timer(AssemblyProof.HELLO_VOICE_DELAY + 0.1).timeout
	assert_str(String(proof.last_voice)).is_equal("kato.hello.bouncy")
	assert_bool(proof._bubble.showing).is_true()
	assert_str(proof.haptics.last_played).is_equal("haptic.tick")


func test_say_hello_under_reduced_motion_plays_the_quiet_twin() -> void:
	BrandSettings.reduced_motion = true
	var proof := _proof()
	await get_tree().process_frame
	proof.say_hello()
	assert_str(String(proof.stage.kato.anim.current_animation)).is_equal("wave_quiet")


func test_say_hello_is_silent_when_sound_is_off() -> void:
	Sfx.enabled = false
	var proof := _proof()
	await get_tree().process_frame
	proof.say_hello()
	await get_tree().create_timer(AssemblyProof.HELLO_VOICE_DELAY + 0.1).timeout
	assert_str(String(proof.last_voice)).is_equal("")
	assert_bool(proof._bubble.showing).is_true()  # still shown: sound is never the only cue


func test_poking_kato_still_giggles_not_waves() -> void:
	var proof := _proof()
	await get_tree().process_frame
	proof.say_hello()
	proof.tap_kato()
	assert_str(String(proof.stage.kato.anim.current_animation)).is_equal("react")
	assert_str(proof._message.text).is_equal("Kato giggles.")


func test_wave_clips_start_and_end_in_the_rest_pose() -> void:
	var view: KatoView = auto_free(KatoView.new(_catalog(), 0))
	add_child(view)
	for clip: StringName in [&"wave", &"wave_quiet"]:
		var length := view.anim.get_animation(clip).length
		for bone in ["arm.R", "hand.R", "head", "ear.L", "tuft"]:
			var rest := view.skeleton.get_bone_rest(view.skeleton.find_bone(bone)).basis.get_rotation_quaternion()
			var end := _pose_at(view, clip, length, bone)
			assert_float(end.angle_to(rest)).override_failure_message("%s %s" % [clip, bone]).is_less(0.01)
		var mid := _pose_at(view, clip, 0.8, "arm.R")
		var rest_arm := view.skeleton.get_bone_rest(view.skeleton.find_bone("arm.R")).basis.get_rotation_quaternion()
		assert_float(mid.angle_to(rest_arm)).override_failure_message(String(clip)).is_greater(0.8)  # arm is up


func test_quiet_wave_has_no_squat_or_bounce() -> void:
	var view: KatoView = auto_free(KatoView.new(_catalog(), 0))
	add_child(view)
	var anim := view.anim.get_animation(&"wave_quiet")
	for track in anim.get_track_count():
		var path := String(anim.track_get_path(track))
		if anim.track_get_type(track) == Animation.TYPE_SCALE_3D:
			for k in anim.track_get_key_count(track):
				assert_vector(anim.track_get_key_value(track, k)).override_failure_message(path).is_equal_approx(Vector3.ONE, Vector3.ONE * 0.001)
		if anim.track_get_type(track) == Animation.TYPE_POSITION_3D and path.ends_with(":body"):
			var first: Vector3 = anim.track_get_key_value(track, 0)
			for k in anim.track_get_key_count(track):
				assert_vector(anim.track_get_key_value(track, k)).is_equal_approx(first, Vector3.ONE * 0.001)
