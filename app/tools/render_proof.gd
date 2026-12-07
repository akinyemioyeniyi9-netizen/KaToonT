extends SceneTree
## CI and desktop: renders the PR-06 proof movie to PNG frames and a WAV.
## Usage (from app/):
##   godot --rendering-driver opengl3 --path . -s res://tools/render_proof.gd \
##     -- --out=/abs/dir [--test-pattern] [--size=720x1280] [--frames=N]
## Exit code 0 on success. tools/run_export_proof.sh muxes and verifies.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := ""
	var r := MovieRenderer.new()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a == "--test-pattern":
			r.test_pattern = true
		elif a.begins_with("--size="):
			var p := a.substr(7).split("x")
			r.size = Vector2i(int(p[0]), int(p[1]))
		elif a.begins_with("--frames="):
			r.max_frames = int(a.substr(9))
	if out == "":
		printerr("render_proof: --out=<dir> is required")
		quit(2)
		return
	root.add_child(r)
	var res: Dictionary = await r.render(PngSequenceSink.new(), out)
	print("render_proof: ", JSON.stringify(res))
	quit(0 if res["ok"] else 1)
