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
var _save: KuiActionButton
var _size: KuiStepper
var _turn: KuiStepper
var _message: Label
var _tiles: Array[PartTile] = []
var _viewport: SubViewport
var _bubble: HelloBubble
var _toast: PanelContainer
var _dock: PanelContainer
var _rail: VBoxContainer
var _adjust: KuiActionButton
var _adjust_open := false
var _dock_slide := 0.0
var _chips: KuiHScroll
var _carousel: KuiHScroll
var _strip: KuiHScroll
var _panel: HFlowContainer
var _view: KuiSegmented
var _hello: KuiActionButton
var _none_tile: Button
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
# Full-bleed stage: Kato fills the screen under a lit plinth. The only chrome
# is a floating glass dock at the bottom (part type, parts, colours), a slim
# rail of round actions on the right edge, and the shell's Back and Checks.
# The camera glides to each part's neighbourhood when a part type is picked.

const RAIL_BUTTON := 56.0
const DOCK_MARGIN := 10.0
## Where the camera looks for each part type: height (m), distance scale, yaw.
const FRAMES := {
	"hat": [1.92, 0.82, 0.0], "ears": [1.9, 0.82, 0.0], "eyewear": [1.7, 0.74, 0.0],
	"neck": [1.4, 0.84, 0.0], "feet": [0.15, 0.95, 0.0], "tail": [0.9, 1.05, 160.0],
}
const FRAME_BODY := [1.2, 1.12, 0.0]


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Tokens.COLOR_BRAND_INK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	_stage_area = StageDropArea.new()
	_stage_area.name = "Stage"
	_stage_area.stretch = true
	_stage_area.accessibility_name = "Kato's stage"
	_stage_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_stage_area)
	var viewport := SubViewport.new()
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.own_world_3d = true  # each stage is its own 3D world: screens built side by side must not show each other's Kato or objects
	viewport.audio_listener_enable_3d = true
	_viewport = viewport
	_stage_area.add_child(viewport)
	stage = StudioStage.new(KatoView.new(catalog))
	viewport.add_child(stage)
	_stage_area.part_dropped.connect(func(data: Dictionary, at: Vector2) -> void: drop_part(data, at))
	_stage_area.dragged.connect(func(dx: float) -> void: stage.orbit_by(-dx * 0.5))

	_bubble = HelloBubble.new()
	_bubble.name = "HelloBubble"
	add_child(_bubble)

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

	_build_rail()
	_build_dock()
	resized.connect(_relayout)
	_relayout.call_deferred()
	_enter.call_deferred()


## Round actions down the right edge: Save, Undo, Redo, Say hello, Adjust.
func _build_rail() -> void:
	_rail = VBoxContainer.new()
	_rail.name = "Rail"
	_rail.add_theme_constant_override(&"separation", Tokens.SPACE_2)
	add_child(_rail)
	_save = _rail_button("Save", KuiActionButton.Glyph.SAVE, "studio.save", save)
	_undo = _rail_button("Undo", KuiActionButton.Glyph.UNDO, "studio.undo", undo)
	_redo = _rail_button("Redo", KuiActionButton.Glyph.REDO, "studio.redo", redo)
	_hello = _rail_button("Hello", KuiActionButton.Glyph.HELLO, "studio.hello", say_hello)
	_adjust = _rail_button("Fit", KuiActionButton.Glyph.TUNE, "studio.adjust", toggle_adjust)
	_adjust.toggle_mode = true


func _rail_button(text: String, glyph: KuiActionButton.Glyph, test_id: String, action: Callable) -> KuiActionButton:
	var b := KuiActionButton.new()
	b.setup(text, glyph, test_id)
	var side := maxf(RAIL_BUTTON, float(BrandSettings.min_touch()))
	b.custom_minimum_size = Vector2(side, side)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.set_glass()
	b.feedback.connect(func(sound: StringName, haptic: StringName) -> void:
		sfx.play_ui(sound)
		haptics.play(haptic, 0.3))
	b.pressed.connect(action)
	_rail.add_child(b)
	return b


