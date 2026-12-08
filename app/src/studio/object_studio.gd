class_name ObjectStudio
extends Control
## PR-14 Object Studio (KAT-F03, F08): build an object from bundled primitives
## and presets. Add pieces, pick one, change its colour, finish, position, turn,
## tilt and size, group and ungroup, duplicate, delete, undo and redo, save and
## reopen. Every change is an undoable command on the domain Project (ADR-004);
## the stage is a projection. Same layout language as the Character Studio: a
## full-bleed stage, a glass dock, and round action rails.

signal feedback(kind: StringName)

const PROJECT_ID := "object-studio"
const OBJECT_ID := "obj1"
const RAIL_BUTTON := 56.0
const DOCK_MARGIN := 10.0
const POS_STEP := 5
const TURN_STEP := 15
const SIZE_STEP := 10

var catalog: ObjectCatalog
var palette: PaletteCatalog
var project: Project
var bus: CommandBus
var store: ProjectStore
var stage: StudioStage
var sfx: Sfx
var haptics: Haptics
var object_id := OBJECT_ID
var selected := ""  ## the chosen piece's ID, "" for none
var saved_revision := -1
var last_feedback: StringName = &""

var _stage_area: StageDropArea
var _viewport: SubViewport
var _root3d: Node3D
var _dock: PanelContainer
var _left: VBoxContainer
var _right: VBoxContainer
var _chips: KuiHScroll
var _chip_row: HBoxContainer
var _add: KuiHScroll
var _strip: KuiHScroll
var _swatches: Array[Button] = []
var _fit_box: VBoxContainer
var _fit_scroll: ScrollContainer
var _finish: KuiSegmented
var _steps := {}  ## field name -> KuiStepper
var _save: KuiActionButton
var _undo: KuiActionButton
var _redo: KuiActionButton
var _fit: KuiActionButton
var _group: KuiActionButton
var _copy: KuiActionButton
var _delete: KuiActionButton
var _toast: PanelContainer
var _message: Label
var _toast_serial := 0
var _fit_open := false
var _next_n := 1
var _dock_slide := 0.0
var _syncing := false
var _last_dock_h := 0.0
var _settle := 0


func _init(p_store: ProjectStore = null, p_catalog: ObjectCatalog = null) -> void:
	catalog = p_catalog if p_catalog != null else ObjectCatalog.load_default()
	store = p_store if p_store != null else ProjectStore.new("user://projects")
	palette = PaletteCatalog.load_default()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = KuiTheme.build(true)
	sfx = Sfx.new()
	add_child(sfx)
	haptics = Haptics.new()
	add_child(haptics)
	_open_project()
	_build_ui()
	bus.changed.connect(_on_changed)
	_on_changed(project)
	saved_revision = project.revision


## Reopens the saved object, or starts an empty one.
func _open_project() -> void:
	var loaded := store.load_project(PROJECT_ID)
	if loaded.get("ok", false) and not loaded["project"].objects.is_empty():
		project = loaded["project"]
		object_id = String(project.objects.keys()[0])
	else:
		project = Project.new(PROJECT_ID, "Object Studio")
		project.objects[OBJECT_ID] = ObjectDef.new(OBJECT_ID, "My object")
	bus = CommandBus.new(project)
	for c in current().components:
		var n := int(String(c.id).trim_prefix("c"))
		_next_n = maxi(_next_n, n + 1)


func current() -> ObjectDef:
	return project.objects[object_id]


# ------------------------------------------------------------------ API --

func piece(id: String) -> ObjectComponent:
	return current().component(id)


func pieces() -> Array[ObjectComponent]:
	return current().components


func _new_piece_id() -> String:
	var id := "c%d" % _next_n
	_next_n += 1
	return id


## Adds a primitive, stacked above the pieces already there, and selects it.
func add_piece(primitive_id: String) -> bool:
	if not catalog.has_primitive(primitive_id):
		return _nope("That shape is not available.")
	var c := ObjectComponent.new(_new_piece_id(), primitive_id)
	var top := 0
	for p in current().components:
		top = maxi(top, p.z + 20)
	c.z = clampi(top, -Validation.POS_LIMIT, Validation.POS_LIMIT)
	c.colour = _default_colour(current().components.size())
	if bus.execute(ObjectCommands.AddComponent.new(object_id, c, catalog)) != "":
		return _nope("Cannot add another piece.")
	selected = c.id
	_ok(&"land", "Added.")
	_on_changed(project)
	return true


