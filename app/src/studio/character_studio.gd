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
var _tray: HBoxContainer
var _slot_tabs: KuiSegmented
var _slots: Array[String] = []
var _swatches: Array[Button] = []
var _undo: KuiActionButton
var _redo: KuiActionButton
var _save: KuiButton
var _size: KuiStepper
var _turn: KuiStepper
var _message: Label
var _state: Label
var _tiles: Array[PartTile] = []
var _viewport: SubViewport
var _bubble: HelloBubble
var _toast: PanelContainer
var _sheet: StudioSheet
var _bar: PanelContainer
var _chips: KuiHScroll
var _carousel: KuiHScroll
var _strip: KuiHScroll
var _panel: HFlowContainer
var _view: KuiSegmented
var _save_row: HBoxContainer
var _wear: KuiActionButton
var _hello: KuiActionButton
var _picked := ""  ## the part last tapped in the carousel, for "Put on"
var _hello_serial := 0
var _toast_serial := 0
var last_voice: StringName = &""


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

	# Kato is fixed and large at the top; the sheet slides up over his plinth.
	_stage_area = StageDropArea.new()
	_stage_area.name = "Stage"
	_stage_area.stretch = true
	_stage_area.accessibility_name = "Kato's stage"
	add_child(_stage_area)
	var viewport := SubViewport.new()
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.audio_listener_enable_3d = true
	_viewport = viewport
	_stage_area.add_child(viewport)
	stage = StudioStage.new(KatoView.new(catalog))
	viewport.add_child(stage)
	_stage_area.part_dropped.connect(func(data: Dictionary, at: Vector2) -> void: drop_part(data, at))

	_bubble = HelloBubble.new()
	_bubble.name = "HelloBubble"
	add_child(_bubble)

	# The status line floats just above the sheet (a live region for screen readers).
	_toast = PanelContainer.new()
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var toast_box := KuiTheme.box(Tokens.COLOR_BRAND_INK_PANEL, Tokens.RADIUS_CAPSULE)
	toast_box.content_margin_left = Tokens.SPACE_4
	toast_box.content_margin_right = Tokens.SPACE_4
	toast_box.content_margin_top = Tokens.SPACE_1
	toast_box.content_margin_bottom = Tokens.SPACE_1
	_toast.add_theme_stylebox_override(&"panel", toast_box)
	_message = Label.new()
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.add_theme_color_override(&"font_color", Tokens.COLOR_BRAND_PAPER)
	_message.add_theme_font_size_override(&"font_size", Tokens.FONT_SIZE_LABEL)
	_message.accessibility_live = AccessibilityServer.LIVE_POLITE
	_toast.add_child(_message)
	_toast.visible = false
	add_child(_toast)

	_sheet = StudioSheet.new()
	_sheet.name = "Sheet"
	add_child(_sheet)
	_sheet.height_changed.connect(func(_h: float) -> void: _place_stage_and_toast())
	_build_sheet()
	_build_bar()
	resized.connect(_relayout)
	_relayout.call_deferred()


## Chips, carousel and colour strip are always there; size, turn, view and Save
## show as the sheet opens wider.
func _build_sheet() -> void:
	var box := _sheet.content
	for s: String in catalog.slot_names():
		if s != "body":
			_slots.append(s)
	var labels: Array[String] = ["Body"]
	for s in _slots:
		labels.append(s.capitalize())
	var chips_scroll := KuiHScroll.new()
	box.add_child(chips_scroll)
	_slot_tabs = KuiSegmented.new()
	_slot_tabs.setup("Part", labels, "studio.slot", 0 if slot == "body" else maxi(0, _slots.find(slot)) + 1)
	_slot_tabs.chosen.connect(func(i: int, _v: String) -> void: select_slot("body" if i == 0 else _slots[i - 1]))
	chips_scroll.add_child(_slot_tabs)
	_chips = chips_scroll

	_carousel = KuiHScroll.new()
	box.add_child(_carousel)
	_tray = _carousel.row()
	_tray.custom_minimum_size.y = maxf(64.0, float(BrandSettings.min_touch()))

	_strip = KuiHScroll.new()
	box.add_child(_strip)
	var strip_row := _strip.row()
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
		strip_row.add_child(sw)
		_swatches.append(sw)

	# Transform panel: steppers are the accessible controls (no gesture needed).
	_panel = HFlowContainer.new()
	_panel.add_theme_constant_override(&"h_separation", Tokens.TOUCH_GAP)
	_panel.add_theme_constant_override(&"v_separation", Tokens.TOUCH_GAP)
	_panel.alignment = FlowContainer.ALIGNMENT_CENTER
	box.add_child(_panel)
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
	_panel.add_child(_size)
	_panel.add_child(_turn)

	# View: the accessible alternative to orbiting by touch.
	_view = KuiSegmented.new()
	_view.setup("View", VIEWS, "studio.view", 0)
	_view.chosen.connect(func(i: int, _v: String) -> void: set_view(i))
	box.add_child(_view)

	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override(&"separation", Tokens.TOUCH_GAP)
	box.add_child(save_row)
	_state = Label.new()
	_state.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_state.add_theme_color_override(&"font_color", Tokens.COLOR_THEME_DARK_TEXT_SECONDARY)
	_state.accessibility_live = AccessibilityServer.LIVE_POLITE
	save_row.add_child(_state)
	_save = _button("Save", KuiButton.Style.PRIMARY, save)
	save_row.add_child(_save)
	_save_row = save_row
	_show_slot(slot)


