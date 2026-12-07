extends SceneTree
## Front and side crops of every hat on Kato, to check seating. From app/:
## godot --rendering-driver opengl3 --path . -s res://tools/hat_sheet.gd -- --out=/abs/file.png
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp/hats.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	root.size = Vector2i(600, 900)
	var studio := CharacterStudio.new(null, ProjectStore.new("user://hat_sheet"))
	root.add_child(studio)
	BrandSettings.reduced_motion = true
	for i in 10:
		await process_frame
	var hats := ["hat_clapper", "hat_cap", "hat_crown", "hat_bow"]
	var sheet := Image.create(300 * hats.size(), 440, false, Image.FORMAT_RGBA8)
	for row in 2:
		studio.set_view(0 if row == 0 else 1)
		for k in hats.size():
			studio.wear("hat", hats[k])
			for i in 8:
				await process_frame
			var img := root.get_texture().get_image()
			sheet.blit_rect(img, Rect2i(150, 40 + 0, 300, 220), Vector2i(300 * k, row * 220))
	sheet.save_png(out)
	quit(0)