func _default_colour(n: int) -> String:
	var spread: Array = palette.colours
	return String(spread[(n * 7 + 3) % spread.size()]["hex"])


## Starts a new object from a preset (the current one stays in the project).
func new_from_preset(preset_id: String) -> bool:
	var n := project.objects.size() + 1
	var new_id := "obj%d" % n
	while project.objects.has(new_id):
		n += 1
		new_id = "obj%d" % n
	var obj := catalog.make_from_preset(preset_id, new_id)
	if obj == null:
		return _nope("That preset is not available.")
	if bus.execute(ObjectCommands.Create.new(obj)) != "":
		return _nope("Cannot start another object.")
	object_id = new_id
	for c in obj.components:
		_next_n = maxi(_next_n, int(String(c.id).trim_prefix("c")) + 1)
	selected = obj.components[0].id if not obj.components.is_empty() else ""
	_ok(&"land", "Started %s." % obj.name)
	_on_changed(project)
	return true


func select_piece(id: String) -> bool:
	if id != "" and current().find(id) == -1:
		return _nope("That piece is not here.")
	selected = id
	_on_changed(project)
	return true


func set_colour(hex: String) -> bool:
	return _edit({"colour": hex}, "Colour changed.")


func set_finish(finish: String) -> bool:
	return _edit({"finish": finish}, "Finish changed.")


## One of x, y, z (cm), yaw_deg, tilt_deg (degrees) or size_pct. A grouped
## piece's position moves the whole group together.
func set_field(field: String, value: int) -> bool:
	if selected == "":
		return _nope("Pick a piece first.")
	var c := piece(selected)
	if (field == "x" or field == "y" or field == "z") and c.group != "":
		var d := {"x": 0, "y": 0, "z": 0}
		d[field] = value - int(c.get(field))
		if bus.execute(ObjectCommands.MoveGroup.new(object_id, c.group, d["x"], d["y"], d["z"])) != "":
			return _nope("That does not fit.")
		_say("Moved.")
		return true
	return _edit({field: value}, "Adjusted.")


func _edit(changes: Dictionary, text: String) -> bool:
	if selected == "":
		return _nope("Pick a piece first.")
	if bus.execute(ObjectCommands.EditComponent.new(object_id, selected, changes)) != "":
		return _nope("That is not allowed.")
	_ok(&"tick", text)
	return true


## Groups the selected piece with the one before it; if it is already in a group, ungroups that group.
func toggle_group() -> bool:
	if selected == "":
		return _nope("Pick a piece first.")
	var c := piece(selected)
	var ids := PackedStringArray()
	if c.group != "":
		for p in current().components:
			if p.group == c.group:
				ids.append(p.id)
		if bus.execute(ObjectCommands.Group.new(object_id, ids, "")) != "":
			return _nope("Cannot ungroup.")
		_ok(&"tick", "Ungrouped.")
		return true
	var i := current().find(selected)
	if i == 0:
		return _nope("Add another piece to group with.")
	ids.append(current().components[i - 1].id)
	ids.append(selected)
	var gid := "g%d" % _next_n
	_next_n += 1
	if bus.execute(ObjectCommands.Group.new(object_id, ids, gid)) != "":
		return _nope("Cannot group those.")
	_ok(&"tick", "Grouped.")
	return true


func duplicate_piece() -> bool:
	if selected == "":
		return _nope("Pick a piece first.")
	var new_id := _new_piece_id()
	if bus.execute(ObjectCommands.DuplicateComponent.new(object_id, selected, new_id)) != "":
		return _nope("Cannot copy that piece.")
	selected = new_id
	_ok(&"land", "Copied.")
	_on_changed(project)
	return true


## A whole new object with its own IDs: editing the copy never touches the original.
func duplicate_object() -> bool:
	var n := project.objects.size() + 1
	var new_id := "obj%d" % n
	while project.objects.has(new_id):
		n += 1
		new_id = "obj%d" % n
	if bus.execute(ObjectCommands.DuplicateObject.new(object_id, new_id, current().name + " copy")) != "":
		return _nope("Cannot copy the object.")
	object_id = new_id
	selected = ""
	_ok(&"land", "Copied object.")
	_on_changed(project)
	return true


