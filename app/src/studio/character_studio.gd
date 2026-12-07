class_name CharacterStudio
extends Control
## PR-12 Character Studio (KAT-F01, F08): assemble Kato from bundled parts,
## slot by slot. Pick a slot, pick a part (tap, or drag onto Kato), recolour,
## change size and turn within the permitted limits, orbit round him, undo and
## redo, and save. Every change goes through the CommandBus on the domain
## Project (ADR-004); the stage is a projection. Parts are looked up by ID in
## the asset manifest, so an unknown or incompatible reference is refused with
## a message and changes nothing (AC-F01.4).

signal feedback(kind: StringName)

const CHARACTER_ID := "kato"
const PROJECT_ID := "character-studio"
const VIEWS: Array[String] = ["Front", "Side", "Rear"]
const VIEW_DEG: Array[float] = [0.0, 90.0, 180.0]
const SCALE_STEP := 5
const YAW_STEP := 5

var catalog: PartCatalog
var project: Project
var bus: CommandBus
var store: ProjectStore
var stage: StudioStage
var sfx: Sfx
var haptics: Haptics
var slot := "hat"  ## the slot being edited
var saved_revision := -1
var last_feedback: StringName = &""

var _stage_area: StageDropArea
var _tray: HFlowContainer
var _slot_tabs: KuiSegmented
var _slots: Array[String] = []
var _swatches: Array[Button] = []
var _undo: KuiButton
var _redo: KuiButton
var _remove: KuiButton
var _save: KuiButton
var _size: KuiStepper
var _turn: KuiStepper
var _message: Label
var _state: Label
var _tiles: Array[PartTile] = []


func _init(p_catalog: PartCatalog = null, p_store: ProjectStore = null) -> void:
	catalog = p_catalog if p_catalog != null else PartCatalog.load_default()
	store = p_store if p_store != null else ProjectStore.new("user://projects")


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
	_show_slot(slot)
	_on_changed(project)
	saved_revision = project.revision


