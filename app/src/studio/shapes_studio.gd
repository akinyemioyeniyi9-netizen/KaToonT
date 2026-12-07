class_name ShapesStudio
extends Control
## PR-13 Shapes (KAT-F02): the 20 shape presets in four categories, the 48-colour
## palette, and the board where shapes are placed, recoloured, made see-through,
## rotated, resized, layered and grouped. Every edit is a command on the
## project (undo and redo), and the board saves and reopens atomically.

signal feedback(kind: StringName)

const PROJECT_ID := "shape-board"
const STEP_ALPHA := 10
const STEP_ROTATE := 15
const STEP_SIZE := 10
const STEP_POS := 50

var shapes: ShapeCatalog
var palette: PaletteCatalog
var project: Project
var bus: CommandBus
var store: ProjectStore
var board: ShapeBoard
var sfx: Sfx
var haptics: Haptics
var category := ""
var preset := ""  ## the preset chosen in the tray, placed by "Add" or a tap on the board
var selected_id := ""
var saved_revision := -1
var last_feedback: StringName = &""

var _tray: HFlowContainer
var _tiles: Array[ShapePreview] = []
var _fill: PalettePicker
var _line: PalettePicker
var _alpha: KuiStepper
var _rotate: KuiStepper
var _size: KuiStepper
var _px: KuiStepper
var _py: KuiStepper
var _undo: KuiButton
var _redo: KuiButton
var _remove: KuiButton
var _front: KuiButton
var _back: KuiButton
var _group: KuiButton
var _ungroup: KuiButton
var _state: Label
var _message: Label
var _next_id := 1


func _init(p_store: ProjectStore = null) -> void:
	shapes = ShapeCatalog.load_default()
	palette = PaletteCatalog.load_default()
	store = p_store if p_store != null else ProjectStore.new("user://projects")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = KuiTheme.build(true)
	sfx = Sfx.new()
	add_child(sfx)
	haptics = Haptics.new()
	add_child(haptics)
	var loaded := store.load_project(PROJECT_ID)
	project = loaded["project"] if loaded.get("ok", false) else Project.new(PROJECT_ID, "Shape board")
	for item in project.shapes:
		var n := item.id.trim_prefix("s").to_int()
		_next_id = maxi(_next_id, n + 1)
	bus = CommandBus.new(project)
	category = shapes.categories[0]["id"]
	_build_ui()
	bus.changed.connect(_on_changed)
	saved_revision = project.revision
	_refresh()


# -------------------------------------------------------------------- UI --

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Tokens.COLOR_BRAND_INK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.add_theme_constant_override(&"separation", 0)
	add_child(column)
	var top := MarginContainer.new()
	top.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top.size_flags_stretch_ratio = 0.9
	top.add_theme_constant_override(&"margin_top", 64)
	column.add_child(top)
	board = ShapeBoard.new()
	board.project = project
	board.selected.connect(select)
	board.moved.connect(func(id: String, x: int, y: int) -> void: _edit(id, {"x": x, "y": y}, "Moved."))
	board.tapped_empty.connect(func(at: Vector2i) -> void:
		if preset != "":
			place(preset, at.x, at.y))
	top.add_child(board)
	var card := KuiCard.new()
	card.title = "Shapes"
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 1.4
	column.add_child(card)
	_build_card(card)