func delete_piece() -> bool:
	if selected == "":
		return _nope("Pick a piece first.")
	if bus.execute(ObjectCommands.RemoveComponent.new(object_id, selected)) != "":
		return _nope("Cannot remove that piece.")
	selected = ""
	_ok(&"tick", "Removed.")
	_on_changed(project)
	return true


func undo() -> void:
	if bus.undo():
		sfx.play_ui(&"ui.undo")
		_say("Undone.")
		_fix_selection()


func redo() -> void:
	if bus.redo():
		sfx.play_ui(&"ui.undo")
		_say("Redone.")
		_fix_selection()


func _fix_selection() -> void:
	if object_id not in project.objects:
		object_id = String(project.objects.keys()[0])
	if selected != "" and current().find(selected) == -1:
		selected = ""
	_on_changed(project)


## Saves atomically; on failure says so and keeps everything on screen.
func save() -> bool:
	var result := store.save(project)
	if not result.get("ok", false):
		_nope("Could not save. Nothing was lost; try again.")
		return false
	saved_revision = project.revision
	_say("Saved.")
	_refresh()
	return true


func is_saved() -> bool:
	return saved_revision == project.revision


func toggle_fit() -> void:
	set_fit_open(not _fit_open)


func set_fit_open(open: bool) -> void:
	_fit_open = open
	_refresh()


# -------------------------------------------------------------------- UI --

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Tokens.COLOR_BRAND_INK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_stage_area = StageDropArea.new()
	_stage_area.name = "Stage"
	_stage_area.stretch = true
	_stage_area.accessibility_name = "Object stage"
	_stage_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_stage_area)
	_viewport = SubViewport.new()
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.own_world_3d = true  # each stage is its own 3D world: screens built side by side must not show each other's Kato or objects
	_stage_area.add_child(_viewport)
	stage = StudioStage.new(null, false)
	_viewport.add_child(stage)
	_root3d = Node3D.new()
	_root3d.name = "Object"
	stage.add_child(_root3d)
	_stage_area.dragged.connect(func(dx: float) -> void: stage.orbit_by(-dx * 0.5))

	_toast = PanelContainer.new()
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tb := KuiTheme.box(Tokens.COLOR_BRAND_INK_PANEL, Tokens.RADIUS_CAPSULE)
	tb.content_margin_left = Tokens.SPACE_4
	tb.content_margin_right = Tokens.SPACE_4
	tb.content_margin_top = Tokens.SPACE_1
	tb.content_margin_bottom = Tokens.SPACE_1
	_toast.add_theme_stylebox_override(&"panel", tb)
	_message = Label.new()
	_message.add_theme_color_override(&"font_color", Tokens.COLOR_BRAND_PAPER)
	_message.add_theme_font_size_override(&"font_size", Tokens.FONT_SIZE_LABEL)
	_message.accessibility_live = AccessibilityServer.LIVE_POLITE
	_toast.add_child(_message)
	_toast.visible = false
	add_child(_toast)

	_build_rails()
	_build_dock()
	resized.connect(_relayout)
	_relayout.call_deferred()


func _build_rails() -> void:
	_right = VBoxContainer.new()
	_right.name = "RightRail"
	_right.add_theme_constant_override(&"separation", Tokens.SPACE_2)
	add_child(_right)
	_save = _rail(_right, "Save", KuiActionButton.Glyph.SAVE, "object.save", save)
	_undo = _rail(_right, "Undo", KuiActionButton.Glyph.UNDO, "object.undo", undo)
	_redo = _rail(_right, "Redo", KuiActionButton.Glyph.REDO, "object.redo", redo)
	_fit = _rail(_right, "Fit", KuiActionButton.Glyph.TUNE, "object.fit", toggle_fit)
	_fit.toggle_mode = true
	_left = VBoxContainer.new()
	_left.name = "LeftRail"
	_left.add_theme_constant_override(&"separation", Tokens.SPACE_2)
	add_child(_left)
	_group = _rail(_left, "Group", KuiActionButton.Glyph.GROUP, "object.group", toggle_group)
	_copy = _rail(_left, "Copy", KuiActionButton.Glyph.COPY, "object.copy", duplicate_piece)
	_delete = _rail(_left, "Delete", KuiActionButton.Glyph.DELETE, "object.delete", delete_piece)