## Reopens the saved character, or starts from the default Kato.
func _open_project() -> void:
	var loaded := store.load_project(PROJECT_ID)
	if loaded.get("ok", false) and loaded["project"].characters.has(CHARACTER_ID):
		project = loaded["project"]
	else:
		project = Project.new(PROJECT_ID, "Character Studio")
		var kato := Character.new(CHARACTER_ID, "Kato")
		var spec: Dictionary = catalog.part("body", "kato_bean")
		kato.parts.append({"slot": "body", "part_id": "kato_bean", "colour": spec.get("default_colour", "#" + Tokens.COLOR_BRAND_CORAL.to_html(false))})
		project.characters[CHARACTER_ID] = kato
	bus = CommandBus.new(project)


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

	_stage_area = StageDropArea.new()
	_stage_area.name = "Stage"
	_stage_area.stretch = true
	_stage_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage_area.size_flags_stretch_ratio = 1.0
	_stage_area.accessibility_name = "Kato's stage"
	column.add_child(_stage_area)
	var viewport := SubViewport.new()
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.audio_listener_enable_3d = true
	_stage_area.add_child(viewport)
	stage = StudioStage.new(KatoView.new(catalog))
	viewport.add_child(stage)
	_stage_area.part_dropped.connect(func(data: Dictionary, at: Vector2) -> void: drop_part(data, at))

	var card := KuiCard.new()
	card.title = "Character Studio"
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 1.1
	column.add_child(card)
	# Children are ready before this node's _ready runs, so the card's content box exists.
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

	# View: the accessible alternative to orbiting by touch.
	var view := KuiSegmented.new()
	view.setup("View", VIEWS, "studio.view", 0)
	view.chosen.connect(func(i: int, _v: String) -> void: set_view(i))
	box.add_child(view)

	# Slots that have parts to choose from.
	for s: String in catalog.slot_names():
		if s != "body":
			_slots.append(s)
	var labels: Array[String] = ["Body"]
	for s in _slots:
		labels.append(s.capitalize())
	_slot_tabs = KuiSegmented.new()
	_slot_tabs.setup("Part", labels, "studio.slot", 0 if slot == "body" else maxi(0, _slots.find(slot)) + 1)
	_slot_tabs.chosen.connect(func(i: int, _v: String) -> void: select_slot("body" if i == 0 else _slots[i - 1]))
	box.add_child(_slot_tabs)

	_tray = _flow()
	box.add_child(_tray)

	var swatches := _flow()
	box.add_child(swatches)
	for hex in catalog.colours:
		var sw := Button.new()
		sw.custom_minimum_size = Vector2.ONE * BrandSettings.min_touch()
		sw.accessibility_name = "Colour: %s" % A11y.colour_name(hex)
		sw.tooltip_text = A11y.colour_name(hex)
		sw.set_meta(&"colour", hex)
		var style := KuiTheme.box(PartCatalog.colour_of(hex), Tokens.RADIUS_CAPSULE, Tokens.COLOR_BRAND_PAPER, 2)
		for st: StringName in [&"normal", &"hover", &"pressed"]:
			sw.add_theme_stylebox_override(st, style)
		sw.add_theme_stylebox_override(&"focus", KuiTheme.focus_ring())
		sw.pressed.connect(set_colour.bind(hex))
		swatches.add_child(sw)
		_swatches.append(sw)

	# Transform panel: steppers are the accessible controls (no gesture needed).
	var panel := _flow()
	box.add_child(panel)
	_size = KuiStepper.new()
	_size.setup("size", "studio.size", Validation.SCALE_PCT_MIN / SCALE_STEP - 20, Validation.SCALE_PCT_MAX / SCALE_STEP - 20, 0)
	_size.offset = 100
	_size.unit = SCALE_STEP
	_size.suffix = "%"
	_size.set_value(0, false)
	_size.value_changed.connect(func(_v: int) -> void: _apply_transform())
	_turn = KuiStepper.new()
	_turn.setup("turn", "studio.turn", Validation.YAW_DEG_MIN / YAW_STEP, Validation.YAW_DEG_MAX / YAW_STEP, 0)
	_turn.unit = YAW_STEP
	_turn.suffix = "°"
	_turn.set_value(0, false)
	_turn.value_changed.connect(func(_v: int) -> void: _apply_transform())
	panel.add_child(_size)
	panel.add_child(_turn)

	var actions := _flow()
	box.add_child(actions)
	_undo = _button("Undo", KuiButton.Style.SECONDARY, undo)
	_redo = _button("Redo", KuiButton.Style.SECONDARY, redo)
	_remove = _button("Take off", KuiButton.Style.SECONDARY, take_off)
	_save = _button("Save", KuiButton.Style.PRIMARY, save)
	for b in [_undo, _redo, _remove, _save]:
		actions.add_child(b)

	_state = Label.new()
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_state.add_theme_color_override(&"font_color", Tokens.COLOR_THEME_DARK_TEXT_SECONDARY)
	_state.accessibility_live = AccessibilityServer.LIVE_POLITE
	box.add_child(_state)
	_message = Label.new()
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.add_theme_color_override(&"font_color", Tokens.COLOR_THEME_DARK_TEXT_SECONDARY)
	_message.add_theme_font_size_override(&"font_size", Tokens.FONT_SIZE_LABEL)
	_message.accessibility_live = AccessibilityServer.LIVE_POLITE
	box.add_child(_message)
	_show_slot(slot)
	_refresh()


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

func character() -> Character:
	return project.characters[CHARACTER_ID]


func worn(of_slot: String) -> Dictionary:
	for p: Dictionary in character().parts:
		if p["slot"] == of_slot:
			return p
	return {}


func select_slot(new_slot: String) -> bool:
	if not catalog.has_slot(new_slot):
		return _nope("That part type is not available.")
	slot = new_slot
	if _slot_tabs != null:
		_slot_tabs.select(0 if slot == "body" else _slots.find(slot) + 1, false)
	_show_slot(new_slot)
	_refresh()
	return true


func _show_slot(of_slot: String) -> void:
	if _tray == null:
		return
	for c in _tray.get_children():
		c.queue_free()
	_tiles.clear()
	var ids := catalog.parts_in(of_slot)
	if of_slot == "body" or ids.is_empty():
		var note := Label.new()
		note.text = "Pick a colour for Kato." if of_slot == "body" else "More %s parts are on the way." % of_slot
		note.add_theme_color_override(&"font_color", Tokens.COLOR_THEME_DARK_TEXT_SECONDARY)
		_tray.add_child(note)
		return
	for part_id in ids:
		var spec := catalog.part(of_slot, part_id)
		var tile := PartTile.new()
		tile.setup(of_slot, part_id, "%s %s" % [spec.get("name", part_id), of_slot], load(spec["thumbnail"]))
		tile.accessibility_description = "Press to wear it. Or drag it onto Kato."
		tile.pressed.connect(wear.bind(of_slot, part_id))
		_tray.add_child(tile)
		_tiles.append(tile)


