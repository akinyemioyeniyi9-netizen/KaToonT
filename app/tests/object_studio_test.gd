extends GdUnitTestSuite
## PR-14 Object Studio: AC-F03.1 to AC-F03.4 (assemble, transform, material, group,
## ungroup, duplicate, undo and redo; save and reopen; no cross-object edits;
## invalid input refused without changing anything).

const ROOT := "user://test_object_studio"
var _studios: Array[ObjectStudio] = []


func after_test() -> void:
	for s in _studios:
		if is_instance_valid(s):
			s.free()
	_studios.clear()
	OS.move_to_trash(ProjectSettings.globalize_path(ROOT))


func _studio() -> ObjectStudio:
	var s := ObjectStudio.new(ProjectStore.new(ROOT))
	s.set_anchors_preset(Control.PRESET_TOP_LEFT)
	s.size = Vector2(393, 852)
	add_child(s)
	_studios.append(s)
	return s


func test_assemble_change_group_ungroup_duplicate_undo_redo() -> void:
	var s := _studio()
	assert_bool(s.add_piece("prim.cube")).is_true()
	assert_bool(s.add_piece("prim.sphere")).is_true()
	assert_int(s.pieces().size()).is_equal(2)
	var second := s.selected
	assert_bool(s.set_colour("#FF6B5A")).is_true()
	assert_bool(s.set_finish("metal")).is_true()
	assert_bool(s.set_field("yaw_deg", 45)).is_true()
	assert_bool(s.set_field("size_pct", 150)).is_true()
	assert_str(s.piece(second).finish).is_equal("metal")
	assert_int(s.piece(second).size_pct).is_equal(150)
	assert_bool(s.toggle_group()).is_true()
	assert_str(s.piece(second).group).is_not_equal("")
	assert_bool(s.toggle_group()).is_true()  # ungroup
	assert_str(s.piece(second).group).is_equal("")
	assert_bool(s.duplicate_piece()).is_true()
	assert_int(s.pieces().size()).is_equal(3)
	s.undo()
	assert_int(s.pieces().size()).is_equal(2)
	s.redo()
	assert_int(s.pieces().size()).is_equal(3)


func test_stage_shows_one_node_per_piece_and_highlights_the_selected_one() -> void:
	var s := _studio()
	s.add_piece("prim.cube")
	s.add_piece("prim.cone")
	await get_tree().process_frame
	assert_int(s._root3d.get_child_count()).is_equal(2)
	var lit := 0
	for n: MeshInstance3D in s._root3d.get_children():
		if (n.material_override as StandardMaterial3D).emission_enabled:
			lit += 1
	assert_int(lit).is_equal(1)


func test_grouped_piece_moves_the_whole_group() -> void:
	var s := _studio()
	s.add_piece("prim.cube")
	var first := s.selected
	s.add_piece("prim.sphere")
	var second := s.selected
	s.toggle_group()
	var before := s.piece(first).x
	assert_bool(s.set_field("x", s.piece(second).x + 20)).is_true()
	assert_int(s.piece(first).x).is_equal(before + 20)


func test_invalid_input_is_refused_and_changes_nothing() -> void:
	var s := _studio()
	s.add_piece("prim.cube")
	var rev := s.project.revision
	assert_bool(s.add_piece("prim.nope")).is_false()
	assert_bool(s.set_colour("not a colour")).is_false()
	assert_bool(s.set_field("size_pct", 5000)).is_false()
	assert_bool(s.set_field("x", 100000)).is_false()
	assert_bool(s.new_from_preset("preset.nope")).is_false()
	assert_bool(s.select_piece("c999")).is_false()
	assert_int(s.project.revision).is_equal(rev)
	s.select_piece("")
	assert_bool(s.set_colour("#FF6B5A")).is_false()  # nothing selected
	assert_bool(s.toggle_group()).is_false()
	assert_bool(s.delete_piece()).is_false()
	assert_str(String(s.last_feedback)).is_equal("nope")


func test_grouping_the_first_piece_alone_is_refused() -> void:
	var s := _studio()
	s.add_piece("prim.cube")
	assert_bool(s.toggle_group()).is_false()
	assert_str(s.piece(s.selected).group).is_equal("")


