extends GdUnitTestSuite
## App shell (PR-11): navigation, modes, settings persistence, strings.

var _dir := "user://test_settings_%d" % Time.get_ticks_usec()


func after_test() -> void:
	BrandSettings.mode = BrandSettings.Mode.EXPLORER
	BrandSettings.reduced_motion = false
	Sfx.enabled = true
	Sfx.hello_voice = 0
	Haptics.enabled = true
	var d := DirAccess.open(_dir)
	if d != null:
		for f in d.get_files():
			d.remove(f)
		DirAccess.remove_absolute(_dir)


func _shell() -> AppShell:
	var s: AppShell = auto_free(AppShell.new(UserSettings.new(_dir)))
	add_child(s)
	return s


func test_starts_on_home_and_navigates_with_a_back_stack() -> void:
	var s := _shell()
	assert_str(String(s.current)).is_equal("home")
	s.go(AppShell.SETTINGS)
	s.go(AppShell.CHECKS)
	assert_str(String(s.current)).is_equal("checks")
	s.back()
	assert_str(String(s.current)).is_equal("settings")
	s.back()
	s.back()  # nothing left: stays home
	assert_str(String(s.current)).is_equal("home")


func test_only_the_current_screen_is_visible() -> void:
	var s := _shell()
	for target in [AppShell.SETTINGS, AppShell.CHECKS, AppShell.HOME]:
		s.go(target)
		for k: StringName in s._screens:
			assert_bool((s._screens[k] as Control).visible).is_equal(k == target)


func test_every_screen_passes_the_accessibility_audit() -> void:
	var s := _shell()
	for target in [AppShell.HOME, AppShell.SETTINGS, AppShell.CHECKS]:
		s.go(target)
		assert_array(A11y.audit(s)).override_failure_message(String(target)).is_empty()


func test_choosing_a_mode_applies_and_persists_it() -> void:
	var s := _shell()
	s.choose_mode(BrandSettings.Mode.CREATOR)
	assert_int(BrandSettings.mode).is_equal(BrandSettings.Mode.CREATOR)
	assert_int(BrandSettings.min_touch()).is_equal(64)
	var again := UserSettings.new(_dir)
	assert_bool(again.load_file()).is_true()
	assert_int(again.mode).is_equal(BrandSettings.Mode.CREATOR)


func test_changing_mode_never_changes_the_project() -> void:
	var s := _shell()
	var before := s.proof.character().to_dict()
	s.proof.put_on("hat_crown")
	var with_hat := s.proof.character().to_dict()
	for m in [BrandSettings.Mode.CREATOR, BrandSettings.Mode.DIRECTOR, BrandSettings.Mode.EXPLORER]:
		s.choose_mode(m)
		assert_dict(s.proof.character().to_dict()).is_equal(with_hat)
	assert_dict(before).is_not_equal(with_hat)


func test_mode_policy_hides_but_does_not_delete() -> void:
	assert_bool(ModePolicy.shows("numeric_fields", BrandSettings.Mode.DIRECTOR)).is_true()
	assert_bool(ModePolicy.shows("numeric_fields", BrandSettings.Mode.CREATOR)).is_false()
	assert_bool(ModePolicy.shows("timeline", BrandSettings.Mode.EXPLORER)).is_false()
	assert_bool(ModePolicy.shows("labels", BrandSettings.Mode.CREATOR)).is_false()
	assert_bool(ModePolicy.shows("nonsense", BrandSettings.Mode.DIRECTOR)).is_false()


func test_settings_switches_take_effect_and_persist() -> void:
	var s := _shell()
	s.go(AppShell.SETTINGS)
	var toggles: Array = s._screens[AppShell.SETTINGS].find_children("*", "KuiToggle", true, false)
	assert_int(toggles.size()).is_equal(3)
	(toggles[0] as KuiToggle).button_pressed = false  # sound
	(toggles[1] as KuiToggle).button_pressed = false  # vibration
	(toggles[2] as KuiToggle).button_pressed = true  # reduce motion
	assert_bool(Sfx.enabled).is_false()
	assert_bool(Haptics.enabled).is_false()
	assert_bool(BrandSettings.reduced_motion).is_true()
	var again := UserSettings.new(_dir)
	assert_bool(again.load_file()).is_true()
	assert_bool(again.sound).is_false()
	assert_bool(again.reduce_motion).is_true()
	assert_str(s._settings_message.message()).is_equal("Done: Saved.")


class FailingOps extends FileOps:
	func rename(_from: String, _to: String) -> Error:
		return ERR_FILE_CANT_WRITE


func test_a_failed_save_says_so_and_offers_retry() -> void:
	var u := UserSettings.new(_dir, FailingOps.new())
	var s: AppShell = auto_free(AppShell.new(u))
	add_child(s)
	s.go(AppShell.SETTINGS)
	(s._screens[AppShell.SETTINGS].find_children("*", "KuiToggle", true, false)[0] as KuiToggle).button_pressed = false
	assert_str(s._settings_message.message()).starts_with("Problem:")
	assert_object(s._settings_message._retry).is_not_null()


func test_corrupt_settings_fall_back_to_defaults() -> void:
	DirAccess.make_dir_recursive_absolute(_dir)
	FileAccess.open(_dir + "/settings.json", FileAccess.WRITE).store_string('{"mode": 99, "sound": "yes"}')
	var u := UserSettings.new(_dir)
	assert_bool(u.load_file()).is_true()
	assert_int(u.mode).is_equal(BrandSettings.Mode.EXPLORER)
	assert_bool(u.sound).is_true()


func test_every_string_used_by_the_shell_exists() -> void:
	var s := _shell()
	for target in [AppShell.SETTINGS, AppShell.CHECKS, AppShell.HOME]:
		s.go(target)
	assert_array(Array(Strings.missing())).is_empty()
	for key in Strings.keys():
		assert_str(Strings.t(key)).is_not_empty()


func test_hello_voice_picker_plays_saves_and_reloads() -> void:
	var s := _shell()
	s.go(AppShell.SETTINGS)
	assert_int(s._hello_picker.index).is_equal(0)
	s._hello_picker.button(2).pressed.emit()
	assert_int(Sfx.hello_voice).is_equal(2)
	assert_str(String(Sfx.hello_id())).is_equal("kato.hello.warm")
	var again := UserSettings.new(_dir)
	assert_bool(again.load_file()).is_true()
	assert_int(again.hello_voice).is_equal(2)
	assert_bool(s.play_hello()).is_true()
	Sfx.enabled = false
	assert_bool(s.play_hello()).is_false()


func test_bad_hello_voice_in_file_falls_back_to_the_first() -> void:
	DirAccess.make_dir_recursive_absolute(_dir)
	FileAccess.open(_dir + "/settings.json", FileAccess.WRITE).store_string('{"hello_voice": 7}')
	var st := UserSettings.new(_dir)
	st.load_file()
	assert_int(st.hello_voice).is_equal(0)


func test_old_mode_and_play_screens_are_gone() -> void:
	var s := _shell()
	assert_array(s._screens.keys()).not_contains([&"mode", &"studio"])


func test_device_checks_open_from_settings_only() -> void:
	var s := _shell()
	s.go(AppShell.SETTINGS)
	var b := s.find_children("*", "BaseButton", true, false).filter(func(n: Node) -> bool: return n.get_meta(&"test_id", "") == "shell.settings.checks")
	assert_int(b.size()).is_equal(1)
	(b[0] as BaseButton).pressed.emit()
	assert_str(String(s.current)).is_equal(String(AppShell.CHECKS))
