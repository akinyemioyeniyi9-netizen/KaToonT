extends GdUnitTestSuite
## Launch identity and brand asset wiring (KAT-004 brand asset package).


func after_test() -> void:
	BrandSettings.reduced_motion = false


func _launch() -> LaunchScreen:
	var l: LaunchScreen = auto_free(LaunchScreen.new())
	add_child(l)
	return l


func test_launch_glb_has_launch_animation() -> void:
	var l := _launch()
	assert_object(l.animation_player).is_not_null()
	assert_bool(l.animation_player.has_animation(LaunchScreen.ANIMATION)).is_true()
	# 72 frames at 30 fps
	assert_float(l.animation_length()).is_equal_approx(2.4, 0.05)


func test_launch_logo_has_brand_parts() -> void:
	var l := _launch()
	for part in ["KT_Tile", "KT_Play", "KT_Spark", "KT_Tagline", "KT_Letter_0_K", "KT_Letter_6_T"]:
		assert_object(l.logo.find_child(part, true, false)).override_failure_message("missing " + part).is_not_null()


func test_sting_is_loaded() -> void:
	var l := _launch()
	assert_object(l.sting_player.stream).is_not_null()
	assert_float(l.sting_player.stream.get_length()).is_greater(2.4)


func test_skip_emits_finished() -> void:
	var l := _launch()
	var emitted := [false]
	l.finished.connect(func() -> void: emitted[0] = true)
	l.skip()
	await get_tree().create_timer(LaunchScreen.FADE_SECONDS + 0.2).timeout
	assert_bool(emitted[0]).is_true()


func test_reduced_motion_shows_final_pose_without_sting() -> void:
	BrandSettings.reduced_motion = true
	var l := _launch()
	await get_tree().process_frame
	assert_bool(l.sting_player.playing).is_false()
	assert_float(l.camera.position.z).is_equal_approx(LaunchScreen.LOGO_CENTRE.z + LaunchScreen.CAMERA_TO, 0.001)


func test_boot_splash_matches_brand_ground() -> void:
	var c: Color = ProjectSettings.get_setting("application/boot_splash/bg_color")
	assert_str(c.to_html(false)).is_equal("0a0423")
	# Plain ground, no image: the launch animation builds the logo from it.
	assert_bool(ProjectSettings.get_setting("application/boot_splash/show_image")).is_false()


func test_icon_files_exist() -> void:
	for p in [
		"res://icon.png",
		"res://assets/brand/icon/ios_1024.png",
		"res://assets/brand/icon/ios_1024_dark.png",
		"res://assets/brand/icon/ios_1024_tinted.png",
		"res://assets/brand/icon/android_main_192.png",
		"res://assets/brand/icon/android_foreground_432.png",
		"res://assets/brand/icon/android_background_432.png",
		"res://assets/brand/icon/android_monochrome_432.png",
	]:
		assert_bool(FileAccess.file_exists(p) or ResourceLoader.exists(p)).override_failure_message("missing " + p).is_true()
