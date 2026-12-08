class_name AssemblyProof
extends Control
## PR-05 proof screen: dress Kato by dragging hats onto his head (or tap a hat,
## then tap Kato or "Put on"), recolour him, undo and redo. Every change goes
## through the CommandBus on the domain Project; the stage is a projection
## (ADR-004). Feedback follows the KAT-004 recipes: a valid drop is fx.land
## (hat squash, 12 dust puffs, Kato's land clip, ui.land from Kato's position,
## haptic.land); an invalid drop is fx.nope with a reason in words.
## Replaced by Character Studio in PR-12.

signal feedback(kind: StringName)

const CHARACTER_ID := "kato"
const TRAY_SLOT := "hat"
## Kato's "hi!" starts as the anticipation squat ends and the arm lifts (the
## quiet twin has no squat, so it starts sooner).
const HELLO_VOICE_DELAY := 0.12
const HELLO_VOICE_DELAY_QUIET := 0.06

var catalog: PartCatalog
var project: Project
var bus: CommandBus
var stage: StudioStage
var stage_area: StageDropArea
var sfx: Sfx
var haptics: Haptics
var selected_part := ""
var last_feedback: StringName = &""

var _tiles: Array[PartTile] = []
var _put_on: KuiButton
var _undo: KuiButton
var _redo: KuiButton
var _message: Label
var _viewport: SubViewport
var _swatches: Array[Button] = []
var _hello: KuiButton
var _bubble: HelloBubble
var _hello_serial := 0
## The greeting sound last started, for tests ("" when muted).
var last_voice: StringName = &""


func _init(p_catalog: PartCatalog = null) -> void:
	catalog = p_catalog if p_catalog != null else PartCatalog.load_default()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = KuiTheme.build(true)
	A11y.apply_system_preferences()
	sfx = Sfx.new()
	add_child(sfx)
	haptics = Haptics.new()
	add_child(haptics)
	project = Project.new("proof", "Kato proof")
	var kato := Character.new(CHARACTER_ID, "Kato")
	var body_spec: Dictionary = catalog.part("body", "kato_bean")
	kato.parts.append({"slot": "body", "part_id": "kato_bean", "colour": body_spec.get("default_colour", "#" + Tokens.COLOR_BRAND_CORAL.to_html(false))})
	project.characters[CHARACTER_ID] = kato  # starting state, not an undoable step
	bus = CommandBus.new(project)
	_build_ui()
	bus.changed.connect(_on_project_changed)
	_on_project_changed(project)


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

	stage_area = StageDropArea.new()
	stage_area.name = "Stage"
	stage_area.stretch = true
	stage_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_area.size_flags_stretch_ratio = 1.15
	stage_area.accessibility_name = "Kato's stage"
	stage_area.accessibility_description = "Kato stands on the stage."
	column.add_child(stage_area)
	_viewport = SubViewport.new()
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.own_world_3d = true  # each stage is its own 3D world: screens built side by side must not show each other's Kato or objects
	_viewport.audio_listener_enable_3d = true
	stage_area.add_child(_viewport)
	stage = StudioStage.new(KatoView.new(catalog))
	_viewport.add_child(stage)
	stage_area.part_dropped.connect(func(data: Dictionary, at: Vector2) -> void: drop_part(data, at))
	stage_area.tapped.connect(_on_stage_tapped)
	stage_area.pointer_moved.connect(_on_pointer)

	_bubble = HelloBubble.new()
	_bubble.name = "HelloBubble"
	add_child(_bubble)

	var card := KuiCard.new()
	card.title = "Dress up Kato"
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 1.0
	column.add_child(card)
	_build_card(card)


