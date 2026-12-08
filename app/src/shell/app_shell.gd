class_name AppShell
extends Control
## The app shell: Home (Creative Hub V2), Settings and the studios, with a back
## stack. One screen is visible at a time; moving to a screen puts focus on its
## first control so a screen reader reads it. The mode is picked on Home's mode
## pill. Device checks (the assembly proof, export proof and benchmark) are a
## testing screen opened from Settings, not part of the child's app.

signal screen_changed(screen: StringName)

const HOME := &"home"
const SETTINGS := &"settings"
const CHECKS := &"checks"
const CHARACTER := &"character"
const SHAPES := &"shapes"
const OBJECTS := &"objects"

var settings: UserSettings
var brand: BrandRuntime
var current: StringName = HOME
var proof: AssemblyProof
var character_studio: CharacterStudio
var shapes_studio: ShapesStudio
var object_studio: ObjectStudio
var hub: CreativeHub

var _screens: Dictionary = {}
var _history: Array[StringName] = []
var _settings_message: KuiInlineMessage
var _settings_box: VBoxContainer
var _hello_picker: KuiSegmented


func _init(p_settings: UserSettings = null) -> void:
	settings = p_settings if p_settings != null else UserSettings.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings.load_file()
	settings.apply()
	theme = KuiTheme.build(true)
	brand = BrandRuntime.new()
	add_child(brand)
	var bg := ColorRect.new()
	bg.color = Tokens.COLOR_BRAND_INK
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_screens[HOME] = _build_home()
	_screens[SETTINGS] = _build_settings()
	_screens[CHECKS] = _build_checks()
	_screens[CHARACTER] = _build_character_studio()
	_screens[SHAPES] = _build_shapes_studio()
	_screens[OBJECTS] = _build_object_studio()
	for s: Control in _screens.values():
		s.visible = false
		add_child(s)
	_show(HOME)


# --------------------------------------------------------------- navigation --

func go(screen: StringName) -> void:
	if screen == current:
		return
	_history.append(current)
	_show(screen)


func back() -> void:
	if _history.is_empty():
		return
	_show(_history.pop_back())


func _show(screen: StringName) -> void:
	current = screen
	for k: StringName in _screens:
		(_screens[k] as Control).visible = k == screen
	_refresh()
	var first := _first_focusable(_screens[screen])
	if first != null:
		first.call_deferred("grab_focus")
	screen_changed.emit(screen)


func _first_focusable(n: Node) -> Control:
	for c in n.find_children("*", "BaseButton", true, false):
		var b := c as BaseButton
		if b.is_visible_in_tree() and not b.disabled:
			return b
	return null


func _refresh() -> void:
	hub.select_mode(int(settings.mode))


# ------------------------------------------------------------------ screens --

func _page(title: String, with_back: bool) -> MarginContainer:
	var root := MarginContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		root.add_theme_constant_override(side, Tokens.SPACE_5)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", Tokens.SPACE_4)
	root.add_child(box)
	if with_back:
		var b := KuiButton.new()
		b.style = KuiButton.Style.SECONDARY
		b.text = Strings.t("nav.back")
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		Kui.identify(b, Strings.t("nav.back"), "shell.back")
		b.pressed.connect(back)
		box.add_child(b)
	if title != "":
		var l := Label.new()
		l.text = title
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override(&"font_size", Tokens.FONT_SIZE_TITLE)
		l.add_theme_color_override(&"font_color", Tokens.COLOR_BRAND_PAPER)
		if BrandFonts.display() != null:
			l.add_theme_font_override(&"font", BrandFonts.display())
		box.add_child(l)
	root.set_meta(&"box", box)
	return root


func _box_of(page: Control) -> VBoxContainer:
	return page.get_meta(&"box")


func _build_home() -> Control:
	hub = CreativeHub.new()
	hub.name = "CreativeHub"
	hub.open.connect(go)
	hub.mode_picked.connect(func(m: int) -> void: choose_mode(m as BrandSettings.Mode))
	hub.feedback.connect(func(_state: StringName) -> void:
		brand.sfx.play_ui(&"ui.tap")
		brand.haptics.play(&"haptic.tick", 0.3))
	return hub