func _rail(into: VBoxContainer, text: String, glyph: KuiActionButton.Glyph, test_id: String, action: Callable) -> KuiActionButton:
	var b := KuiActionButton.new()
	b.setup(text, glyph, test_id)
	var side := maxf(RAIL_BUTTON, float(BrandSettings.min_touch()))
	b.custom_minimum_size = Vector2(side, side)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.set_glass()
	b.feedback.connect(func(sound: StringName, haptic: StringName) -> void:
		sfx.play_ui(sound)
		haptics.play(haptic, 0.3))
	b.pressed.connect(action)
	into.add_child(b)
	return b


func _build_dock() -> void:
	_dock = PanelContainer.new()
	_dock.name = "Dock"
	var glass := Tokens.COLOR_BRAND_INK_PANEL
	glass.a = 0.82
	var edge := Tokens.COLOR_BRAND_PAPER
	edge.a = 0.14
	var sb := KuiTheme.box(glass, 28, edge, 1)
	sb.content_margin_left = Tokens.SPACE_3
	sb.content_margin_right = Tokens.SPACE_3
	sb.content_margin_top = Tokens.SPACE_3
	sb.content_margin_bottom = Tokens.SPACE_3
	sb.shadow_color = Tokens.COLOR_BRAND_INK
	sb.shadow_color.a = 0.55
	sb.shadow_size = 18
	_dock.add_theme_stylebox_override(&"panel", sb)
	add_child(_dock)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", Tokens.SPACE_2)
	_dock.add_child(box)

	_chips = KuiHScroll.new()
	box.add_child(_chips)
	_chip_row = _chips.row()

	# Add a piece (primitive tiles), or start from a preset.
	_add = KuiHScroll.new()
	box.add_child(_add)
	var add_row := _add.row()
	add_row.custom_minimum_size.y = maxf(64.0, float(BrandSettings.min_touch()))
	for p in catalog.primitives:
		var tile := PrimitiveTile.new()
		tile.setup(p["id"], p["name"])
		tile.pressed.connect(add_piece.bind(p["id"]))
		add_row.add_child(tile)
	for preset_id in catalog.preset_ids():
		var b := Button.new()
		b.text = "New " + _preset_name(preset_id)
		Kui.style_choice(b)
		Kui.identify(b, "Start a %s" % _preset_name(preset_id).to_lower(), "object.preset." + preset_id)
		b.custom_minimum_size.y = maxf(64.0, float(BrandSettings.min_touch()))
		b.pressed.connect(new_from_preset.bind(preset_id))
		add_row.add_child(b)

	_strip = KuiHScroll.new()
	box.add_child(_strip)
	var strip_row := _strip.row()
	for entry in palette.colours:
		var sw := Button.new()
		sw.custom_minimum_size = Vector2.ONE * BrandSettings.min_touch()
		sw.accessibility_name = "Colour: %s" % entry["name"]
		sw.tooltip_text = entry["name"]
		sw.set_meta(&"hex", entry["hex"])
		var style := KuiTheme.box(PartCatalog.colour_of(entry["hex"]), Tokens.RADIUS_CAPSULE, Tokens.COLOR_BRAND_PAPER, 2)
		for st: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
			sw.add_theme_stylebox_override(st, style)
		sw.add_theme_stylebox_override(&"focus", KuiTheme.focus_ring())
		sw.pressed.connect(set_colour.bind(entry["hex"]))
		strip_row.add_child(sw)
		_swatches.append(sw)

	# Fit: the accessible controls for position, turn, tilt, size and finish.
	# Scrolls (no scrollbar) when large text or touch sizes make it taller than 40% of the screen.
	_fit_scroll = ScrollContainer.new()
	_fit_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_fit_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_fit_scroll.visible = false
	box.add_child(_fit_scroll)
	_fit_box = VBoxContainer.new()
	_fit_box.add_theme_constant_override(&"separation", Tokens.SPACE_2)
	_fit_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fit_scroll.add_child(_fit_box)
	_finish = KuiSegmented.new()
	var finishes: Array[String] = ["Matte", "Glossy", "Metal"]
	_finish.setup("Finish", finishes, "object.finish", 1)
	_finish.chosen.connect(func(i: int, _v: String) -> void:
		if not _syncing:
			set_finish(ObjectComponent.FINISHES[i]))
	_fit_box.add_child(_finish)
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", Tokens.TOUCH_GAP)
	flow.add_theme_constant_override(&"v_separation", Tokens.TOUCH_GAP)
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	_fit_box.add_child(flow)
	var lim := Validation.POS_LIMIT
	_add_stepper(flow, "x", "across", -lim / POS_STEP, lim / POS_STEP, POS_STEP, 0, " cm")
	_add_stepper(flow, "y", "forward", -lim / POS_STEP, lim / POS_STEP, POS_STEP, 0, " cm")
	_add_stepper(flow, "z", "up", -lim / POS_STEP, lim / POS_STEP, POS_STEP, 0, " cm")
	_add_stepper(flow, "yaw_deg", "turn", -180 / TURN_STEP, 180 / TURN_STEP, TURN_STEP, 0, "°")
	_add_stepper(flow, "tilt_deg", "tilt", -180 / TURN_STEP, 180 / TURN_STEP, TURN_STEP, 0, "°")
	_add_stepper(flow, "size_pct", "size", (Validation.OBJ_SIZE_MIN - 100) / SIZE_STEP, (Validation.OBJ_SIZE_MAX - 100) / SIZE_STEP, SIZE_STEP, 100, "%")