## The fixed action bar: always on screen, never scrolls.
func _build_bar() -> void:
	_bar = PanelContainer.new()
	var bar_box := KuiTheme.box(Tokens.COLOR_BRAND_INK, 0, Tokens.COLOR_BRAND_INK_PANEL.lightened(0.12), 1)
	bar_box.content_margin_left = Tokens.SPACE_3
	bar_box.content_margin_right = Tokens.SPACE_3
	bar_box.content_margin_top = Tokens.SPACE_2
	bar_box.content_margin_bottom = Tokens.SPACE_2
	_bar.add_theme_stylebox_override(&"panel", bar_box)
	add_child(_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", Tokens.TOUCH_GAP)
	_bar.add_child(row)
	_undo = _bar_button("Undo", KuiActionButton.Glyph.UNDO, "studio.undo", undo)
	_redo = _bar_button("Redo", KuiActionButton.Glyph.REDO, "studio.redo", redo)
	_wear = _bar_button("Put on", KuiActionButton.Glyph.WEAR, "studio.wear", _on_wear_pressed)
	_hello = _bar_button("Say hello", KuiActionButton.Glyph.HELLO, "studio.hello", say_hello)
	for b in [_undo, _redo, _wear, _hello]:
		row.add_child(b)


func _bar_button(text: String, glyph: KuiActionButton.Glyph, test_id: String, action: Callable) -> KuiActionButton:
	var b := KuiActionButton.new()
	b.setup(text, glyph, test_id)
	b.feedback.connect(func(sound: StringName, haptic: StringName) -> void:
		sfx.play_ui(sound)
		haptics.play(haptic, 0.3))
	b.pressed.connect(action)
	return b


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


# ---------------------------------------------------------------- layout --

## Sizes the bar, the sheet's three snap heights and the stage. Runs whenever
## the screen or the content changes size (rotation, text size, a new slot).
func _relayout() -> void:
	if _bar == null or size.x <= 0.0:
		return
	var bar_h := _bar.get_combined_minimum_size().y
	_bar.position = Vector2(0, size.y - bar_h)
	_bar.size = Vector2(size.x, bar_h)
	_sheet.bottom_inset = bar_h
	var gaps := float(Tokens.SPACE_3)
	var head := StudioSheet.GRAB_HEIGHT
	var peek := head + _chips.get_combined_minimum_size().y + gaps + _carousel.get_combined_minimum_size().y
	var half := peek + gaps + _strip.get_combined_minimum_size().y
	var full := half
	for extra: Control in [_panel, _view, _save_row]:
		if extra.visible:
			full += gaps + extra.get_combined_minimum_size().y
	full += 4.0
	# Kato keeps at least 40% of the screen above the bar, however wide the sheet is.
	var room := size.y - bar_h - size.y * 0.40
	full = minf(full, maxf(room, half))
	half = minf(half, full)
	peek = minf(peek, half)
	_sheet.set_snaps([peek, half, full] as Array[float])
	_place_stage_and_toast()


## The stage fills the space above the *small* sheet; a wider sheet slides over his plinth.
func _place_stage_and_toast() -> void:
	if _sheet == null or _stage_area == null:
		return
	var peek_top := size.y - _sheet.bottom_inset - _sheet.snaps[0]
	_stage_area.position = Vector2.ZERO
	_stage_area.size = Vector2(size.x, maxf(0.0, peek_top))
	_toast.size = _toast.get_combined_minimum_size()
	_toast.position = Vector2((size.x - _toast.size.x) / 2.0, _sheet.top_y() - _toast.size.y - Tokens.SPACE_2)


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
		tile.accessibility_description = "Press to wear it."
		tile.drag_enabled = false  # a swipe scrolls the carousel; pressing wears the part
		tile.pressed.connect(_on_tile_pressed.bind(of_slot, part_id))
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
	_show_toast()


## The status line fades in above the sheet for a moment (no motion under Reduce Motion).
func _show_toast() -> void:
	if _toast == null:
		return
	_toast_serial += 1
	var serial := _toast_serial
	_toast.visible = true
	_toast.modulate.a = 1.0
	_place_stage_and_toast()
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


func _on_tile_pressed(of_slot: String, part_id: String) -> void:
	_picked = part_id
	wear(of_slot, part_id)


## "Put on" wears the part last tapped in this slot, or the first one; when
## something is already worn it becomes "Take off".
func _on_wear_pressed() -> void:
	if not worn(slot).is_empty() and slot != "body":
		take_off()
		return
	var ids := catalog.parts_in(slot)
	if slot == "body" or ids.is_empty():
		_nope("Pick a part type with parts first.")
		return
	wear(slot, _picked if ids.has(_picked) else ids[0])


## Say hello: the same premium wave, voice and "Hi!" bubble as the proof screen.
func say_hello() -> void:
	var kato := stage.kato
	kato.wave(stage.camera.global_position)
	_message.text = HelloBubble.SPOKEN
	_show_toast()
	last_feedback = &"hello"
	feedback.emit(&"hello")
	_hello_serial += 1
	var serial := _hello_serial
	var delay := AssemblyProof.HELLO_VOICE_DELAY_QUIET if BrandSettings.reduced_motion else AssemblyProof.HELLO_VOICE_DELAY
	await get_tree().create_timer(delay).timeout
	if serial != _hello_serial or not is_inside_tree():
		return  # pressed again: the newer hello speaks
	var id := Sfx.hello_id()
	last_voice = id if sfx.play_at(id, kato.voice) else &""
	haptics.play(&"haptic.tick", 0.35)
	_bubble.show_hi(_bubble_anchor())


## Just above Kato's head (or hat), a little to his left, in this screen's coordinates.
func _bubble_anchor() -> Vector2:
	var kato := stage.kato
	var top := kato.hat_socket_position().y + (0.6 if kato.hat_id != "" else 0.22)
	var head := Vector3(kato.global_position.x + 0.3, top, kato.global_position.z)
	var on_stage := stage.to_screen(head)
	var vp_size := Vector2(_viewport.size)
	var area := _stage_area.get_global_rect()
	var scale_to_area := area.size / vp_size if vp_size.x > 0 and vp_size.y > 0 else Vector2.ONE
	return area.position + on_stage * scale_to_area - get_global_rect().position


func _nope(text: String) -> bool:
	sfx.play_ui(&"ui.nope")
	haptics.play(&"haptic.nope", 0.5)
	_message.text = text
	Motion.wobble(_message)
	_show_toast()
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
	var can_remove := not current.is_empty() and slot != "body"
	if can_remove:
		_wear.set_label("Take off", KuiActionButton.Glyph.REMOVE)
	else:
		_wear.set_label("Put on", KuiActionButton.Glyph.WEAR)
	_wear.disabled = slot == "body" or catalog.parts_in(slot).is_empty()
	_state.text = "Saved" if is_saved() else "Not saved yet"
	_size.set_value((int(current.get("scale_pct", 100)) - 100) / SCALE_STEP, false)
	_turn.set_value(int(current.get("yaw_deg", 0)) / YAW_STEP, false)
	# Skinned parts (ears, glasses, scarf, shoes, tails) fit Kato's shape, so
	# only socket parts (hats) can be resized and turned.
	var fitted: bool = catalog.slot_info(slot).get("attach", "socket") == "skinned"
	_size.visible = slot != "body" and not fitted
	_turn.visible = slot != "body" and not fitted
	_panel.visible = _size.visible
	var tinted := _colour_target()
	for sw in _swatches:
		sw.disabled = current.is_empty()
		sw.accessibility_description = "Selected" if String(sw.get_meta(&"colour")).to_upper() == String(tinted.get("colour", "")).to_upper() else ""
	for t in _tiles:
		t.set_pressed_no_signal(t.part_id == current.get("part_id", ""))
	_stage_area.accessibility_description = A11y.describe_character(character(), catalog)
	_relayout.call_deferred()
