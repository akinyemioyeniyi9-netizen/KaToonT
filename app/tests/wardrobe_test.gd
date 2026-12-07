extends GdUnitTestSuite
## PR-12b wearable parts: skinned parts bind to Kato's own skeleton, a worn
## part hides the built-in ears or tail it replaces, tints follow the part or
## the body colour, and the Studio recolours plush parts through the body.

const ROOT := "user://test_wardrobe"
const SKINNED := ["ears", "eyewear", "neck", "feet", "tail"]


func after_test() -> void:
	OS.move_to_trash(ProjectSettings.globalize_path(ROOT))


func _view() -> KatoView:
	var v: KatoView = auto_free(KatoView.new())
	add_child(v)
	return v


func _builtin_visible(v: KatoView, node: String) -> bool:
	return (v.find_child(node.validate_node_name(), true, false) as Node3D).visible


func test_catalogue_has_the_new_slots_with_files_and_thumbnails() -> void:
	var cat := PartCatalog.load_default()
	for slot: String in SKINNED:
		assert_str(String(cat.slot_info(slot)["attach"])).is_equal("skinned")
		var made := 0
		for id in cat.parts_in(slot):
			var spec := cat.part(slot, id)
			assert_bool(ResourceLoader.exists(spec["thumbnail"])).override_failure_message(id).is_true()
			if spec.has("file"):
				made += 1
				assert_bool(ResourceLoader.exists(spec["file"])).override_failure_message(id).is_true()
		assert_int(made).is_greater_equal(2)


func test_every_part_binds_to_kato_skeleton() -> void:
	var v := _view()
	var cat := v.catalog
	for slot: String in SKINNED:
		for id in cat.parts_in(slot):
			if not cat.part(slot, id).has("file"):
				continue
			v.set_slot_part(slot, id, Color.WHITE)
			var meshes := v.slot_root(slot).find_children("*", "MeshInstance3D", true, false)
			assert_int(meshes.size()).override_failure_message(id).is_greater(0)
			for mi: MeshInstance3D in meshes:
				assert_object(mi.get_node(mi.skeleton)).override_failure_message(id).is_same(v.skeleton)
				assert_object(mi.skin).is_not_null()
				for b in mi.skin.get_bind_count():
					assert_int(v.skeleton.find_bone(mi.skin.get_bind_name(b))).override_failure_message(id).is_not_equal(-1)


func test_worn_ears_hide_kato_ears_and_built_in_brings_them_back() -> void:
	var v := _view()
	assert_bool(_builtin_visible(v, "Kato_Ear.L")).is_true()
	v.set_slot_part("ears", "ears_bunny", Color.WHITE)
	assert_bool(_builtin_visible(v, "Kato_Ear.L")).is_false()
	assert_bool(_builtin_visible(v, "Kato_EarInner.R")).is_false()
	v.set_slot_part("ears", "ears_kato", Color.WHITE)
	assert_bool(_builtin_visible(v, "Kato_Ear.L")).is_true()
	assert_int(v.slot_root("ears").get_child_count()).is_equal(0)
	v.set_slot_part("tail", "tail_fox", Color.WHITE)
	assert_bool(_builtin_visible(v, "Kato_Tail")).is_false()
	v.set_slot_part("tail", "", Color.WHITE)
	assert_bool(_builtin_visible(v, "Kato_Tail")).is_true()


func test_part_tint_and_body_tint() -> void:
	var v := _view()
	v.set_slot_part("feet", "shoes_trainers", Color.RED)
	var tinted := 0
	for mi: MeshInstance3D in v.slot_root("feet").find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(s) as StandardMaterial3D
			if m != null and m.albedo_color == Color.RED:
				tinted += 1
	assert_int(tinted).is_greater(0)
	v.set_slot_part("ears", "ears_cat", Color.WHITE)
	v.set_body_colour(Color.BLUE)
	var follows := 0
	for mi: MeshInstance3D in v.slot_root("ears").find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(s) as ShaderMaterial
			if m != null and m.get_shader_parameter(&"albedo") == Color.BLUE:
				follows += 1
	assert_int(follows).is_greater(0)


func test_studio_recolours_plush_parts_through_the_body() -> void:
	var s: CharacterStudio = auto_free(CharacterStudio.new(null, ProjectStore.new(ROOT)))
	add_child(s)
	assert_bool(s.select_slot("ears")).is_true()
	assert_bool(s.wear("ears", "ears_bunny")).is_true()
	assert_bool(s.set_colour("#2DD4BF")).is_true()
	assert_str(String(s.worn("body")["colour"]).to_upper()).is_equal("#2DD4BF")
	assert_bool(s.select_slot("neck")).is_true()
	assert_bool(s.wear("neck", "scarf_knit")).is_true()
	assert_bool(s.set_colour("#FFB020")).is_true()
	assert_str(String(s.worn("neck")["colour"]).to_upper()).is_equal("#FFB020")
	s.undo()
	assert_str(String(s.worn("neck")["colour"]).to_upper()).is_not_equal("#FFB020")
