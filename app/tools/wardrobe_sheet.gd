extends SceneTree
## Contact sheet of Kato's wearable parts in the real app renderer (PR-12b):
## each outfit at front, side and rear, at rest and mid-clip, so skinning,
## hidden built-ins and tints can be checked by eye.
## From app/: godot --rendering-driver opengl3 --path . -s res://tools/wardrobe_sheet.gd -- --out=/abs/dir
const OUTFITS := [
	{"ears": "ears_bunny", "eyewear": "glasses_round", "neck": "scarf_knit", "feet": "shoes_trainers", "tail": "tail_fox", "hat": ""},
	{"ears": "ears_cat", "eyewear": "glasses_star", "neck": "bowtie", "feet": "shoes_wellies", "tail": "tail_cat", "hat": ""},
	{"ears": "ears_mouse", "eyewear": "glasses_heart", "neck": "medal_star", "feet": "", "tail": "tail_dragon", "hat": "hat_crown"},
	{"ears": "ears_puppy", "eyewear": "", "neck": "scarf_knit", "feet": "shoes_wellies", "tail": "tail_kato", "hat": "hat_cap"},
]
const CELL := Vector2i(300, 400)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	root.size = CELL
	var stage := StudioStage.new()
	root.add_child(stage)
	for i in 10:
		await process_frame
	var kato := stage.kato
	var sheet := Image.create(CELL.x * 4, CELL.y * OUTFITS.size(), false, Image.FORMAT_RGBA8)
	for row in OUTFITS.size():
		var outfit: Dictionary = OUTFITS[row]
		for slot: String in outfit:
			var id: String = outfit[slot]
			var colour := Color.WHITE
			if id != "":
				colour = PartCatalog.colour_of(kato.catalog.part(slot, id).get("default_colour", "#FFFFFF"))
			kato.set_slot_part(slot, id, colour)
		var col := 0
		for view: Array in [[0.0, &"idle"], [70.0, &"idle"], [180.0, &"idle"], [20.0, &"react"]]:
			BrandSettings.reduced_motion = true
			stage.orbit_to(view[0])
			BrandSettings.reduced_motion = false
			kato.anim.play(view[1])
			kato.anim.seek(0.45 if view[1] == &"react" else 0.0, true)
			kato.anim.pause()
			for i in 12:
				await process_frame
			sheet.blit_rect(root.get_texture().get_image(), Rect2i(Vector2i.ZERO, CELL), Vector2i(col * CELL.x, row * CELL.y))
			col += 1
	sheet.save_png(out + "/wardrobe_sheet.png")
	print("triangles in the last outfit: ", kato.triangle_count())
	quit(0)
