extends GdUnitTestSuite
## Creative Hub V2 (proposal V0.4 section 3.1): the home screen's tiles,
## mode pill and navigation reach the existing screens; studios that are not
## built yet say so and cannot be opened.

var _dir := "user://test_hub_%d" % Time.get_ticks_usec()


func after_test() -> void:
	BrandSettings.mode = BrandSettings.Mode.EXPLORER
	var d := DirAccess.open(_dir)
	if d != null:
		for f in d.get_files():
			d.remove(f)
		DirAccess.remove_absolute(_dir)


func _shell() -> AppShell:
	var s: AppShell = auto_free(AppShell.new(UserSettings.new(_dir)))
	add_child(s)
	return s


func test_home_is_the_creative_hub() -> void:
	var s := _shell()
	assert_object(s.hub).is_not_null()
	assert_bool(s.hub.visible).is_true()
	assert_int(s.hub.tiles.size()).is_equal(6)


func test_tiles_open_their_studios() -> void:
	var s := _shell()
	for pair: Array in [[&"characters", AppShell.CHARACTER], [&"objects", AppShell.OBJECTS], [&"movie", AppShell.STUDIO]]:
		s.hub.tiles[pair[0]].pressed.emit()
		assert_str(String(s.current)).is_equal(String(pair[1]))
		s.back()
		assert_str(String(s.current)).is_equal("home")


func test_unbuilt_studios_are_disabled_and_say_coming_soon() -> void:
	var s := _shell()
	for id: StringName in [&"worlds", &"motion", &"voice"]:
		var t: Button = s.hub.tiles[id]
		assert_bool(t.disabled).is_true()
		assert_str(t.accessibility_description).is_equal(Strings.t("hub.soon"))


func test_navigation_bar_and_top_bar() -> void:
	var s := _shell()
	s.hub.nav[&"play"].pressed.emit()
	assert_str(String(s.current)).is_equal(String(AppShell.STUDIO))
	s.back()
	s.hub.nav[&"library"].pressed.emit()
	assert_str(String(s.current)).is_equal(String(AppShell.SHAPES))
	s.back()
	s.hub.nav[&"settings"].pressed.emit()
	assert_str(String(s.current)).is_equal(String(AppShell.SETTINGS))
	s.back()
	s.hub.nav[&"my_kato"].pressed.emit()
	assert_str(String(s.current)).is_equal(String(AppShell.CHARACTER))


func test_mode_pill_applies_and_shows_the_mode() -> void:
	var s := _shell()
	s.hub.mode_pill.item(&"director").pressed.emit()
	assert_int(BrandSettings.mode).is_equal(BrandSettings.Mode.DIRECTOR)
	assert_bool(s.hub.mode_pill.item(&"director").button_pressed).is_true()
	s.choose_mode(BrandSettings.Mode.CREATOR)
	assert_str(String(s.hub.mode_pill.selected_id)).is_equal("creator")
