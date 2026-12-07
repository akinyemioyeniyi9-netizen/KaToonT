extends SceneTree
## Screenshots Home, Mode, Settings and Studio at phone size, plus the Studio
## mid Say hello (press glow, wave and "Hi!" bubble). From app/:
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
	var proof := shell.proof
	proof._hello.button_down.emit()
	proof._hello.button_up.emit()
	proof._hello.pressed.emit()
	for t in [0.15, 0.45, 0.8]:
		await create_timer(t if t == 0.15 else 0.3 if t == 0.45 else 0.35).timeout
		root.get_texture().get_image().save_png("%s/studio_hello_%03d.png" % [out, int(t * 100)])
	quit(0)