## The glass dock: part type chips, a carousel of parts (first is "none"),
## colour dots, and the Fit controls when opened.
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

	for s: String in catalog.slot_names():
		if s != "body":
			_slots.append(s)
	var labels: Array[String] = ["Body"]
	for s in _slots:
		labels.append(s.capitalize())
	_chips = KuiHScroll.new()
	box.add_child(_chips)
	_slot_tabs = KuiSegmented.new()
	_slot_tabs.setup("Part", labels, "studio.slot", 0 if slot == "body" else maxi(0, _slots.find(slot)) + 1)
	_slot_tabs.chosen.connect(func(i: int, _v: String) -> void: select_slot("body" if i == 0 else _slots[i - 1]))
	_chips.add_child(_slot_tabs)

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
		for st: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
			sw.add_theme_stylebox_override(st, style)
		sw.add_theme_stylebox_override(&"focus", KuiTheme.focus_ring())
		sw.pressed.connect(set_colour.bind(hex))
		strip_row.add_child(sw)
		_swatches.append(sw)

	# Fit: steppers are the accessible controls (no gesture needed), plus the
	# view buttons as the accessible alternative to dragging the stage round.
	_panel = HFlowContainer.new()
	_panel.add_theme_constant_override(&"h_separation", Tokens.TOUCH_GAP)
	_panel.add_theme_constant_override(&"v_separation", Tokens.TOUCH_GAP)
	_panel.alignment = FlowContainer.ALIGNMENT_CENTER
	_panel.visible = false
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
	_view = KuiSegmented.new()
	_view.setup("View", VIEWS, "studio.view", 0)
	_view.chosen.connect(func(i: int, _v: String) -> void: set_view(i))
	_view.visible = false
	box.add_child(_view)
	_show_slot(slot)


# ---------------------------------------------------------------- layout --

## Places the rail and the dock, then re-frames Kato in the space above the dock.
## Runs whenever the screen or the content changes size (rotation, text size, a new slot).
func _relayout() -> void:
	if _dock == null or size.x <= 0.0:
		return
	_dock.reset_size()
	var dock_size := _dock.get_combined_minimum_size()
	dock_size.x = size.x - DOCK_MARGIN * 2.0
	_dock.size = dock_size
	_dock.position = Vector2(DOCK_MARGIN, size.y - dock_size.y - DOCK_MARGIN - _dock_slide)
	_dock.modulate.a = 1.0 - clampf(_dock_slide / 60.0, 0.0, 1.0)
	var rail_size := _rail.get_combined_minimum_size()
	_rail.size = rail_size
	_rail.position = Vector2(size.x - rail_size.x - DOCK_MARGIN, 72.0)
	_frame()
	_place_toast()


func _place_toast() -> void:
	if _toast == null or _dock == null:
		return
	_toast.size = _toast.get_combined_minimum_size()
	_toast.position = Vector2((size.x - _toast.size.x) / 2.0, _dock.position.y - _toast.size.y - Tokens.SPACE_2)


## Slides the dock in on first show (a plain fade-less cut under Reduce Motion).
func _enter() -> void:
	if BrandSettings.reduced_motion or not is_inside_tree():
		return
	_dock_slide = 60.0
	_relayout()
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void:
		_dock_slide = v
		_relayout(), 60.0, 0.0, 0.55)


## Glides the camera to this part type's neighbourhood; Kato sits centred in
## the free space above the dock.
func _frame() -> void:
	if stage == null or _dock == null:
		return
	var f: Array = FRAMES.get(slot, FRAME_BODY)
	var free_centre := (_dock.position.y + _dock_slide) / 2.0
	stage.frame_to(float(f[0]), float(f[1]), size.y / 2.0 - free_centre, size.y)
	if float(f[2]) != 0.0:
		stage.orbit_to(float(f[2]))
	elif stage.orbit_deg >= 120.0 and slot != "tail":
		stage.orbit_to(0.0)


func toggle_adjust() -> void:
	set_adjust_open(not _adjust_open)


