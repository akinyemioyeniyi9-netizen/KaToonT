extends SceneTree
## Screenshot of the Character Studio. From app/: godot --rendering-driver opengl3 --path . -s res://tools/studio_shot.gd -- --out=/abs/dir [--width=393 --height=852]
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp"
	var size := Vector2i(393, 852)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--width="):
			size.x = int(a.substr(8))
		elif a.begins_with("--height="):
			size.y = int(a.substr(9))
	root.size = size
	var studio := CharacterStudio.new(null, ProjectStore.new("user://shot_projects"))
	root.add_child(studio)
	for i in 20:
		await process_frame
	studio.wear("hat", "hat_crown")
	studio.set_transform(110, -15)
	for i in 40:
		await process_frame
	root.get_texture().get_image().save_png(out + "/studio_front.png")
	BrandSettings.reduced_motion = true
	studio.set_view(1)
	for i in 20:
		await process_frame
	root.get_texture().get_image().save_png(out + "/studio_side.png")
	quit(0)