func _build_card(card: KuiCard) -> void:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.content.add_child(scroll)
	var pad := MarginContainer.new()
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		pad.add_theme_constant_override(side, Tokens.SPACE_4)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(pad)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", Tokens.SPACE_3)
	pad.add_child(box)

	var names: Array[String] = []
	for c in shapes.categories:
		names.append(c["name"])
	var cats := KuiChoices.new()
	cats.setup("Shape type", names, "shapes.category", 0)
	cats.chosen.connect(func(i: int, _v: String) -> void: show_category(shapes.categories[i]["id"]))
	box.add_child(cats)
	_tray = _flow()
	box.add_child(_tray)
	show_category(category)

	var add_row := _flow()
	box.add_child(add_row)
	add_row.add_child(_button("Add shape", KuiButton.Style.PRIMARY, func() -> void: place(preset, 500, 500)))
	_remove = _button("Remove", KuiButton.Style.SECONDARY, remove_selected)
	_undo = _button("Undo", KuiButton.Style.SECONDARY, undo)
	_redo = _button("Redo", KuiButton.Style.SECONDARY, redo)
	for b in [_remove, _undo, _redo]:
		add_row.add_child(b)

	_fill = PalettePicker.new()
	_fill.setup(palette, "Fill", "shapes.fill")
	_fill.picked.connect(func(hex: String) -> void: set_fill(hex))
	box.add_child(_fill)
	_line = PalettePicker.new()
	_line.setup(palette, "Outline", "shapes.outline")
	_line.picked.connect(func(hex: String) -> void: set_outline(hex))
	box.add_child(_line)

	var steppers := _flow()
	box.add_child(steppers)
	_alpha = _stepper("see-through", "shapes.alpha", 1, 10, 10, STEP_ALPHA, "%", 0, func() -> void: _commit_steppers())
	_rotate = _stepper("turn", "shapes.rotate", -12, 12, 0, STEP_ROTATE, "°", 0, func() -> void: _commit_steppers())
	_size = _stepper("size", "shapes.size", 2, 30, 10, STEP_SIZE, "%", 0, func() -> void: _commit_steppers())
	_px = _stepper("across", "shapes.x", 0, 20, 10, STEP_POS, "", 0, func() -> void: _commit_steppers())
	_py = _stepper("down", "shapes.y", 0, 20, 10, STEP_POS, "", 0, func() -> void: _commit_steppers())
	for s in [_alpha, _rotate, _size, _px, _py]:
		steppers.add_child(s)

	var layers := _flow()
	box.add_child(layers)
	_front = _button("Bring forward", KuiButton.Style.SECONDARY, func() -> void: move_layer(1))
	_back = _button("Send back", KuiButton.Style.SECONDARY, func() -> void: move_layer(-1))
	_group = _button("Group with below", KuiButton.Style.SECONDARY, group_with_below)
	_ungroup = _button("Ungroup", KuiButton.Style.SECONDARY, ungroup)
	for b in [_front, _back, _group, _ungroup]:
		layers.add_child(b)
	layers.add_child(_button("Save", KuiButton.Style.PRIMARY, save))

	_state = Label.new()
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_state.add_theme_color_override(&"font_color", Tokens.COLOR_THEME_DARK_TEXT_SECONDARY)
	_state.accessibility_live = AccessibilityServer.LIVE_POLITE
	box.add_child(_state)
	_message = Label.new()
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.add_theme_color_override(&"font_color", Tokens.COLOR_THEME_DARK_TEXT_SECONDARY)
	_message.accessibility_live = AccessibilityServer.LIVE_POLITE
	_message.text = "Pick a shape, then tap Add shape or tap the board."
	box.add_child(_message)


func _stepper(spoken: String, test_id: String, lo: int, hi: int, start: int, unit: int, suffix: String, off: int, on_change: Callable) -> KuiStepper:
	var s := KuiStepper.new()
	s.setup(spoken, test_id, lo, hi, start)
	s.unit = unit
	s.suffix = suffix
	s.offset = off
	s.set_value(start, false)
	s.value_changed.connect(func(_v: int) -> void: on_change.call())
	return s


func _flow() -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override(&"h_separation", Tokens.TOUCH_GAP)
	f.add_theme_constant_override(&"v_separation", Tokens.TOUCH_GAP)
	f.alignment = FlowContainer.ALIGNMENT_CENTER
	return f


func _button(label: String, style: KuiButton.Style, action: Callable) -> KuiButton:
	var b := KuiButton.new()
	b.style = style
	b.text = label
	b.accessibility_name = label
	b.feedback.connect(func(sound: StringName, haptic: StringName) -> void:
		sfx.play_ui(sound)
		haptics.play(haptic, 0.3))
	b.pressed.connect(action)
	return b


# --------------------------------------------------------------- actions --

func show_category(category_id: String) -> void:
	category = category_id
	if _tray == null:
		return
	for c in _tray.get_children():
		c.queue_free()
	_tiles.clear()
	for entry in shapes.in_category(category_id):
		var tile := ShapePreview.new()
		tile.setup(entry["id"], entry["name"], Tokens.COLOR_BRAND_VIOLET, Tokens.COLOR_BRAND_PAPER)
		tile.pressed.connect(choose_preset.bind(entry["id"]))
		tile.set_pressed_no_signal(entry["id"] == preset)
		_tray.add_child(tile)
		_tiles.append(tile)


func choose_preset(shape_id: String) -> bool:
	if not shapes.has_shape(shape_id):
		return _nope("That shape is not available.")
	preset = shape_id
	for t in _tiles:
		t.set_pressed_no_signal(t.shape_id == shape_id)
	_say("%s chosen. Tap Add shape." % shapes.shape(shape_id)["name"])
	return true


## Places the preset on the board at (x, y) in board units.
func place(shape_id: String, x: int = 500, y: int = 500) -> bool:
	if shape_id == "":
		return _nope("Pick a shape first.")
	var item := ShapeItem.new("s%d" % _next_id, shape_id)
	item.x = x
	item.y = y
	var first := palette.colours[0]
	item.fill = palette.in_group("vibrant")[0]["hex"] if palette.in_group("vibrant").size() > 0 else first["hex"]
	if bus.execute(ShapeCommands.Place.new(item, shapes)) != "":
		return _nope("That shape could not be placed.")
	_next_id += 1
	select(item.id)
	sfx.play_ui(&"ui.land")
	haptics.play(&"haptic.land", 0.5)
	_say("%s placed." % shapes.shape(shape_id)["name"])
	last_feedback = &"land"
	feedback.emit(&"land")
	return true


