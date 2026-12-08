extends GdUnitTestSuite
## KUI V2 foundation (Studios V2 / Creative Hub V2, Sponsor-led direction):
## glass panel, line icons, rail and tab bar, tiles, gold and round buttons.

const RAIL := [["body", "Body", &"person"], ["face", "Face", &"face"], ["hair", "Hair", &"hair"]]


func after_test() -> void:
	KuiGlass.solid = false


func _holder() -> Control:
	var c: Control = auto_free(Control.new())
	c.size = Vector2(1180, 820)
	add_child(c)
	return c


func test_icon_names_are_unique_and_all_draw() -> void:
	var seen := {}
	var h := _holder()
	for n in KuiLineIcon.NAMES:
		assert_bool(seen.has(n)).override_failure_message("duplicate icon %s" % n).is_false()
		seen[n] = true
		var i := KuiLineIcon.make(n, 24.0)
		h.add_child(i)
		assert_float(i.size.x).is_equal(24.0)
	await get_tree().process_frame


func test_rail_selects_first_item_and_emits_only_on_change() -> void:
	var g := KuiNavGroup.make(RAIL, true, KuiNavItem.Layout.ROW)
	_holder().add_child(g)
	assert_str(String(g.selected_id)).is_equal("body")
	assert_bool(g.item(&"body").button_pressed).is_true()
	var got: Array[StringName] = []
	g.picked.connect(func(id: StringName) -> void: got.append(id))
	g.item(&"hair").emit_signal(&"pressed")
	g.item(&"hair").emit_signal(&"pressed")
	assert_array(got).is_equal([&"hair"] as Array[StringName])
	assert_bool(g.select(&"face")).is_true()
	assert_bool(g.item(&"face").button_pressed).is_true()
	assert_bool(g.item(&"body").button_pressed).is_false()
	assert_str(g.item(&"face").accessibility_description).is_equal("Selected")
	assert_bool(g.select(&"nope")).is_false()
	assert_array(got).has_size(1)


func test_nav_items_are_named_and_meet_touch_size() -> void:
	for layout in [KuiNavItem.Layout.ROW, KuiNavItem.Layout.STACK, KuiNavItem.Layout.ICON]:
		var g := KuiNavGroup.make(RAIL, layout != KuiNavItem.Layout.STACK, layout)
		_holder().add_child(g)
		for id in g.ids():
			var it := g.item(id)
			assert_str(it.accessibility_name).is_not_empty()
			assert_str(Kui.test_id(it)).is_equal("nav.%s" % id)
			assert_float(it.custom_minimum_size.y).is_greater_equal(Tokens.TOUCH_MIN)
			assert_float(it.custom_minimum_size.x).is_greater_equal(Tokens.TOUCH_MIN)


func test_tile_selected_state_is_shape_and_speech_not_colour_only() -> void:
	var t := KuiTile.make("Regular", "body.preset.1", KuiLineIcon.make(&"person", 40.0))
	_holder().add_child(t)
	t.set_selected(false)
	assert_str(t.accessibility_description).is_empty()
	t.set_selected(true)
	assert_bool(t.is_selected()).is_true()
	assert_str(t.accessibility_description).is_equal("Selected")
	var badge_visible := false
	for c in t.get_children():
		if c is Panel and (c as Panel).visible:
			badge_visible = true
	assert_bool(badge_visible).is_true()


func test_buttons_are_named_and_touch_sized() -> void:
	var h := _holder()
	var save := KuiGoldButton.make("Save", &"check", "edit.save")
	var back := KuiRoundButton.make(&"back", "Back", "nav.back")
	h.add_child(save)
	h.add_child(back)
	assert_str(save.accessibility_name).is_equal("Save")
	assert_str(Kui.test_id(back)).is_equal("nav.back")
	assert_float(save.custom_minimum_size.y).is_greater_equal(Tokens.TOUCH_MIN)
	assert_float(back.custom_minimum_size.x).is_greater_equal(Tokens.TOUCH_MIN)


func test_glass_fills_its_rect_and_falls_back_to_solid() -> void:
	var g := KuiGlass.new()
	var inner := Control.new()
	inner.custom_minimum_size = Vector2(100, 40)
	g.add_child(inner)
	var h := _holder()
	h.add_child(g)
	g.size = Vector2(300, 200)
	await get_tree().process_frame
	assert_vector(g.face().size).is_equal(Vector2(300, 200))
	assert_vector(inner.position).is_equal(Vector2(g.padding, g.padding))
	assert_object(g.face().material).is_not_null()
	KuiGlass.solid = true
	var s := KuiGlass.new()
	h.add_child(s)
	assert_bool(s.face().visible).is_false()
