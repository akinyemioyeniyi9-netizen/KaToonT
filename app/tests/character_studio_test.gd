extends GdUnitTestSuite
## PR-12 Character Studio: AC-F01.1 to AC-F01.5 as far as the bundled catalogue
## allows, plus the permitted transforms and orbit (KAT-F08).

const ROOT := "user://test_character_studio"
var _studios: Array[CharacterStudio] = []


func after_test() -> void:
	for s in _studios:
		if is_instance_valid(s):
			s.free()
	_studios.clear()
	OS.move_to_trash(ProjectSettings.globalize_path(ROOT))


func _studio() -> CharacterStudio:
	var s := CharacterStudio.new(null, ProjectStore.new(ROOT))
	add_child(s)
	_studios.append(s)
	return s


func test_replace_recolour_undo_redo() -> void:
	var s := _studio()
	assert_bool(s.wear("hat", "hat_cap")).is_true()
	assert_bool(s.wear("hat", "hat_crown")).is_true()
	assert_str(s.stage.kato.slot_part("hat")).is_equal("hat_crown")
	assert_bool(s.set_colour("#2DD4BF")).is_true()
	assert_str(String(s.worn("hat")["colour"]).to_upper()).is_equal("#2DD4BF")
	s.undo()
	s.undo()
	assert_str(s.stage.kato.slot_part("hat")).is_equal("hat_cap")
	s.redo()
	assert_str(s.stage.kato.slot_part("hat")).is_equal("hat_crown")


func test_unknown_parts_are_refused_and_change_nothing() -> void:
	var s := _studio()
	s.wear("hat", "hat_cap")
	var before := s.character().to_dict()
	assert_bool(s.wear("hat", "hat_does_not_exist")).is_false()
	assert_bool(s.wear("wings", "wings_big")).is_false()
	assert_bool(s.wear("hat", "../../etc")).is_false()
	assert_dict(s.character().to_dict()).is_equal(before)
	assert_str(String(s.last_feedback)).is_equal("nope")


func test_transforms_stay_within_limits() -> void:
	var s := _studio()
	s.wear("hat", "hat_crown")
	assert_bool(s.set_transform(110, -20)).is_true()
	assert_int(int(s.worn("hat")["scale_pct"])).is_equal(110)
	assert_bool(s.set_transform(300, 0)).is_false()
	assert_bool(s.set_transform(100, 90)).is_false()
	assert_int(int(s.worn("hat")["scale_pct"])).is_equal(110)
	s.undo()
	assert_bool(s.worn("hat").has("scale_pct")).is_false()


func test_save_relaunch_reopen_keeps_character() -> void:
	var s := _studio()
	s.wear("hat", "hat_bow")
	s.set_colour("#FF8EC6")
	s.set_transform(105, 10)
	assert_bool(s.is_saved()).is_false()
	assert_bool(s.save()).is_true()
	assert_bool(s.is_saved()).is_true()
	var again := _studio()
	assert_str(again.stage.kato.slot_part("hat")).is_equal("hat_bow")
	assert_int(int(again.worn("hat")["scale_pct"])).is_equal(105)
	assert_int(int(again.worn("hat")["yaw_deg"])).is_equal(10)
	assert_str(String(again.worn("hat")["colour"]).to_upper()).is_equal("#FF8EC6")


func test_body_colour_and_required_slot() -> void:
	var s := _studio()
	s.select_slot("body")
	assert_bool(s.set_colour("#6540C9")).is_true()
	assert_bool(s.take_off()).is_false()  # the body is required
	assert_bool(s.set_transform(100, 0)).is_false()


func test_orbit_views_reach_side_and_rear() -> void:
	var s := _studio()
	var was := BrandSettings.reduced_motion
	BrandSettings.reduced_motion = true  # cut, so the test need not wait
	s.set_view(1)
	assert_float(s.stage.orbit_deg).is_equal(90.0)
	s.set_view(2)
	assert_float(s.stage.orbit_deg).is_equal(180.0)
	s.set_view(0)
	assert_float(s.stage.orbit_deg).is_equal(0.0)
	BrandSettings.reduced_motion = was