func _build_card(card: KuiCard) -> void:
	# KuiCard builds its content box in _ready, which has run by now.
	var pad := MarginContainer.new()
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		pad.add_theme_constant_override(side, Tokens.SPACE_4)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# On a short screen the card scrolls, so every option stays reachable (also
	# for a screen-reader swipe, which scrolls it into view).
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.content.add_child(scroll)
	scroll.add_child(pad)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", Tokens.SPACE_3)
	pad.add_child(box)

	var tray := HFlowContainer.new()
	tray.add_theme_constant_override(&"h_separation", Tokens.TOUCH_GAP)
	tray.add_theme_constant_override(&"v_separation", Tokens.TOUCH_GAP)
	tray.alignment = FlowContainer.ALIGNMENT_CENTER
	box.add_child(tray)
	for part_id in catalog.parts_in(TRAY_SLOT):
		var spec := catalog.part(TRAY_SLOT, part_id)
		var tile := PartTile.new()
		tile.setup(TRAY_SLOT, part_id, "%s hat" % spec.get("name", part_id), load(spec["thumbnail"]))
		tile.accessibility_description = "Select, then press Put on. Or drag it onto Kato."
		tile.pressed.connect(_on_tile_pressed.bind(tile))
		tile.picked_up.connect(func(_id: String) -> void: sfx.play_ui(&"ui.pickup"))
		tray.add_child(tile)
		_tiles.append(tile)

	var swatches := HFlowContainer.new()
	swatches.add_theme_constant_override(&"h_separation", Tokens.TOUCH_GAP)
	swatches.add_theme_constant_override(&"v_separation", Tokens.TOUCH_GAP)
	swatches.alignment = FlowContainer.ALIGNMENT_CENTER
	box.add_child(swatches)
	for hex in catalog.colours:
		var sw := Button.new()
		sw.custom_minimum_size = Vector2.ONE * BrandSettings.min_touch()
		var spoken := A11y.colour_name(hex)
		sw.accessibility_name = "Kato's colour: %s" % spoken
		sw.tooltip_text = spoken
		sw.set_meta(&"colour", hex)
		_swatches.append(sw)
		var style := KuiTheme.box(PartCatalog.colour_of(hex), Tokens.RADIUS_CAPSULE, Tokens.COLOR_BRAND_PAPER, 2)
		for st: StringName in [&"normal", &"hover", &"pressed"]:
			sw.add_theme_stylebox_override(st, style)
		sw.add_theme_stylebox_override(&"focus", KuiTheme.focus_ring())
		sw.pressed.connect(set_body_colour.bind(hex))
		swatches.add_child(sw)

	var actions := HFlowContainer.new()
	actions.add_theme_constant_override(&"h_separation", Tokens.TOUCH_GAP)
	actions.add_theme_constant_override(&"v_separation", Tokens.TOUCH_GAP)
	actions.alignment = FlowContainer.ALIGNMENT_CENTER
	box.add_child(actions)
	_undo = _button("Undo", KuiButton.Style.SECONDARY, undo)
	_redo = _button("Redo", KuiButton.Style.SECONDARY, redo)
	var off := _button("No hat", KuiButton.Style.SECONDARY, take_off)
	# Tap alternative for touching Kato on the stage, and a switch-access target.
	_hello = _button("Say hello", KuiButton.Style.SECONDARY, say_hello)
	_hello.glow = true
	_hello.press_scale = 0.95  # subtle: the glow carries the press
	_put_on = _button("Put on", KuiButton.Style.PRIMARY, func() -> void: put_on(selected_part))
	for b in [_undo, _redo, off, _hello, _put_on]:
		actions.add_child(b)

	_message = Label.new()
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.add_theme_color_override(&"font_color", Tokens.COLOR_THEME_DARK_TEXT_SECONDARY)
	_message.add_theme_font_size_override(&"font_size", Tokens.FONT_SIZE_LABEL)
	_message.text = "Drag a hat onto Kato, or tap a hat then tap Kato."
	# Status line: a screen reader announces each new message without moving focus.
	_message.accessibility_live = AccessibilityServer.LIVE_POLITE
	box.add_child(_message)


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

## A part dropped at `at` (stage coordinates). Valid only on Kato.
func drop_part(data: Dictionary, at: Vector2) -> bool:
	if data.get("slot") != TRAY_SLOT:
		return _nope("That part does not go there.")
	if not is_on_kato(at):
		return _nope("Drop it on Kato's head.")
	return put_on(String(data.get("part_id", "")))


func is_on_kato(at: Vector2) -> bool:
	return stage.kato_screen_rect().grow(24.0).has_point(at)


func put_on(part_id: String) -> bool:
	if part_id == "":
		return _nope("Pick a hat first.")
	var spec := catalog.part(TRAY_SLOT, part_id)
	var part := {"slot": TRAY_SLOT, "part_id": part_id, "colour": spec.get("default_colour", "#" + Tokens.COLOR_BRAND_WHITE.to_html(false))}
	var err := bus.execute(Commands.SetPart.new(CHARACTER_ID, part, catalog))
	if err != "":
		return _nope("That hat is not available.")
	_select("")
	_land("Kato is wearing the %s hat." % String(spec.get("name", part_id)).to_lower())
	return true


func take_off() -> bool:
	var err := bus.execute(Commands.RemovePart.new(CHARACTER_ID, TRAY_SLOT, catalog))
	if err != "":
		return _nope("Kato has no hat on.")
	_message.text = "Hat off."
	return true


func set_body_colour(hex: String) -> bool:
	var part := {"slot": "body", "part_id": "kato_bean", "colour": hex}
	if bus.execute(Commands.SetPart.new(CHARACTER_ID, part, catalog)) != "":
		return _nope("That colour is not available.")
	sfx.play_ui(&"ui.tap")
	haptics.play(&"haptic.tick", 0.3)
	_message.text = "New colour."
	return true


func undo() -> void:
	if bus.undo():
		sfx.play_ui(&"ui.undo")
		_message.text = "Undone."


func redo() -> void:
	if bus.redo():
		sfx.play_ui(&"ui.undo")
		_message.text = "Redone."


