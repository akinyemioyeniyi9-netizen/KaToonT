extends SceneTree
## Screenshots Home, Mode, Settings and Studio at phone size. From app/:
##   godot --rendering-driver opengl3 --path . -s res://tools/shell_shots.gd -- --out=/abs/dir
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp/shell"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(393, 852)
	var settings := UserSettings.new("user://shell_shots")
	var shell := AppShell.new(settings)
	root.add_child(shell)
	for screen in [AppShell.HOME, AppShell.MODE, AppShell.SETTINGS, AppShell.STUDIO]:
		shell.go(screen) if screen != AppShell.HOME else null
		for i in 25:
			await process_frame
		root.get_texture().get_image().save_png("%s/%s.png" % [out, screen])
	quit(0)