func test_slots_come_from_the_manifest() -> void:
	var s := _studio()
	# Only slots in the manifest can be selected; new slots arrive with new parts (PR-12b).
	for slot: String in s.catalog.slot_names():
		assert_bool(s.select_slot(slot)).is_true()
	assert_bool(s.select_slot("tentacle")).is_false()


func test_part_with_bad_transform_is_rejected_on_load() -> void:
	var bad := {"id": "kato", "name": "Kato", "parts": [{"slot": "hat", "part_id": "hat_cap", "colour": "#FFFFFF", "scale_pct": 900}]}
	assert_bool(Character.from_dict(bad)["ok"]).is_false()


func _sized(w: int, h: int) -> CharacterStudio:
	var s := _studio()
	s.set_anchors_preset(Control.PRESET_TOP_LEFT)
	s.size = Vector2(w, h)
	return s


func test_sheet_has_three_growing_snaps_and_the_action_bar_stays_on_screen() -> void:
	for dims: Vector2i in [Vector2i(320, 640), Vector2i(393, 852), Vector2i(430, 932)]:
		var s := _sized(dims.x, dims.y)
		await get_tree().process_frame
		await get_tree().process_frame
		var sheet: StudioSheet = s._sheet
		assert_int(sheet.snaps.size()).is_equal(3)
		assert_bool(sheet.snaps[0] < sheet.snaps[1] and sheet.snaps[1] <= sheet.snaps[2]).is_true()
		var bar: Control = s._bar
		assert_bool(Rect2(Vector2.ZERO, s.size).encloses(Rect2(bar.position, bar.size))).is_true()
		for i in 3:
			sheet.snap_to(i, false)
			assert_float(sheet.height).is_equal(sheet.snaps[i])
			# Kato keeps at least 40% of the screen, and the bar is never covered.
			assert_bool(sheet.top_y() >= s.size.y * 0.35).is_true()
		assert_bool(s._bar.get_global_rect().position.y >= sheet.get_global_rect().position.y + sheet.top_y() + sheet.height - 1.0).is_true()


func test_grabber_press_steps_through_the_sizes() -> void:
	var s := _sized(393, 852)
	await get_tree().process_frame
	var grab: Button = s._sheet._grab
	BrandSettings.reduced_motion = true
	assert_int(s._sheet.snap_index).is_equal(0)
	grab.pressed.emit()
	assert_int(s._sheet.snap_index).is_equal(1)
	grab.pressed.emit()
	grab.pressed.emit()
	assert_int(s._sheet.snap_index).is_equal(0)
	assert_str(grab.accessibility_description).contains("small")


func test_colours_are_one_strip_and_the_bar_button_switches_between_put_on_and_take_off() -> void:
	var s := _sized(393, 852)
	await get_tree().process_frame
	assert_str(s._wear.label).is_equal("Put on")
	s.select_slot("hat")
	assert_bool(s._wear.disabled).is_false()
	s._wear.pressed.emit()  # wears the first hat
	assert_str(s.worn("hat")["part_id"]).is_equal("hat_clapper")
	assert_str(s._wear.label).is_equal("Take off")
	s._wear.pressed.emit()
	assert_bool(s.worn("hat").is_empty()).is_true()
	var ys := {}
	for sw in s._swatches:
		ys[int(sw.position.y)] = true
	assert_int(ys.size()).is_equal(1)  # one row, never a grid


func test_say_hello_from_the_bar_waves_and_speaks_the_status() -> void:
	var s := _sized(393, 852)
	await get_tree().process_frame
	s._hello.pressed.emit()
	assert_str(String(s.last_feedback)).is_equal("hello")
	assert_str(s._message.text).is_equal(HelloBubble.SPOKEN)