## Tap on Kato: put on the selected hat, or he giggles (kato.react).
func tap_kato() -> void:
	if selected_part != "":
		put_on(selected_part)
		return
	giggle()


## Poked: Kato hops and giggles (kato.react).
func giggle() -> void:
	_message.text = "Kato giggles."
	stage.kato.react()
	sfx.play_at(&"kato.giggle", stage.kato.voice)
	haptics.play(&"haptic.land", 0.5)
	last_feedback = &"react"
	feedback.emit(&"react")


## Say hello: Kato waves at you (kato.wave, quiet twin under reduced motion),
## looks at you and blinks, says "hi!" in the voice picked in Settings with a
## soft sparkle, and a "Hi!" bubble pops above his head. The status line
## announces "Kato says hi!" to a screen reader.
func say_hello() -> void:
	var kato := stage.kato
	kato.wave(stage.camera.global_position)
	_message.text = HelloBubble.SPOKEN
	last_feedback = &"hello"
	feedback.emit(&"hello")
	_hello_serial += 1
	var serial := _hello_serial
	var delay := HELLO_VOICE_DELAY_QUIET if BrandSettings.reduced_motion else HELLO_VOICE_DELAY
	await get_tree().create_timer(delay).timeout
	if serial != _hello_serial or not is_inside_tree():
		return  # pressed again: the newer hello speaks
	var id := Sfx.hello_id()
	last_voice = id if sfx.play_at(id, kato.voice) else &""
	haptics.play(&"haptic.tick", 0.35)
	_bubble.show_hi(_bubble_anchor())


## Just above Kato's head, in this screen's coordinates.
func _bubble_anchor() -> Vector2:
	var kato := stage.kato
	# Above his head (or his hat), a little to his left, away from the waving arm.
	var top := kato.hat_socket_position().y + (0.6 if kato.hat_id != "" else 0.22)
	var head := Vector3(kato.global_position.x + 0.3, top, kato.global_position.z)
	var on_stage := stage.to_screen(head)
	var vp_size := Vector2(_viewport.size)
	var area := stage_area.get_global_rect()
	var scale_to_area := area.size / vp_size if vp_size.x > 0 and vp_size.y > 0 else Vector2.ONE
	return area.position + on_stage * scale_to_area - get_global_rect().position


func _select(part_id: String) -> void:
	selected_part = part_id
	for t in _tiles:
		t.set_pressed_no_signal(t.part_id == part_id)
	_put_on.disabled = part_id == ""


func _on_tile_pressed(tile: PartTile) -> void:
	if selected_part == tile.part_id:
		_select("")
		return
	_select(tile.part_id)
	var spec: Dictionary = Tokens.STATES[&"selected"]
	sfx.play_ui(spec["sound"])
	haptics.play(spec["haptic"], 0.4)
	_message.text = "Now tap Kato, or tap Put on."


func _on_stage_tapped(at: Vector2) -> void:
	# With a hat selected any tap on the stage puts it on: a small child's finger
	# is not precise, and a missed tap must never look like a broken button.
	if selected_part != "" or is_on_kato(at):
		tap_kato()


func _on_pointer(at: Vector2) -> void:
	var face := stage.kato.face
	if face == null:
		return
	face.look_target = stage.camera.project_position(at, 6.0)
	face.has_target = true


func _land(text: String) -> void:
	var kato := stage.kato
	kato.squash_hat()
	FxLand.spawn(stage, Vector3(0, kato.hat_socket_position().y - 0.02, 0), 0.45)
	kato.land()
	sfx.play_at(&"ui.land", kato.voice)
	haptics.play(&"haptic.land", 0.7)
	_message.text = text
	last_feedback = &"land"
	feedback.emit(&"land")


func _nope(text: String) -> bool:
	sfx.play_ui(&"ui.nope")
	haptics.play(&"haptic.nope", 0.5)
	_message.text = text
	Motion.wobble(_message)  # fx.nope; quiet twin fades back
	last_feedback = &"nope"
	feedback.emit(&"nope")
	return false


func _on_project_changed(p: Project) -> void:
	stage.kato.apply_character(p.characters[CHARACTER_ID])
	_undo.disabled = not bus.can_undo()
	_redo.disabled = not bus.can_redo()
	_put_on.disabled = selected_part == ""
	_refresh_a11y(p.characters[CHARACTER_ID])


## Keeps what a screen reader says in step with the 3D stage.
func _refresh_a11y(c: Character) -> void:
	stage_area.accessibility_description = A11y.describe_character(c, catalog)
	var body := ""
	for part in c.parts:
		if part["slot"] == "body":
			body = String(part["colour"]).to_upper()
	for sw in _swatches:
		sw.accessibility_description = "Selected" if String(sw.get_meta(&"colour")).to_upper() == body else ""


func character() -> Character:
	return project.characters[CHARACTER_ID]