func _preset_name(preset_id: String) -> String:
	for p in catalog.presets:
		if p["id"] == preset_id:
			return String(p.get("name", preset_id))
	return preset_id


func _add_stepper(into: Control, field: String, spoken: String, lo: int, hi: int, unit: int, offset: int, suffix: String) -> void:
	var s := KuiStepper.new()
	s.setup(spoken, "object.step." + field, lo, hi, 0)
	s.unit = unit
	s.offset = offset
	s.suffix = suffix
	s.set_value(0, false)
	s.value_changed.connect(func(v: int) -> void:
		if not _syncing:
			set_field(field, offset + v * unit))
	# A visible caption above the stepper (the spoken name is already on it).
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 0)
	var cap := Label.new()
	cap.text = spoken.capitalize()
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_theme_font_size_override(&"font_size", Tokens.FONT_SIZE_LABEL)
	cap.add_theme_color_override(&"font_color", Tokens.COLOR_THEME_DARK_TEXT_SECONDARY)
	cap.accessibility_name = ""
	col.add_child(cap)
	col.add_child(s)
	into.add_child(col)
	_steps[field] = s
	s.set_meta(&"column", col)


# ---------------------------------------------------------------- layout --

func _relayout() -> void:
	if _dock == null or size.x <= 0.0:
		return
	_fit_scroll.custom_minimum_size.y = minf(_fit_box.get_combined_minimum_size().y, size.y * 0.4)
	_dock.reset_size()
	var dock_size := _dock.get_combined_minimum_size()
	dock_size.x = size.x - DOCK_MARGIN * 2.0
	_dock.size = dock_size
	_dock.position = Vector2(DOCK_MARGIN, size.y - dock_size.y - DOCK_MARGIN)
	# Wrapping rows only report their final height once laid out, so settle over a few passes.
	if not is_equal_approx(dock_size.y, _last_dock_h) and _settle < 4:
		_last_dock_h = dock_size.y
		_settle += 1
		_relayout.call_deferred()
	else:
		_settle = 0
	var rs := _right.get_combined_minimum_size()
	_right.size = rs
	_right.position = Vector2(size.x - rs.x - DOCK_MARGIN, 72.0)
	var ls := _left.get_combined_minimum_size()
	_left.size = ls
	_left.position = Vector2(DOCK_MARGIN, 72.0)
	var free_centre := _dock.position.y / 2.0
	stage.frame_to(0.5, 0.68, size.y / 2.0 - free_centre, size.y)
	_place_toast()


func _place_toast() -> void:
	if _toast == null or _dock == null:
		return
	_toast.size = _toast.get_combined_minimum_size()
	_toast.position = Vector2((size.x - _toast.size.x) / 2.0, _dock.position.y - _toast.size.y - Tokens.SPACE_2)


# ------------------------------------------------------------- projection --

func _on_changed(_p: Project) -> void:
	_rebuild_stage()
	_refresh()


func _rebuild_stage() -> void:
	if _root3d == null:
		return
	for n in _root3d.get_children():
		_root3d.remove_child(n)
		n.queue_free()
	for c in current().components:
		var mi := ObjectBuilder.node_for(c)
		if mi == null:
			continue
		if c.id == selected:
			var m := mi.material_override as StandardMaterial3D
			m.emission_enabled = true
			m.emission = BrandSettings.mode_colour()
			m.emission_energy_multiplier = 0.35
		_root3d.add_child(mi)


