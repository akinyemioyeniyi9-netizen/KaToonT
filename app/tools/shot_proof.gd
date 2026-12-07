extends SceneTree
## Screenshots the proof screen after putting a hat on. From app/:
##   godot --rendering-driver opengl3 --path . -s res://tools/shot_proof.gd -- --out=/abs/dir [--width=393 --height=852]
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
	DirAccess.make_dir_recursive_absolute(out)
	var main: Control = load("res://src/main.tscn").instantiate()
	main.play_launch_identity = false
	root.add_child(main)
	for i in 30:
		await process_frame
	root.get_texture().get_image().save_png(out + "/proof_before.png")
	var shell: AppShell = main.get_node("AppShell")
	shell.go(AppShell.STUDIO)
	var proof: AssemblyProof = shell.proof
	proof.put_on("hat_crown")
	for i in 60:
		await process_frame
	root.get_texture().get_image().save_png(out + "/proof_hat.png")
	quit(0)
