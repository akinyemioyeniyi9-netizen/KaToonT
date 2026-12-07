extends SceneTree
## Screenshot of the Shapes screen. From app/: godot --rendering-driver opengl3 --path . -s res://tools/shapes_shot.gd -- --out=/abs/dir
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	root.size = Vector2i(393, 852)
	var studio := ShapesStudio.new(ProjectStore.new("user://shot_shapes"))
	root.add_child(studio)
	for i in 10:
		await process_frame
	studio.place("shape.star", 300, 300)
	studio.set_fill("#FFEA00")
	studio.place("shape.heart", 650, 380)
	studio.set_fill("#FF2D87")
	studio.set_look(80, 15, 120, 650, 380)
	studio.place("shape.cloud", 500, 700)
	studio.set_fill("#B5DEFF")
	studio.place("shape.ring", 760, 720)
	studio.show_category("curves")
	for i in 30:
		await process_frame
	root.get_texture().get_image().save_png(out + "/shapes.png")
	quit(0)