func choose_mode(m: BrandSettings.Mode) -> void:
	settings.mode = m
	settings.apply()
	settings.save()
	_refresh()


func _build_settings() -> Control:
	var page := _page(Strings.t("settings.title"), true)
	_settings_box = _box_of(page)
	_toggle(Strings.t("settings.sound"), "shell.sound", settings.sound, func(on: bool) -> void:
		settings.sound = on
		_commit())
	_toggle(Strings.t("settings.haptics"), "shell.haptics", settings.haptics, func(on: bool) -> void:
		settings.haptics = on
		_commit())
	_toggle(Strings.t("settings.motion"), "shell.motion", settings.reduce_motion, func(on: bool) -> void:
		settings.reduce_motion = on
		_commit())
	var test := KuiButton.new()
	test.style = KuiButton.Style.SECONDARY
	test.text = Strings.t("settings.test_sound")
	Kui.identify(test, Strings.t("settings.test_sound"), "shell.test_sound", Strings.t("settings.test_sound.hint"))
	test.pressed.connect(func() -> void:
		brand.sfx.play_ui(&"ui.land")
		brand.haptics.play(&"haptic.land", 0.6))
	_settings_box.add_child(test)
	var hint := Label.new()
	hint.text = Strings.t("settings.test_sound.hint")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override(&"font_color", Tokens.COLOR_THEME_DARK_TEXT_SECONDARY)
	_settings_box.add_child(hint)
	_build_hello_picker()
	var checks := KuiButton.new()
	checks.style = KuiButton.Style.SECONDARY
	checks.text = Strings.t("settings.checks")
	Kui.identify(checks, Strings.t("settings.checks"), "shell.settings.checks", Strings.t("settings.checks.hint"))
	checks.pressed.connect(go.bind(CHECKS))
	_settings_box.add_child(checks)
	if A11y.apply_system_preferences():
		var note := Label.new()
		note.text = Strings.t("settings.motion.system")
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.add_theme_color_override(&"font_color", Tokens.COLOR_THEME_DARK_TEXT_SECONDARY)
		_settings_box.add_child(note)
	return page


## Kato's hello: three takes of his "hi!" to pick by ear. Choosing one plays
## it straight away and saves it; the button plays the chosen one again.
func _build_hello_picker() -> void:
	var title := Label.new()
	title.text = Strings.t("settings.hello")
	title.add_theme_color_override(&"font_color", Tokens.COLOR_BRAND_PAPER)
	_settings_box.add_child(title)
	_hello_picker = KuiSegmented.new()
	var names: Array[String] = [Strings.t("settings.hello.bright"), Strings.t("settings.hello.bouncy"), Strings.t("settings.hello.warm")]
	_hello_picker.setup(Strings.t("settings.hello"), names, "shell.hello_voice", settings.hello_voice)
	# A soft tick only: a selection chime would talk over Kato.
	_hello_picker.feedback.connect(func(_state: StringName) -> void: brand.haptics.play(&"haptic.tick", 0.3))
	_hello_picker.chosen.connect(func(index: int, _value: String) -> void: choose_hello_voice(index))
	_settings_box.add_child(_hello_picker)
	var play := KuiButton.new()
	play.style = KuiButton.Style.SECONDARY
	play.text = Strings.t("settings.hello.play")
	Kui.identify(play, Strings.t("settings.hello.play"), "shell.hello_play", Strings.t("settings.hello.hint"))
	play.pressed.connect(play_hello)
	_settings_box.add_child(play)


func choose_hello_voice(index: int) -> void:
	settings.hello_voice = clampi(index, 0, Sfx.HELLO_VOICES.size() - 1)
	_commit()
	play_hello()


## Plays the chosen greeting. False when sound is off (the toggle says so).
func play_hello() -> bool:
	return brand.sfx.play_ui(Sfx.hello_id())


