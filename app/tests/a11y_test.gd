extends GdUnitTestSuite
## Screen-reader support (PR-07, gate G03). These tests prove the accessible
## tree is complete and truthful in CI. They cannot prove how VoiceOver or
## TalkBack speak it: that needs a physical device and is recorded as NOT
## TESTED until the Sponsor supplies device evidence.


func after_test() -> void:
	BrandSettings.reduced_motion = false


func _proof() -> AssemblyProof:
	var p: AssemblyProof = auto_free(AssemblyProof.new())
	add_child(p)
	return p


func test_every_catalogue_colour_has_a_spoken_name() -> void:
	var cat := PartCatalog.load_default()
	assert_int(cat.colours.size()).is_greater(0)
	for hex in cat.colours:
		var spoken := A11y.colour_name(hex)
		assert_str(spoken).override_failure_message("no spoken name for " + hex).is_not_empty()
		assert_bool(spoken.begins_with("#")).is_false()


func test_spoken_names_are_distinct() -> void:
	var cat := PartCatalog.load_default()
	var seen := {}
	for hex in cat.colours:
		seen[A11y.colour_name(hex)] = true
	assert_int(seen.size()).is_equal(cat.colours.size())


func test_audit_passes_on_the_assembly_screen() -> void:
	var p := _proof()
	assert_array(A11y.audit(p)).is_empty()


func test_audit_catches_nameless_and_hex_named_buttons() -> void:
	var root: Control = auto_free(Control.new())
	add_child(root)
	var bare := Button.new()
	root.add_child(bare)
	var hexed := Button.new()
	hexed.accessibility_name = "#FF6B5A"
	root.add_child(hexed)
	var surface := SubViewportContainer.new()
	root.add_child(surface)
	assert_int(A11y.audit(root).size()).is_equal(4)


func test_stage_description_follows_the_character() -> void:
	var p := _proof()
	assert_str(p.stage_area.accessibility_description).is_equal("Kato, coral body, wearing no hat.")
	assert_bool(p.put_on("hat_crown")).is_true()
	assert_str(p.stage_area.accessibility_description).contains("crown hat")
	p.undo()
	assert_str(p.stage_area.accessibility_description).contains("no hat")
	p.set_body_colour("#2DD4BF")
	assert_str(p.stage_area.accessibility_description).contains("teal body")


func test_status_line_is_a_polite_live_region() -> void:
	var p := _proof()
	assert_int(p._message.accessibility_live).is_equal(AccessibilityServer.LIVE_POLITE)


func test_selected_swatch_says_so() -> void:
	var p := _proof()
	p.set_body_colour("#6540C9")
	var selected := 0
	for sw in p._swatches:
		if sw.accessibility_description == "Selected":
			selected += 1
			assert_str(sw.accessibility_name).contains("Violet")
	assert_int(selected).is_equal(1)


func test_say_hello_is_reachable_without_touching_the_stage() -> void:
	var p := _proof()
	var button := p._hello
	assert_str(button.accessibility_name).is_equal("Say hello")
	button.pressed.emit()
	assert_str(p._message.text).is_equal("Kato says hi!")
	assert_str(String(p.last_feedback)).is_equal("hello")
	# The status line is the live region that speaks it; the bubble is named the same.
	assert_int(p._message.accessibility_live).is_equal(AccessibilityServer.LIVE_POLITE)
	assert_str(p._bubble.accessibility_name).is_equal("Kato says hi!")


func test_every_drag_has_a_tap_alternative_and_says_how() -> void:
	var p := _proof()
	for tile in p._tiles:
		assert_str(tile.accessibility_description).contains("Put on")
		tile.pressed.emit()
		assert_bool(p._put_on.disabled).is_false()
		assert_bool(p.put_on(tile.part_id)).is_true()


func test_system_reduce_animation_is_read_without_forcing_motion_back_on() -> void:
	BrandSettings.reduced_motion = true
	A11y.apply_system_preferences()
	assert_bool(BrandSettings.reduced_motion).is_true()
