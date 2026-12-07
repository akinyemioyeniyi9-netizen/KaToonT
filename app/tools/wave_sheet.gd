extends SceneTree
## Contact sheet of one of Kato's clips, for checking poses frame by frame
## (arm clearance, settle, ears). From app/:
##   godot --rendering-driver opengl3 --path . -s res://tools/wave_sheet.gd -- \
##     --out=/abs/sheet.png [--clip=wave] [--frames=12] [--view=stage|front|side|top] [--zoom=2]
## Software rendering only: this checks poses, not phone frame rate.

var cell := Vector2i(300, 400)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp/wave_sheet.png"
	var clip := &"wave"
	var count := 12
	var view := "stage"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--clip="):
			clip = StringName(a.substr(7))
		elif a.begins_with("--frames="):
			count = int(a.substr(9))
		elif a.begins_with("--view="):
			view = a.substr(7)
		elif a.begins_with("--zoom="):
			cell = Vector2i(cell * float(a.substr(7)))
	root.size = cell
	var stage := StudioStage.new(KatoView.new())
	root.add_child(stage)
	for i in 5:
		await process_frame
	var cam := stage.camera
	var centre := StudioStage.KATO_CENTRE + Vector3(0, 0.25, 0)
	match view:
		"front":
			cam.position = Vector3(0, 1.7, 6.8)
		"side":
			cam.position = Vector3(-6.8, 1.7, 0.0)
		"top":
			cam.position = Vector3(0.01, 8.0, 0.6)
	cam.look_at(centre)
	var kato := stage.kato
	kato.face.has_target = true
	kato.face.look_target = cam.global_position
	var anim := kato.anim
	var length := anim.get_animation(clip).length
	anim.play(clip)
	anim.pause()
	var cols := mini(count, 6)
	var rows := int(ceil(float(count) / cols))
	var sheet := Image.create(cell.x * cols, cell.y * rows, false, Image.FORMAT_RGBA8)
	for i in count:
		var t := length * i / float(count - 1)
		anim.seek(t, true)
		for k in 3:
			await process_frame
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, cell), Vector2i((i % cols) * cell.x, (i / cols) * cell.y))
		print("frame %d at %.2f s" % [i, t])
	sheet.save_png(out)
	print("sheet: ", out)
	quit(0)
