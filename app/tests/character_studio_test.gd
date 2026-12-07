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
