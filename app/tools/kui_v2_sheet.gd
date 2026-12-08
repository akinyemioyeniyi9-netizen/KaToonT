extends SceneTree
## KUI V2 contact sheet: the Character Studio editor of the Sponsor's
## Studios direction A, built from the production KUI V2 components over the
## validated StudioStage (empty plinth for the Human family). Not app code; renders a PNG for review.
## godot --rendering-driver opengl3 --path . -s res://tools/kui_v2_sheet.gd -- --shot=tablet|phone --out=DIR

var W := 1180
var H := 820
var shot := "tablet"
var out := "/tmp"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
		elif a.begins_with("--out="):
			out = a.substr(6)
	if shot == "phone":
		W = 393
		H = 852
	root.size = Vector2i(W, H)
	root.msaa_3d = Viewport.MSAA_4X
	# Human family screen: empty plinth until the spike's human character lands.
	var stage := StudioStage.new(null, false)
	root.add_child(stage)
	for i in 4:
		await process_frame
	BrandSettings.reduced_motion = true
	if shot == "phone":
		stage.frame_to(1.0, 1.25, 150.0, float(H))
	else:
		stage.frame_to(1.0, 1.05, 30.0, float(H))
	stage.orbit_to(12.0)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var ui := Control.new()
	ui.size = Vector2(W, H)
	layer.add_child(ui)
	if shot == "phone":
		_phone(ui)
	else:
		_tablet(ui)
	for i in 30:
		await process_frame
	root.get_texture().get_image().save_png("%s/kui_v2_%s.png" % [out, shot])
	print("saved ", shot)
	quit(0)


func _title(parent: Control, text: String, pos: Vector2, px: int) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.add_theme_font_override(&"font", BrandFonts.display_semibold())
	l.add_theme_font_size_override(&"font_size", px)
	l.add_theme_color_override(&"font_color", Tokens.COLOR_LOGO_PEARL)
	parent.add_child(l)
	return l


func _place(parent: Control, c: Control, pos: Vector2, sz := Vector2.ZERO) -> Control:
	parent.add_child(c)
	c.position = pos
	if sz != Vector2.ZERO:
		c.size = sz
	return c


func _body_panel(compact: bool) -> KuiGlass:
	var g := KuiGlass.new()
	var v := VBoxContainer.new()
	v.add_theme_constant_override(&"separation", Tokens.SPACE_3)
	g.add_child(v)
	if not compact:
		var head := _title(v, "Body", Vector2.ZERO, Tokens.FONT_SIZE_SECTION)
		head.position = Vector2.ZERO
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", Tokens.SPACE_2)
	v.add_child(row)
	for i in 3:
		var t := KuiTile.make(["Slim", "Regular", "Strong"][i], "body.preset.%d" % i, KuiLineIcon.make(&"person", 40.0))
		t.custom_minimum_size = Vector2(74, 92)
		t.set_selected(i == 1)
		row.add_child(t)
	for n: String in ["Height", "Build", "Proportion"]:
		var l := _title(v, n, Vector2.ZERO, Tokens.FONT_SIZE_CAPTION)
		l.add_theme_font_override(&"font", BrandFonts.body())
		var s := KuiSlider.new()
		s.setup(n, "body.%s" % n.to_lower(), 0.0, 1.0, 0.01, [0.75, 0.68, 0.55][["Height", "Build", "Proportion"].find(n)])
		s.studio_style()
		s.custom_minimum_size = Vector2(0, 28)
		v.add_child(s)
	return g


func _tablet(ui: Control) -> void:
	_place(ui, KuiRoundButton.make(&"back", "Back", "nav.back", 44.0), Vector2(24, 22))
	_title(ui, "Character Studio", Vector2(84, 26), Tokens.FONT_SIZE_SECTION + 1)
	var fam := KuiNavGroup.make([["human", "Human", &"person"], ["animal", "Animal", &"face"], ["fantasy", "Fantasy", &"sparkle"], ["robot", "Robot", &"cube"], ["original", "Original", &"style"]], false, KuiNavItem.Layout.STACK)
	_place(ui, fam, Vector2(300, 12), Vector2(400, 72))
	_place(ui, KuiRoundButton.make(&"undo", "Undo", "edit.undo", 44.0), Vector2(860, 22))
	_place(ui, KuiRoundButton.make(&"redo", "Redo", "edit.redo", 44.0), Vector2(912, 22))
	_place(ui, KuiGoldButton.make("Save", &"check", "edit.save"), Vector2(972, 20), Vector2(130, 48))
	var rail := KuiNavGroup.make([["body", "Body", &"person"], ["face", "Face", &"face"], ["hair", "Hair", &"hair"], ["outfit", "Outfit", &"shirt"], ["materials", "Materials", &"cube"], ["expression", "Expression", &"face"], ["motion", "Motion", &"play"]], true, KuiNavItem.Layout.ROW)
	_place(ui, rail, Vector2(24, 110), Vector2(176, 0))
	_place(ui, _body_panel(false), Vector2(880, 110), Vector2(276, 0))
	_place(ui, KuiRoundButton.make(&"expand", "Full screen", "view.expand", 48.0), Vector2(760, 700))


func _phone(ui: Control) -> void:
	_place(ui, KuiRoundButton.make(&"back", "Back", "nav.back", 40.0), Vector2(16, 52))
	_title(ui, "Character Studio", Vector2(66, 56), Tokens.FONT_SIZE_LABEL_CREATOR)
	_place(ui, KuiGoldButton.make("Save", &"check", "edit.save"), Vector2(268, 48), Vector2(110, 46))
	var y := 130.0
	for ic: Array in [[&"rotate", "Turn around"], [&"undo", "Reset view"], [&"frame", "Fit to screen"]]:
		_place(ui, KuiRoundButton.make(ic[0], ic[1], "view.%s" % ic[0], 44.0), Vector2(333, y))
		y += 56.0
	_place(ui, KuiGoldButton.make("", &"play", "view.play", true), Vector2(325, 470), Vector2(56, 52))
	_place(ui, _body_panel(true), Vector2(12, 534), Vector2(369, 0))
	var tabs := KuiNavGroup.make([["body", "Body", &"person"], ["face", "Face", &"face"], ["hair", "Hair", &"hair"], ["outfit", "Outfit", &"shirt"], ["style", "Style", &"style"]], false, KuiNavItem.Layout.STACK)
	tabs.select(&"outfit")
	_place(ui, tabs, Vector2(12, 768), Vector2(369, 76))
