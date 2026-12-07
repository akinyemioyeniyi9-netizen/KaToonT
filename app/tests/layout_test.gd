extends GdUnitTestSuite
## Narrow phone layout: nothing may run off the right edge (regression for the
## clipped button row found on an iPhone, 7 Dec 2026).


func _proof_at(width: int) -> AssemblyProof:
	var holder: Control = auto_free(Control.new())
	holder.size = Vector2(width, 852)
	add_child(holder)
	var p := AssemblyProof.new()
	holder.add_child(p)
	p.size = Vector2(width, 852)
	return p


func test_everything_fits_a_393_point_wide_phone() -> void:
	for width in [320, 360, 393, 430]:
		var p := _proof_at(width)
		await get_tree().process_frame
		await get_tree().process_frame
		var checked := 0
		for n in p.find_children("*", "Control", true, false):
			var c := n as Control
			if not c.is_visible_in_tree() or not (c is BaseButton or c is Label):
				continue
			var r := c.get_global_rect()
			assert_float(r.end.x).override_failure_message("%s ends at %.0f in %d wide" % [c.name, r.end.x, width]).is_less_equal(float(width) + 0.5)
			assert_float(r.position.x).is_greater_equal(-0.5)
			checked += 1
		assert_int(checked).is_greater(10)
		p.get_parent().queue_free()


func test_tap_anywhere_on_stage_puts_the_selected_hat_on() -> void:
	var p := _proof_at(393)
	await get_tree().process_frame
	p._on_tile_pressed(p._tiles[2])
	assert_str(p.selected_part).is_equal("hat_crown")
	p._on_stage_tapped(Vector2(5, 5))  # nowhere near Kato
	assert_array(p.character().parts.filter(func(x: Dictionary) -> bool: return x["slot"] == "hat")).has_size(1)