func _refresh() -> void:
	if _chip_row == null:
		return
	_syncing = true
	for n in _chip_row.get_children():
		_chip_row.remove_child(n)
		n.queue_free()
	var counts := {}
	for c in current().components:
		counts[c.primitive] = int(counts.get(c.primitive, 0)) + 1
		var b := Button.new()
		b.toggle_mode = true
		var label := "%s %d" % [_prim_name(c.primitive), counts[c.primitive]]
		b.text = label + (" · " + c.group.to_upper() if c.group != "" else "")
		Kui.style_choice(b)
		Kui.identify(b, label + (", in group %s" % c.group if c.group != "" else ""), "object.piece." + c.id)
		b.set_pressed_no_signal(c.id == selected)
		b.pressed.connect(select_piece.bind(c.id))
		_chip_row.add_child(b)
	if current().components.is_empty():
		var hint := Label.new()
		hint.text = "Tap a shape to add it."
		hint.add_theme_color_override(&"font_color", Tokens.COLOR_THEME_DARK_TEXT_SECONDARY)
		_chip_row.add_child(hint)
	var has := selected != "" and current().find(selected) != -1
	var c: ObjectComponent = piece(selected) if has else null
	_undo.disabled = not bus.can_undo()
	_redo.disabled = not bus.can_redo()
	_save.set_label("Saved" if is_saved() else "Save", KuiActionButton.Glyph.SAVE)
	_save.set_attention(not is_saved())
	_copy.disabled = not has
	_delete.disabled = not has
	_group.disabled = not has
	if has and c.group != "":
		_group.set_label("Ungroup", KuiActionButton.Glyph.UNGROUP)
	else:
		_group.set_label("Group", KuiActionButton.Glyph.GROUP)
	_fit.set_pressed_no_signal(_fit_open)
	_fit.disabled = false
	_fit_scroll.visible = _fit_open and has
	# Fit swaps places with the add row and colours so the dock stays low.
	_add.visible = not (_fit_open and has)
	_strip.visible = not (_fit_open and has)
	for sw in _swatches:
		sw.disabled = not has
		sw.modulate.a = 1.0 if has else 0.35
		sw.accessibility_description = "Selected" if has and String(sw.get_meta(&"hex")).to_upper() == c.colour.to_upper() else ""
	if has:
		_finish.select(ObjectComponent.FINISHES.find(c.finish), false)
		for field: String in _steps:
			var s: KuiStepper = _steps[field]
			s.set_value((int(c.get(field)) - s.offset) / s.unit, false)
	for s: KuiStepper in _steps.values():
		s.visible = has
		(s.get_meta(&"column") as Control).visible = has
	_finish.visible = has
	_syncing = false
	_stage_area.accessibility_description = _describe()
	_relayout.call_deferred()


func _prim_name(primitive_id: String) -> String:
	for p in catalog.primitives:
		if p["id"] == primitive_id:
			return String(p["name"])
	return primitive_id


func _describe() -> String:
	var n := current().components.size()
	if n == 0:
		return "%s: empty." % current().name
	return "%s: %d pieces." % [current().name, n]


# -------------------------------------------------------------- feedback --

func _ok(kind: StringName, text: String) -> void:
	sfx.play_ui(&"ui.land" if kind == &"land" else &"ui.tap")
	haptics.play(&"haptic.land" if kind == &"land" else &"haptic.tick", 0.4)
	_say(text)
	last_feedback = kind
	feedback.emit(kind)


func _nope(text: String) -> bool:
	sfx.play_ui(&"ui.nope")
	haptics.play(&"haptic.nope", 0.5)
	_message.text = text
	Motion.wobble(_message)
	_show_toast()
	last_feedback = &"nope"
	feedback.emit(&"nope")
	return false


func _say(text: String) -> void:
	_message.text = text
	_show_toast()


func _show_toast() -> void:
	if _toast == null:
		return
	_toast_serial += 1
	var serial := _toast_serial
	_toast.visible = true
	_toast.modulate.a = 1.0
	_place_toast()
	if not is_inside_tree():
		return
	await get_tree().create_timer(2.2).timeout
	if serial != _toast_serial or not is_instance_valid(_toast):
		return
	if BrandSettings.reduced_motion:
		_toast.visible = false
		return
	var fade := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	fade.tween_property(_toast, "modulate:a", 0.0, 0.25)
	fade.tween_callback(func() -> void:
		if serial == _toast_serial:
			_toast.visible = false)