func set_adjust_open(open: bool) -> void:
	_adjust_open = open
	if _adjust != null:
		_adjust.set_pressed_no_signal(open)
	_refresh()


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
	_frame()
	return true


func _show_slot(of_slot: String) -> void:
	if _tray == null:
		return
	for c in _tray.get_children():
		c.queue_free()
	_tiles.clear()
	_none_tile = null
	var ids := catalog.parts_in(of_slot)
	if of_slot == "body" or ids.is_empty():
		var note := Label.new()
		note.text = "Pick a colour for Kato." if of_slot == "body" else "More %s parts are on the way." % of_slot
		note.add_theme_color_override(&"font_color", Tokens.COLOR_THEME_DARK_TEXT_SECONDARY)
		_tray.add_child(note)
		return
	_none_tile = NoneTile.new()
	_none_tile.accessibility_name = "No %s" % of_slot
	_none_tile.pressed.connect(func() -> void: take_off())
	_tray.add_child(_none_tile)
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


## Tapping a part wears it; tapping the one already worn takes it off.
func _on_tile_pressed(of_slot: String, part_id: String) -> void:
	_picked = part_id
	if worn(of_slot).get("part_id", "") == part_id:
		take_off()
	else:
		wear(of_slot, part_id)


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
	_save.set_label("Saved" if is_saved() else "Save", KuiActionButton.Glyph.SAVE)
	_save.set_attention(not is_saved())
	if _none_tile != null:
		_none_tile.set_pressed_no_signal(current.is_empty())
	_size.set_value((int(current.get("scale_pct", 100)) - 100) / SCALE_STEP, false)
	_turn.set_value(int(current.get("yaw_deg", 0)) / YAW_STEP, false)
	# Skinned parts (ears, glasses, scarf, shoes, tails) fit Kato's shape, so
	# only socket parts (hats) can be resized and turned.
	var fitted: bool = catalog.slot_info(slot).get("attach", "socket") == "skinned"
	_size.visible = slot != "body" and not fitted
	_turn.visible = slot != "body" and not fitted
	var can_fit := _size.visible
	_panel.visible = _adjust_open and can_fit
	_view.visible = _adjust_open
	_adjust.disabled = false
	var tinted := _colour_target()
	for sw in _swatches:
		sw.disabled = current.is_empty()
		sw.modulate.a = 0.35 if sw.disabled else 1.0
		sw.accessibility_description = "Selected" if String(sw.get_meta(&"colour")).to_upper() == String(tinted.get("colour", "")).to_upper() else ""
	for t in _tiles:
		t.set_pressed_no_signal(t.part_id == current.get("part_id", ""))
	_stage_area.accessibility_description = A11y.describe_character(character(), catalog)
	_relayout.call_deferred()


## The first tile of every carousel: a crossed circle that takes the part off.
class NoneTile extends Button:
	func _init() -> void:
		toggle_mode = true
		custom_minimum_size = Vector2.ONE * maxf(64.0, float(BrandSettings.min_touch()))
		focus_mode = Control.FOCUS_ALL
		var base := KuiTheme.box(Tokens.COLOR_BRAND_INK, Tokens.RADIUS_MEDIUM, Tokens.COLOR_THEME_DARK_TEXT_SECONDARY, 2)
		var on := KuiTheme.box(Tokens.COLOR_BRAND_INK, Tokens.RADIUS_MEDIUM, BrandSettings.mode_colour(), 3)
		for st: StringName in [&"normal", &"hover", &"disabled"]:
			add_theme_stylebox_override(st, base)
		for st: StringName in [&"pressed", &"hover_pressed"]:
			add_theme_stylebox_override(st, on)
		add_theme_stylebox_override(&"focus", KuiTheme.focus_ring())

	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) * 0.24
		var col := Tokens.COLOR_BRAND_PAPER
		draw_arc(c, r, 0.0, TAU, 32, col, 2.5, true)
		draw_line(c + Vector2(-r, r) * 0.7, c + Vector2(r, -r) * 0.7, col, 2.5, true)