func select(item_id: String) -> void:
	selected_id = item_id
	board.selected_id = item_id
	_refresh()


func selected_item() -> ShapeItem:
	for item in project.shapes:
		if item.id == selected_id:
			return item
	return null


func set_fill(hex: String) -> bool:
	if not palette.has_hex(hex):
		return _nope("That colour is not in the palette.")
	return _edit(selected_id, {"fill": hex}, "New fill: %s." % palette.name_of(hex))


func set_outline(hex: String) -> bool:
	if not palette.has_hex(hex):
		return _nope("That colour is not in the palette.")
	return _edit(selected_id, {"outline": hex}, "New outline: %s." % palette.name_of(hex))


func set_look(alpha_pct: int, rotation_deg: int, size_pct: int, x: int, y: int) -> bool:
	return _edit(selected_id, {"alpha_pct": alpha_pct, "rotation_deg": rotation_deg, "size_pct": size_pct, "x": x, "y": y}, "Adjusted.")


func _commit_steppers() -> void:
	if selected_item() == null:
		return
	set_look(_alpha.value * STEP_ALPHA, _rotate.value * STEP_ROTATE, _size.value * STEP_SIZE,
		_px.value * STEP_POS, _py.value * STEP_POS)


func _edit(item_id: String, changes: Dictionary, done: String) -> bool:
	if item_id == "":
		return _nope("Pick a shape on the board first.")
	if bus.execute(ShapeCommands.Edit.new(item_id, changes)) != "":
		return _nope("That change is not allowed.")
	sfx.play_ui(&"ui.tap")
	haptics.play(&"haptic.tick", 0.3)
	_say(done)
	return true


func remove_selected() -> bool:
	if bus.execute(ShapeCommands.Remove.new(selected_id)) != "":
		return _nope("Pick a shape on the board first.")
	selected_id = ""
	board.selected_id = ""
	_say("Shape removed.")
	return true


func move_layer(delta: int) -> bool:
	var err := bus.execute(ShapeCommands.Layer.new(selected_id, delta))
	if err != "":
		return _nope("It is already at the %s." % ("front" if delta > 0 else "back"))
	_say("Layer changed.")
	return true


func group_with_below() -> bool:
	var i := project.shapes.find(selected_item())
	if selected_item() == null or i < 1:
		return _nope("Pick a shape that has another shape below it.")
	var gid := selected_item().group if selected_item().group != "" else project.shapes[i - 1].group
	if gid == "":
		gid = "g%d" % _next_id
		_next_id += 1
	var ids := PackedStringArray([selected_id, project.shapes[i - 1].id])
	if bus.execute(ShapeCommands.Group.new(ids, gid)) != "":
		return _nope("Those shapes cannot be grouped.")
	_say("Grouped.")
	return true


func ungroup() -> bool:
	var item := selected_item()
	if item == null or item.group == "":
		return _nope("That shape is not in a group.")
	var ids := PackedStringArray()
	for other in project.shapes:
		if other.group == item.group:
			ids.append(other.id)
	if bus.execute(ShapeCommands.Group.new(ids, "")) != "":
		return _nope("Could not ungroup.")
	_say("Ungrouped.")
	return true


func undo() -> void:
	if bus.undo():
		sfx.play_ui(&"ui.undo")
		_say("Undone.")


func redo() -> void:
	if bus.redo():
		sfx.play_ui(&"ui.undo")
		_say("Redone.")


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


func _say(text: String) -> void:
	_message.text = text


func _nope(text: String) -> bool:
	sfx.play_ui(&"ui.nope")
	haptics.play(&"haptic.nope", 0.5)
	_message.text = text
	Motion.wobble(_message)
	last_feedback = &"nope"
	feedback.emit(&"nope")
	return false


func _on_changed(_p: Project) -> void:
	board.queue_redraw()
	_refresh()


func _refresh() -> void:
	if _undo == null:
		return
	if selected_item() == null:
		selected_id = ""
		board.selected_id = ""
	var item := selected_item()
	_undo.disabled = not bus.can_undo()
	_redo.disabled = not bus.can_redo()
	_remove.disabled = item == null
	_front.disabled = item == null
	_back.disabled = item == null
	_group.disabled = item == null
	_ungroup.disabled = item == null or item.group == ""
	_state.text = "Saved" if is_saved() else "Not saved yet"
	if item != null:
		_alpha.set_value(item.alpha_pct / STEP_ALPHA, false)
		_rotate.set_value(item.rotation_deg / STEP_ROTATE, false)
		_size.set_value(item.size_pct / STEP_SIZE, false)
		_px.set_value(item.x / STEP_POS, false)
		_py.set_value(item.y / STEP_POS, false)
		_fill.mark(item.fill)
		_line.mark(item.outline)
	board.accessibility_description = "%d shapes on the board." % project.shapes.size()