## A part dropped on the stage goes on if it is valid; anything else is refused.
func drop_part(data: Dictionary, _at: Vector2) -> bool:
	if data.get("kind") != "part":
		return _nope("That does not go on Kato.")
	return wear(String(data.get("slot", "")), String(data.get("part_id", "")))


## Puts `part_id` on in `of_slot`. Unknown slots or parts are refused and
## change nothing (AC-F01.4).
func wear(of_slot: String, part_id: String) -> bool:
	if of_slot == "body":
		return _nope("Kato's body cannot be swapped.")
	var spec := catalog.part(of_slot, part_id)
	var part := {"slot": of_slot, "part_id": part_id, "colour": spec.get("default_colour", "#" + Tokens.COLOR_BRAND_WHITE.to_html(false))}
	var err := bus.execute(Commands.SetPart.new(CHARACTER_ID, part, catalog))
	if err != "":
		return _nope("That part is not available.")
	sfx.play_ui(&"ui.land")
	haptics.play(&"haptic.land", 0.5)
	_say("Kato is wearing the %s." % String(spec.get("name", part_id)).to_lower())
	last_feedback = &"land"
	feedback.emit(&"land")
	return true


func take_off() -> bool:
	var err := bus.execute(Commands.RemovePart.new(CHARACTER_ID, slot, catalog))
	if err != "":
		return _nope("Nothing to take off.")
	_say("Taken off.")
	return true


## The part a colour choice changes: the worn part, or the body when the part
## is plush that follows Kato's colour (ears, most tails: "recolour": "body").
func _colour_target() -> Dictionary:
	var current := worn(slot)
	if slot != "body" and not current.is_empty() \
			and catalog.part(slot, current["part_id"]).get("recolour", "part") == "body":
		return worn("body")
	return current


## Recolours the part in the current slot (the body for "body", and for
## parts that follow the body colour).
func set_colour(hex: String) -> bool:
	var current := _colour_target()
	if current.is_empty():
		return _nope("Put something on first.")
	var part := current.duplicate()
	part["colour"] = hex
	if bus.execute(Commands.SetPart.new(CHARACTER_ID, part, catalog)) != "":
		return _nope("That colour is not available.")
	sfx.play_ui(&"ui.tap")
	haptics.play(&"haptic.tick", 0.3)
	_say("New colour.")
	return true


## Size in whole per cent and turn in whole degrees, within the permitted limits.
func set_transform(scale_pct: int, yaw_deg: int) -> bool:
	if slot == "body":
		return _nope("Pick a part to resize.")
	if bus.execute(Commands.SetPartTransform.new(CHARACTER_ID, slot, scale_pct, yaw_deg)) != "":
		return _nope("That size or turn is not allowed.")
	_say("Adjusted.")
	return true


func _apply_transform() -> void:
	if worn(slot).is_empty():
		return
	set_transform(100 + _size.value * SCALE_STEP, _turn.value * YAW_STEP)


func set_view(index: int) -> void:
	stage.orbit_to(VIEW_DEG[clampi(index, 0, VIEW_DEG.size() - 1)])


func undo() -> void:
	if bus.undo():
		sfx.play_ui(&"ui.undo")
		_say("Undone.")


func redo() -> void:
	if bus.redo():
		sfx.play_ui(&"ui.undo")
		_say("Redone.")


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
	stage.kato.apply_character(character())
	_refresh()


func _refresh() -> void:
	if _undo == null:
		return
	_undo.disabled = not bus.can_undo()
	_redo.disabled = not bus.can_redo()
	var current := worn(slot)
	_remove.disabled = current.is_empty() or slot == "body"
	_state.text = "Saved" if is_saved() else "Not saved yet"
	_size.set_value((int(current.get("scale_pct", 100)) - 100) / SCALE_STEP, false)
	_turn.set_value(int(current.get("yaw_deg", 0)) / YAW_STEP, false)
	# Skinned parts (ears, glasses, scarf, shoes, tails) fit Kato's shape, so
	# only socket parts (hats) can be resized and turned.
	var fitted: bool = catalog.slot_info(slot).get("attach", "socket") == "skinned"
	_size.visible = slot != "body" and not fitted
	_turn.visible = slot != "body" and not fitted
	var tinted := _colour_target()
	for sw in _swatches:
		sw.disabled = current.is_empty()
		sw.accessibility_description = "Selected" if String(sw.get_meta(&"colour")).to_upper() == String(tinted.get("colour", "")).to_upper() else ""
	for t in _tiles:
		t.set_pressed_no_signal(t.part_id == current.get("part_id", ""))
	_stage_area.accessibility_description = A11y.describe_character(character(), catalog)
