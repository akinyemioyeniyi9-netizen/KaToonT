extends GdUnitTestSuite
## KUI component library v1 (PR-10): names, test IDs, touch targets per mode, behaviour.


func after_test() -> void:
	BrandSettings.mode = BrandSettings.Mode.EXPLORER
	BrandSettings.reduced_motion = false


func _gallery() -> KuiGallery:
	var g: KuiGallery = auto_free(KuiGallery.new())
	add_child(g)
	return g


func test_every_mode_passes_the_accessibility_audit_and_has_test_ids() -> void:
	for mode in [BrandSettings.Mode.CREATOR, BrandSettings.Mode.EXPLORER, BrandSettings.Mode.DIRECTOR]:
		BrandSettings.mode = mode
		var g := _gallery()
		assert_array(A11y.audit(g)).override_failure_message("mode %d" % mode).is_empty()
		var controls := Kui.controls_in(g)
		assert_int(controls.size()).is_greater(20)
		var ids := {}
		for c in controls:
			assert_str(c.accessibility_name).override_failure_message(Kui.test_id(c)).is_not_empty()
			assert_bool(ids.has(Kui.test_id(c))).override_failure_message("duplicate test id " + Kui.test_id(c)).is_false()
			ids[Kui.test_id(c)] = true


func test_touch_targets_follow_the_mode() -> void:
	for pair in [[BrandSettings.Mode.CREATOR, 64.0], [BrandSettings.Mode.EXPLORER, 48.0], [BrandSettings.Mode.DIRECTOR, 48.0]]:
		BrandSettings.mode = pair[0]
		var g := _gallery()
		for c in g.find_children("*", "Button", true, false):
			var b := c as Button
			assert_float(b.custom_minimum_size.y).override_failure_message("%s in mode %d" % [Kui.test_id(b), pair[0]]).is_greater_equal(pair[1])


func test_toggle_speaks_and_shows_its_state() -> void:
	var t: KuiToggle = auto_free(KuiToggle.new())
	t.label = "Sound"
	add_child(t)
	var states := []
	t.feedback.connect(func(s: StringName) -> void: states.append(s))
	assert_str(t.accessibility_description).is_equal("Off")
	t.button_pressed = true
	assert_str(t.accessibility_description).is_equal("On")
	assert_str(t.text).is_equal("Sound: On")
	assert_array(states).contains_exactly([&"selected"])


func test_segmented_selects_one_and_says_which() -> void:
	var s: KuiSegmented = auto_free(KuiSegmented.new())
	s.setup("Mode", ["A", "B", "C"] as Array[String], "t.seg", 0)
	add_child(s)
	var got := []
	s.chosen.connect(func(i: int, v: String) -> void: got.append([i, v]))
	s.button(2).pressed.emit()
	assert_int(s.index).is_equal(2)
	assert_str(s.button(2).accessibility_description).is_equal("Selected")
	assert_str(s.button(0).accessibility_description).is_equal("")
	assert_array(got).contains_exactly([[2, "C"]])


func test_stepper_clamps_and_disables_at_the_ends() -> void:
	var s: KuiStepper = auto_free(KuiStepper.new())
	s.setup("Scenes", "t.step", 1, 5, 5)
	add_child(s)
	assert_bool(s._plus.disabled).is_true()
	s.set_value(99)
	assert_int(s.value).is_equal(5)
	s.set_value(0)
	assert_int(s.value).is_equal(1)
	assert_bool(s._minus.disabled).is_true()
	assert_str(s._label.accessibility_name).is_equal("Scenes: 1")


func test_swatch_names_its_colour_and_marks_selection_without_colour() -> void:
	var sw: KuiSwatch = auto_free(KuiSwatch.new())
	sw.setup("#FF6B5A", "t.sw")
	add_child(sw)
	assert_str(sw.accessibility_name).is_equal("Colour: Coral")
	sw.button_pressed = true
	assert_str(sw.text).is_equal("✓")
	assert_str(sw.accessibility_description).is_equal("Selected")


func test_inline_message_has_a_word_prefix_and_live_region() -> void:
	var m: KuiInlineMessage = auto_free(KuiInlineMessage.new())
	m.setup(KuiInlineMessage.Kind.ERROR, "Could not save.", "t.msg", "Try again")
	add_child(m)
	assert_str(m.message()).is_equal("Problem: Could not save.")
	assert_int(m.accessibility_live).is_equal(AccessibilityServer.LIVE_POLITE)
	var retried := [false]
	m.retry.connect(func() -> void: retried[0] = true)
	m._retry.pressed.emit()
	assert_bool(retried[0]).is_true()


func test_empty_state_always_offers_an_action() -> void:
	var e: KuiEmptyState = auto_free(KuiEmptyState.new())
	e.setup("Nothing here yet", "Make one.", "Make a character", "t.empty")
	add_child(e)
	var fired := [false]
	e.action.connect(func() -> void: fired[0] = true)
	e._button.pressed.emit()
	assert_bool(fired[0]).is_true()


func test_glow_button_blooms_on_press_and_fades_back() -> void:
	var theme_root: Control = auto_free(Control.new())
	theme_root.theme = KuiTheme.build(true)
	add_child(theme_root)
	var b := KuiButton.new()
	b.style = KuiButton.Style.SECONDARY
	b.text = "Say hello"
	b.glow = true
	b.press_scale = 0.95
	theme_root.add_child(b)
	b.button_down.emit()
	assert_float(b.glow_amount).is_equal(1.0)
	var halo := b.get_theme_stylebox(&"normal") as StyleBoxFlat
	assert_int(halo.shadow_size).is_equal(KuiButton.GLOW_SIZE)
	assert_float(halo.shadow_color.a).is_greater(0.0)
	b.button_up.emit()
	await get_tree().create_timer(KuiButton.GLOW_SECONDS + 0.2).timeout
	assert_float(b.glow_amount).is_equal(0.0)
	assert_int((b.get_theme_stylebox(&"normal") as StyleBoxFlat).shadow_size).is_equal(0)
	assert_vector(b.scale).is_equal_approx(Vector2.ONE, Vector2.ONE * 0.01)


func test_glow_stays_but_scale_does_not_under_reduced_motion() -> void:
	BrandSettings.reduced_motion = true
	var b: KuiButton = auto_free(KuiButton.new())
	b.glow = true
	add_child(b)
	b.theme = KuiTheme.build(true)
	b.button_down.emit()
	assert_vector(b.scale).is_equal(Vector2.ONE)
	assert_float(b.glow_amount).is_equal(1.0)
