extends SceneTree
## Contact sheets of the Character Studio at 320, 393 and 430 pt wide
## (body, hat, feet and tail framing). From app/:
## godot --rendering-driver opengl3 --path . -s res://tools/dressup_shots.gd -- --out=/abs/dir
const SIZES: Array[Vector2i] = [Vector2i(320, 640), Vector2i(393, 852), Vector2i(430, 932)]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	BrandSettings.reduced_motion = true  # cut between snaps so each frame is the settled state
	for size in SIZES:
		root.size = size
		var studio := CharacterStudio.new(null, ProjectStore.new("user://dressup_shots"))
		root.add_child(studio)
		for i in 12:
			await process_frame
		studio.wear("hat", "hat_crown")
		var sheet := Image.create(size.x * 4, size.y, false, Image.FORMAT_RGBA8)
		var views := [["body", 0], ["hat", 1], ["feet", 2], ["tail", 3]]
		for v in views:
			studio.select_slot(v[0])
			if v[0] == "hat":
				studio.set_adjust_open(false)
			for i in 14:
				await process_frame
			sheet.blit_rect(root.get_texture().get_image(), Rect2i(0, 0, size.x, size.y), Vector2i(size.x * v[1], 0))
		sheet.save_png("%s/dressup_%d.png" % [out, size.x])
		studio.queue_free()
		await process_frame
	quit(0)
