extends GdUnitTestSuite


func _make_button(style: KuiButton.Style = KuiButton.Style.PRIMARY) -> KuiButton:
	var b: KuiButton = auto_free(KuiButton.new())
	b.theme = KuiTheme.build()
	b.text = "Play"
	b.style = style
	add_child(b)
	return b


func after_test() -> void:
	BrandSettings.mode = BrandSettings.Mode.EXPLORER
	BrandSettings.reduced_motion = false


func test_button_meets_touch_target() -> void:
	var b := _make_button()
	assert_float(b.custom_minimum_size.y).is_greater_equal(48.0)


func test_creator_mode_uses_larger_target() -> void:
	BrandSettings.mode = BrandSettings.Mode.CREATOR
	var b := _make_button()
	assert_float(b.custom_minimum_size.y).is_greater_equal(64.0)


func test_style_selects_theme_variation() -> void:
	assert_str(_make_button(KuiButton.Style.PRIMARY).theme_type_variation).is_equal("KuiPrimary")
	assert_str(_make_button(KuiButton.Style.SECONDARY).theme_type_variation).is_equal("KuiSecondary")


func test_press_requests_tap_sound_and_tick_haptic() -> void:
	var b := _make_button()
	var got: Array = []
	b.feedback.connect(func(sound: StringName, haptic: StringName) -> void: got.append_array([sound, haptic]))
	b.button_down.emit()
	assert_array(got).is_equal([&"ui.tap", &"haptic.tick"])


func test_press_squashes_then_returns_to_full_size() -> void:
	var b := _make_button()
	b.button_down.emit()
	for i in 12:
		b._process(1.0 / 60.0)
	assert_float(b.scale.x).is_less(1.0)
	b.button_up.emit()
	for i in 90:
		b._process(1.0 / 60.0)
	assert_float(b.scale.x).is_equal_approx(1.0, 0.002)


func test_reduced_motion_keeps_scale_still() -> void:
	BrandSettings.reduced_motion = true
	var b := _make_button()
	b.button_down.emit()
	b._process(1.0 / 60.0)
	assert_that(b.scale).is_equal(Vector2.ONE)


func test_icon_button_needs_accessible_name() -> void:
	var ib: KuiIconButton = auto_free(KuiIconButton.new())
	add_child(ib)
	assert_bool(ib.has_accessible_name()).is_false()
	ib.accessible_label = "Undo"
	assert_bool(ib.has_accessible_name()).is_true()
	assert_str(ib.tooltip_text).is_equal("Undo")


func test_card_shows_title_and_uses_card_variation() -> void:
	var c: KuiCard = auto_free(KuiCard.new())
	c.title = "Character Studio"
	add_child(c)
	assert_str(c.theme_type_variation).is_equal("KuiCard")
	assert_str(c.accessibility_name).is_equal("Character Studio")


func test_theme_builds_all_three_variations() -> void:
	var theme := KuiTheme.build()
	for v in [&"KuiPrimary", &"KuiSecondary", &"KuiCard"]:
		assert_bool(theme.get_type_list().has(v)).is_true()
