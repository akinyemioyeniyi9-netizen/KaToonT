extends SceneTree
## Contact sheets of the Object Studio at 320, 393 and 430 pt wide: empty, a preset
## with a piece selected, and the Fit controls open. From app/:
## godot --rendering-driver opengl3 --path . -s res://tools/object_shots.gd -- --out=/abs/dir
const SIZES: Array[Vector2i] = [Vector2i(320, 640), Vector2i(393, 852), Vector2i(430, 932)]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	BrandSettings.reduced_motion = true
	for size in SIZES:
		root.size = size
		var studio := ObjectStudio.new(ProjectStore.new("user://object_shots"))
		root.add_child(studio)
		for i in 12:
			await process_frame
		var sheet := Image.create(size.x * 3, size.y, false, Image.FORMAT_RGBA8)
		for step in 3:
			if step == 1:
				studio.new_from_preset("preset.snowman")
				studio.select_piece("c2")
			elif step == 2:
				studio.set_fit_open(true)
			for i in 14:
				await process_frame
			sheet.blit_rect(root.get_texture().get_image(), Rect2i(0, 0, size.x, size.y), Vector2i(size.x * step, 0))
		sheet.save_png("%s/objects_%d.png" % [out, size.x])
		studio.queue_free()
		await process_frame
	quit(0)