func _toggle(label: String, test_id: String, on: bool, handler: Callable) -> KuiToggle:
	var t := KuiToggle.new()
	t.label = label
	Kui.identify(t, label, test_id)
	t.feedback.connect(func(state: StringName) -> void: brand.play_state(state))
	t.changed.connect(handler)
	_settings_box.add_child(t)
	t.set_on(on)
	return t


## Applies and saves; shows "Saved." or a problem with a retry (never silent).
func _commit() -> void:
	settings.apply()
	var err := settings.save()
	if _settings_message != null:
		_settings_message.queue_free()
	_settings_message = KuiInlineMessage.new()
	if err == "":
		_settings_message.setup(KuiInlineMessage.Kind.SUCCESS, Strings.t("settings.saved"), "shell.settings.saved")
	else:
		_settings_message.setup(KuiInlineMessage.Kind.ERROR, Strings.t("settings.save_failed"), "shell.settings.error", Strings.t("settings.retry"))
		_settings_message.retry.connect(_commit)
	_settings_box.add_child(_settings_message)


## Testing screen: the assembly proof with the device checks panel (export
## proof, benchmark) for checking a phone. Opened from Settings only.
func _build_checks() -> Control:
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	proof = AssemblyProof.new()
	proof.name = "AssemblyProof"
	holder.add_child(proof)
	var back_button := KuiButton.new()
	back_button.style = KuiButton.Style.SECONDARY
	back_button.text = Strings.t("nav.back")
	Kui.identify(back_button, Strings.t("nav.back"), "shell.checks.back")
	back_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	back_button.offset_left = Tokens.SPACE_4
	back_button.offset_top = Tokens.SPACE_4
	back_button.pressed.connect(back)
	holder.add_child(back_button)
	var checks := KuiButton.new()
	checks.style = KuiButton.Style.SECONDARY
	checks.text = Strings.t("nav.checks")
	Kui.identify(checks, "Device checks", "shell.checks.open")
	checks.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	checks.offset_left = -96
	checks.offset_top = Tokens.SPACE_4
	checks.offset_right = -Tokens.SPACE_4
	checks.pressed.connect(func() -> void:
		var panel := DeviceChecks.new()
		panel.proof = proof
		panel.closed.connect(panel.queue_free)
		holder.add_child(panel))
	holder.add_child(checks)
	return holder


func _build_character_studio() -> Control:
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	character_studio = CharacterStudio.new()
	character_studio.name = "CharacterStudio"
	holder.add_child(character_studio)
	var back_button := KuiButton.new()
	back_button.style = KuiButton.Style.SECONDARY
	back_button.text = Strings.t("nav.back")
	Kui.identify(back_button, Strings.t("nav.back"), "shell.character.back")
	back_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	back_button.offset_left = Tokens.SPACE_4
	back_button.offset_top = Tokens.SPACE_4
	back_button.pressed.connect(back)
	holder.add_child(back_button)
	return holder


func _build_shapes_studio() -> Control:
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shapes_studio = ShapesStudio.new()
	shapes_studio.name = "ShapesStudio"
	holder.add_child(shapes_studio)
	var back_button := KuiButton.new()
	back_button.style = KuiButton.Style.SECONDARY
	back_button.text = Strings.t("nav.back")
	Kui.identify(back_button, Strings.t("nav.back"), "shell.shapes.back")
	back_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	back_button.offset_left = Tokens.SPACE_4
	back_button.offset_top = Tokens.SPACE_4
	back_button.pressed.connect(back)
	holder.add_child(back_button)
	return holder


func _build_object_studio() -> Control:
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	object_studio = ObjectStudio.new()
	object_studio.name = "ObjectStudio"
	holder.add_child(object_studio)
	var back_button := KuiButton.new()
	back_button.style = KuiButton.Style.SECONDARY
	back_button.text = Strings.t("nav.back")
	Kui.identify(back_button, Strings.t("nav.back"), "shell.objects.back")
	back_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	back_button.offset_left = Tokens.SPACE_4
	back_button.offset_top = Tokens.SPACE_4
	back_button.pressed.connect(back)
	holder.add_child(back_button)
	return holder
