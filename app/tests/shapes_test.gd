extends GdUnitTestSuite
## PR-13 shapes and colours: AC-F02.1 to AC-F02.4, AC-F02.6, AC-F02.7.

const ROOT := "user://test_shapes"
var _nodes: Array[Node] = []


func after_test() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()
	OS.move_to_trash(ProjectSettings.globalize_path(ROOT))


func _studio() -> ShapesStudio:
	var s := ShapesStudio.new(ProjectStore.new(ROOT))
	add_child(s)
	_nodes.append(s)
	return s


func test_exactly_20_unique_shapes_in_four_categories_of_five() -> void:
	var cat := ShapeCatalog.load_default()
	assert_int(cat.shapes.size()).is_equal(20)
	var ids := {}
	var names := {}
	for s in cat.shapes:
		ids[s["id"]] = true
		names[s["name"]] = true
		assert_str(s["id"]).is_equal("shape." + String(s["name"]).to_lower().replace(" ", "-"))
	assert_int(ids.size()).is_equal(20)
	assert_int(names.size()).is_equal(20)
	assert_int(cat.categories.size()).is_equal(4)
	for c in cat.categories:
		assert_int(cat.in_category(c["id"]).size()).is_equal(5)
	assert_bool(cat.has_shape("shape.lightning-bolt")).is_true()


func test_exactly_48_unique_colours_in_six_groups_of_eight() -> void:
	var p := PaletteCatalog.load_default()
	assert_int(p.colours.size()).is_equal(48)
	var hexes := {}
	for c in p.colours:
		hexes[c["hex"]] = true
		assert_str(c["name"]).is_not_empty()
	assert_int(hexes.size()).is_equal(48)
	assert_int(p.groups.size()).is_equal(6)
	for g in p.groups:
		assert_int(p.in_group(g["id"]).size()).is_equal(8)
	assert_array(p.groups.map(func(g: Dictionary) -> String: return g["name"])).is_equal(["Basic", "Vibrant", "Pastel", "Skin tones", "Nature", "Neutral"])


func test_every_shape_has_real_geometry_inside_the_box() -> void:
	for s in ShapeCatalog.load_default().shapes:
		var pts := ShapeGeometry.outline(s["id"])
		assert_bool(pts.size() >= 3).override_failure_message(s["id"] + " has no outline").is_true()
		var box := Rect2(pts[0], Vector2.ZERO)
		for p in pts:
			box = box.expand(p)
		assert_bool(box.size.x > 0.3 and box.size.y > 0.3).override_failure_message(s["id"] + " is too small").is_true()
		assert_bool(box.size.x <= 1.02 and box.size.y <= 1.02).override_failure_message(s["id"] + " is too big").is_true()


func test_project_with_shapes_round_trips_and_old_projects_migrate() -> void:
	var p := Project.new("p1", "x")
	var item := ShapeItem.new("s1", "shape.star")
	item.group = "g1"
	item.rotation_deg = -45
	p.shapes.append(item)
	var back: Project = Project.from_json(p.to_json())["value"]
	assert_dict(back.shapes[0].to_dict()).is_equal(item.to_dict())
	var old := '{"schemaVersion":1,"id":"p","name":"x","revision":3,"characters":[]}'
	var res := Project.from_json(old)
	assert_bool(res["ok"]).is_true()
	assert_int(res["value"].shapes.size()).is_equal(0)


func test_bad_shape_data_is_rejected_on_load() -> void:
	var bad := ['{"schemaVersion":2,"id":"p","name":"x","revision":0,"characters":[],"shapes":[{"id":"s1","shape_id":"shape.star","fill":"nope","outline":"#000000","alpha_pct":100,"rotation_deg":0,"size_pct":100,"x":1,"y":1,"group":""}]}',
		'{"schemaVersion":2,"id":"p","name":"x","revision":0,"characters":[],"shapes":[{"id":"s1","shape_id":"shape.star","fill":"#FFFFFF","outline":"#000000","alpha_pct":5,"rotation_deg":0,"size_pct":100,"x":1,"y":1,"group":""}]}',
		'{"schemaVersion":2,"id":"p","name":"x","revision":0,"characters":[],"shapes":{}}']
	for text in bad:
		assert_bool(Project.from_json(text)["ok"]).is_false()


func test_place_edit_layer_group_remove_with_undo() -> void:
	var s := _studio()
	assert_bool(s.place("shape.circle", 200, 200)).is_true()
	assert_bool(s.place("shape.heart", 600, 600)).is_true()
	assert_int(s.project.shapes.size()).is_equal(2)
	assert_bool(s.set_fill("#FF2D87")).is_true()
	assert_str(s.selected_item().fill).is_equal("#FF2D87")
	assert_bool(s.set_look(60, 45, 150, 650, 600)).is_true()
	assert_int(s.selected_item().size_pct).is_equal(150)
	assert_bool(s.move_layer(1)).is_false()  # already in front
	assert_bool(s.move_layer(-1)).is_true()
	assert_str(s.project.shapes[0].shape_id).is_equal("shape.heart")
	assert_bool(s.group_with_below()).is_false()  # nothing below
	s.select(s.project.shapes[1].id)
	assert_bool(s.group_with_below()).is_true()
	assert_str(s.project.shapes[0].group).is_not_empty()
	assert_bool(s.ungroup()).is_true()
	assert_str(s.project.shapes[0].group).is_empty()
	assert_bool(s.remove_selected()).is_true()
	for i in 9:
		s.undo()
	assert_int(s.project.shapes.size()).is_equal(0)
	for i in 3:
		s.redo()
	assert_int(s.project.shapes.size()).is_equal(2)


func test_rejects_colours_outside_the_palette_and_numbers_outside_limits() -> void:
	var s := _studio()
	s.place("shape.star")
	var before := s.selected_item().to_dict()
	assert_bool(s.set_fill("#123456")).is_false()
	assert_bool(s.set_look(5, 0, 100, 500, 500)).is_false()
	assert_bool(s.set_look(100, 400, 100, 500, 500)).is_false()
	assert_bool(s.set_look(100, 0, 1000, 500, 500)).is_false()
	assert_bool(s.set_look(100, 0, 100, 5000, 500)).is_false()
	assert_dict(s.selected_item().to_dict()).is_equal(before)
	assert_bool(s.place("shape.dragon")).is_false()
	assert_int(s.project.shapes.size()).is_equal(1)


func test_save_and_reopen_keeps_the_board() -> void:
	var s := _studio()
	s.place("shape.cloud", 300, 400)
	s.set_outline("#212121")
	assert_bool(s.save()).is_true()
	var again := _studio()
	assert_int(again.project.shapes.size()).is_equal(1)
	assert_str(again.project.shapes[0].shape_id).is_equal("shape.cloud")
	assert_int(again.project.shapes[0].x).is_equal(300)


func test_palette_shows_eight_swatches_per_group_with_names() -> void:
	var picker := PalettePicker.new()
	add_child(picker)
	_nodes.append(picker)
	var p := PaletteCatalog.load_default()
	picker.setup(p, "Fill", "t")
	assert_int(picker.swatch_count()).is_equal(8)
	for g in p.groups:
		picker.show_group(g["id"])
		assert_int(picker.swatch_count()).is_equal(8)
