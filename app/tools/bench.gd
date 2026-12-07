extends SceneTree
## Desktop and CI benchmark. From app/:
##   godot --rendering-driver opengl3 --path . -s res://tools/bench.gd -- [--seconds=20] [--out=/abs/report.json]
## Prints the report as one JSON line. Software rendering: NOT device evidence.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var seconds := 20.0
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seconds="):
			seconds = float(a.substr(10))
		elif a.begins_with("--out="):
			out = a.substr(6)
	var main: Control = load("res://src/main.tscn").instantiate()
	main.play_launch_identity = false
	root.add_child(main)
	await process_frame
	var runner := BenchRunner.new()
	runner.seconds = seconds
	var shell: AppShell = main.get_node("AppShell")
	shell.go(AppShell.STUDIO)
	runner.proof = shell.proof
	root.add_child(runner)
	runner.start()
	var report: Dictionary = await runner.finished
	var text := JSON.stringify(report)
	print("bench: ", text)
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f != null:
			f.store_string(text)
	quit(0)
