extends SceneTree
## Renders the KUI gallery to PNG in each mode. From app/:
##   godot --rendering-driver opengl3 --path . -s res://tools/gallery_shot.gd -- --out=/abs/dir
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	for mode in BrandSettings.Mode.values():
		BrandSettings.mode = mode
		var g := KuiGallery.new()
		root.add_child(g)
		for i in 6:
			await process_frame
		root.get_texture().get_image().save_png("%s/gallery_%s.png" % [out, BrandSettings.Mode.keys()[mode].to_lower()])
		g.queue_free()
		await process_frame
	quit(0)