func test_duplicate_object_shares_no_state_with_the_original() -> void:
	var s := _studio()
	s.add_piece("prim.cube")
	var original := s.object_id
	var piece_id := s.selected
	s.duplicate_object()
	assert_str(s.object_id).is_not_equal(original)
	s.select_piece(s.pieces()[0].id)
	s.set_colour("#2DD4BF")
	assert_str(s.project.objects[original].component(piece_id).colour.to_upper()).is_not_equal("#2DD4BF")
	assert_bool(s.project.objects[original].components[0] != s.current().components[0]).is_true()


func test_presets_start_new_objects_with_pieces() -> void:
	var s := _studio()
	var ids := s.catalog.preset_ids()
	assert_int(ids.size()).is_greater_equal(5)
	for id in ids:
		assert_bool(s.new_from_preset(id)).is_true()
		assert_int(s.pieces().size()).is_greater_equal(2)
	var again := s.catalog.make_from_preset(ids[0], "x1")
	assert_bool(again != null).is_true()
	assert_bool(again != s.catalog.make_from_preset(ids[0], "x2")).is_true()


func test_delete_piece_and_undo() -> void:
	var s := _studio()
	s.add_piece("prim.cube")
	s.add_piece("prim.cone")
	assert_bool(s.delete_piece()).is_true()
	assert_int(s.pieces().size()).is_equal(1)
	assert_str(s.selected).is_equal("")
	s.undo()
	assert_int(s.pieces().size()).is_equal(2)


func test_save_relaunch_reopen_and_edit_one_piece() -> void:
	var s := _studio()
	s.add_piece("prim.cube")
	s.add_piece("prim.torus")
	var ring := s.selected
	s.set_colour("#FFB020")
	assert_bool(s.is_saved()).is_false()
	assert_bool(s.save()).is_true()
	assert_bool(s.is_saved()).is_true()
	var t := _studio()
	assert_int(t.pieces().size()).is_equal(2)
	assert_str(t.piece(ring).colour.to_upper()).is_equal("#FFB020")
	t.select_piece(ring)
	assert_bool(t.set_field("z", 10)).is_true()
	assert_int(t.piece(ring).z).is_equal(10)


func test_fit_controls_follow_the_selected_piece_and_the_dock_stays_on_screen() -> void:
	for dims: Vector2i in [Vector2i(320, 640), Vector2i(393, 852), Vector2i(430, 932)]:
		var s := _studio()
		s.size = Vector2(dims)
		s.add_piece("prim.cube")
		s.set_fit_open(true)
		s.set_field("size_pct", 200)
		for i in 8:
			await get_tree().process_frame
		assert_int(s._steps["size_pct"].value).is_equal(10)
		var screen := Rect2(Vector2.ZERO, s.size)
		assert_bool(screen.encloses(Rect2(s._dock.position, s._dock.size))).is_true()
		assert_bool(s._dock.position.y > s.size.y * 0.3).is_true()
		s.queue_free()


func test_project_schema_3_round_trips_and_older_projects_migrate() -> void:
	var p := Project.new("o1", "Objects")
	var o := ObjectDef.new("obj1", "Thing")
	o.components.append(ObjectComponent.new("c1", "prim.cube"))
	p.objects["obj1"] = o
	var back := Project.from_dict(p.to_dict())
	assert_bool(back["ok"]).is_true()
	assert_int(back["value"].objects["obj1"].components.size()).is_equal(1)
	var old := {"schemaVersion": 2, "id": "old", "name": "Old", "revision": 1, "characters": [], "shapes": []}
	var migrated := Migrations.migrate(old, 2)
	assert_bool(migrated.has("objects")).is_true()


func test_a_project_with_a_bad_object_is_refused() -> void:
	var d := Project.new("o1", "Objects").to_dict()
	d["objects"] = [{"id": "obj1", "name": "Thing", "components": [{"id": "c1", "primitive": "prim.cube", "size_pct": 5000}]}]
	assert_bool(Project.from_dict(d)["ok"]).is_false()
