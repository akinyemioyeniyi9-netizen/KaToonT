class_name CreativeHub
extends Control
## Creative Hub V2 (Sponsor-led direction, proposal V0.4 section 3.1): the
## first screen after the unchanged launch screen. Top bar (My Kato, mode pill,
## settings), the 3D hero with Kato presenting, the six studio tiles, the recent
## creations strip and the bottom navigation with the central Play button.
## Built from KUI V2 components; the village diorama replaces the hero stage in
## a later package. Studios not built yet show "Coming soon" and stay disabled.

signal open(screen: StringName)
signal mode_picked(mode: int)
signal feedback(state: StringName)

const WORLD := "res://assets/hub/world.png"
const TILE_ART := "res://assets/hub/tiles/%s.png"
const MODES: Array = [["creator", &"sprout"], ["explorer", &"compass"], ["director", &"clapper"]]

var stage: StudioStage
var mode_pill: KuiNavGroup
var tiles: Dictionary[StringName, Button] = {}
var nav: Dictionary[StringName, Button] = {}

var _bg: TextureRect
var _world: TextureRect
var _fade: TextureRect
var _hero: SubViewportContainer
var _top: Control
var _grid: GridContainer
var _recent: KuiGlass
var _bar: KuiGlass
var _play: Button


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	accessibility_name = Strings.t("app.name")  # the home screen names the app for screen readers
	_bg = TextureRect.new()
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.stretch_mode = TextureRect.STRETCH_SCALE
	var grad := Gradient.new()
	grad.set_color(0, Tokens.COLOR_STUDIO_CANVAS_TOP)
	grad.set_color(1, Tokens.COLOR_STUDIO_CANVAS_TOP.darkened(0.3))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	_bg.texture = tex
	add_child(_bg)
	_world = TextureRect.new()
	_world.texture = load(WORLD)
	_world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_world.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(_world)
	_fade = TextureRect.new()
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fade.stretch_mode = TextureRect.STRETCH_SCALE
	var fg := Gradient.new()
	fg.set_color(0, KuiTheme.fade(Tokens.COLOR_STUDIO_CANVAS_TOP, 0.0))
	fg.set_color(1, Tokens.COLOR_STUDIO_CANVAS_TOP)
	var ft := GradientTexture2D.new()
	ft.gradient = fg
	ft.fill_from = Vector2(0.5, 0.0)
	ft.fill_to = Vector2(0.5, 1.0)
	_fade.texture = ft
	add_child(_fade)
	_build_hero()
	_build_top()
	_build_tiles()
	_build_recent()
	_build_bar()


func _build_hero() -> void:
	_hero = SubViewportContainer.new()
	_hero.stretch = true
	_hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero.accessibility_name = Strings.t("hub.hero")
	_hero.accessibility_description = Strings.t("hub.hero.description")
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_hero.add_child(vp)
	stage = StudioStage.new()
	vp.add_child(stage)
	stage.ready.connect(stage.use_backdrop)
	add_child(_hero)


func _build_top() -> void:
	_top = Control.new()
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_top)
	var me := KuiRoundButton.make(&"person", Strings.t("hub.my_kato"), "hub.my_kato", 52.0)
	me.pressed.connect(func() -> void: open.emit(AppShell.CHARACTER))
	_top.add_child(me)
	nav[&"my_kato"] = me
	var items: Array = []
	for m: Array in MODES:
		items.append([m[0], Strings.t("mode." + String(m[0])), m[1]])
	mode_pill = KuiNavGroup.make(items, false, KuiNavItem.Layout.ICON)
	mode_pill.radius = 30.0
	mode_pill.accessibility_name = Strings.t("hub.mode_pill")
	for i in MODES.size():
		var it := mode_pill.item(StringName(MODES[i][0]))
		Kui.identify(it, Strings.t("mode." + String(MODES[i][0])), "shell.mode.%s" % MODES[i][0])
	mode_pill.picked.connect(func(id: StringName) -> void:
		mode_picked.emit(["creator", "explorer", "director"].find(String(id))))
	_top.add_child(mode_pill)
	var gear := KuiRoundButton.make(&"gear", Strings.t("home.settings"), "shell.settings", 52.0)
	gear.pressed.connect(func() -> void: open.emit(AppShell.SETTINGS))
	_top.add_child(gear)
	nav[&"settings"] = gear


func _tile(id: StringName, icon: StringName, colour: Color, target: StringName) -> Button:
	var b := Button.new()
	var spoken := Strings.t("hub.tile." + String(id))
	Kui.identify(b, spoken, "hub.tile.%s" % id, "" if target != &"" else Strings.t("hub.soon"))
	b.custom_minimum_size = Vector2(Tokens.TOUCH_CREATOR_PRIMARY, Tokens.TOUCH_CREATOR_PRIMARY)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var face := KuiTheme.box(colour.darkened(0.15), Tokens.RADIUS_PANEL, colour.lightened(0.35), 2)
	face.shadow_color = KuiTheme.fade(colour, 0.45)
	face.shadow_size = 14
	var down := face.duplicate() as StyleBoxFlat
	down.bg_color = colour.darkened(0.3)
	var off := face.duplicate() as StyleBoxFlat
	off.bg_color = colour.darkened(0.55)
	off.shadow_size = 0
	b.add_theme_stylebox_override(&"normal", face)
	b.add_theme_stylebox_override(&"hover", face)
	b.add_theme_stylebox_override(&"pressed", down)
	b.add_theme_stylebox_override(&"disabled", off)
	b.add_theme_stylebox_override(&"focus", KuiTheme.focus_ring())
	var art_path := TILE_ART % id
	if ResourceLoader.exists(art_path):
		# The art fills the tile and is masked to its rounded corners.
		var mask := Panel.new()
		mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		mask.add_theme_stylebox_override(&"panel", KuiTheme.box(colour, Tokens.RADIUS_PANEL - 3))
		mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mask.offset_left = 3
		mask.offset_top = 3
		mask.offset_right = -3
		mask.offset_bottom = -3
		var art := TextureRect.new()
		art.texture = load(art_path)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if target == &"":
			art.modulate = KuiTheme.fade(Tokens.COLOR_LOGO_PEARL, 0.55)
		mask.add_child(art)
		b.add_child(mask)
	else:
		var ic := KuiLineIcon.make(icon, 44.0, Tokens.COLOR_LOGO_PEARL)
		ic.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
		b.add_child(ic)
	if target == &"":
		b.disabled = true
		var soon := Label.new()
		soon.text = Strings.t("hub.soon")
		soon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		soon.add_theme_font_override(&"font", BrandFonts.display_semibold())
		soon.add_theme_font_size_override(&"font_size", Tokens.FONT_SIZE_CAPTION)
		soon.add_theme_color_override(&"font_color", Tokens.COLOR_THEME_DARK_TEXT_SECONDARY)
		soon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		soon.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		soon.offset_top = -26
		soon.offset_bottom = -6
		b.add_child(soon)
	else:
		b.pressed.connect(func() -> void:
			feedback.emit(&"pressed")
			open.emit(target))
	tiles[id] = b
	return b


func _build_tiles() -> void:
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override(&"h_separation", Tokens.SPACE_3)
	_grid.add_theme_constant_override(&"v_separation", Tokens.SPACE_3)
	add_child(_grid)
	_grid.add_child(_tile(&"characters", &"people", Tokens.COLOR_STUDIO_TILE_CHARACTERS, AppShell.CHARACTER))
	_grid.add_child(_tile(&"objects", &"blocks", Tokens.COLOR_STUDIO_TILE_OBJECTS, AppShell.OBJECTS))
	_grid.add_child(_tile(&"worlds", &"tree", Tokens.COLOR_STUDIO_TILE_WORLDS, &""))
	_grid.add_child(_tile(&"motion", &"run", Tokens.COLOR_STUDIO_TILE_MOTION, &""))
	_grid.add_child(_tile(&"voice", &"mic", Tokens.COLOR_STUDIO_TILE_VOICE, &""))
	_grid.add_child(_tile(&"movie", &"clapper", Tokens.COLOR_STUDIO_TILE_MOVIE, AppShell.STUDIO))
	Kui.identify(tiles[&"objects"], Strings.t("hub.tile.objects"), "shell.objects")


func _build_recent() -> void:
	_recent = KuiGlass.new()
	_recent.padding = Tokens.SPACE_2
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", Tokens.SPACE_2)
	_recent.add_child(row)
	var prev := KuiRoundButton.make(&"back", Strings.t("hub.recent.previous"), "hub.recent.previous", 44.0)
	prev.disabled = true
	prev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(prev)
	var empty := Label.new()
	empty.text = Strings.t("hub.recent.empty")
	empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	empty.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	empty.clip_text = true
	empty.add_theme_font_override(&"font", BrandFonts.body())
	empty.add_theme_font_size_override(&"font_size", Tokens.FONT_SIZE_CAPTION)
	empty.add_theme_color_override(&"font_color", Tokens.COLOR_THEME_DARK_TEXT_SECONDARY)
	row.add_child(empty)
	var next := KuiRoundButton.make(&"back", Strings.t("hub.recent.next"), "hub.recent.next", 44.0)
	next.disabled = true
	next.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	(next.get_child(0) as Control).rotation_degrees = 180.0
	(next.get_child(0) as Control).pivot_offset = Vector2(10, 10)
	row.add_child(next)
	add_child(_recent)


func _nav_button(id: StringName, icon: StringName, spoken: String, target: StringName, test_id := "") -> Button:
	var b := KuiRoundButton.make(icon, spoken, test_id if test_id != "" else "hub.nav.%s" % id, 52.0)
	if target == &"":
		b.disabled = true
		b.accessibility_description = Strings.t("hub.soon")
	elif target != AppShell.HOME:
		b.pressed.connect(func() -> void: open.emit(target))
	nav[id] = b
	return b


func _build_bar() -> void:
	_bar = KuiGlass.new()
	_bar.radius = 38.0
	_bar.padding = Tokens.SPACE_2
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_bar.add_child(row)
	var home := _nav_button(&"home", &"home", Strings.t("hub.nav.home"), AppShell.HOME)
	var ring := KuiTheme.box(KuiTheme.fade(Tokens.COLOR_LOGO_VIOLET, 0.35), Tokens.RADIUS_CAPSULE, Tokens.COLOR_LOGO_GOLD, 2)
	ring.shadow_color = KuiTheme.fade(Tokens.COLOR_LOGO_GOLD, 0.35)
	ring.shadow_size = 8
	home.add_theme_stylebox_override(&"normal", ring)
	home.add_theme_stylebox_override(&"hover", ring)
	home.accessibility_description = "Selected"
	var items: Array[Button] = [
		home,
		_nav_button(&"library", &"folder", Strings.t("hub.nav.library"), AppShell.SHAPES, "shell.shapes"),
		null,
		_nav_button(&"characters", &"people", Strings.t("hub.nav.characters"), AppShell.CHARACTER),
		_nav_button(&"favourites", &"star", Strings.t("hub.nav.favourites"), &""),
	]
	_play = KuiRoundButton.make(&"play", Strings.t("hub.nav.play"), "shell.play", 68.0)
	var glow := KuiTheme.box(Tokens.COLOR_LOGO_VIOLET, Tokens.RADIUS_CAPSULE, Tokens.COLOR_BRAND_LAVENDER, 3)
	glow.shadow_color = KuiTheme.fade(Tokens.COLOR_LOGO_VIOLET, 0.7)
	glow.shadow_size = 16
	_play.add_theme_stylebox_override(&"normal", glow)
	_play.add_theme_stylebox_override(&"hover", glow)
	_play.pressed.connect(func() -> void: open.emit(AppShell.STUDIO))
	nav[&"play"] = _play
	items[2] = _play
	for b in items:
		b.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
	add_child(_bar)


func _ready() -> void:
	resized.connect(_layout)
	_layout()


func select_mode(m: int) -> void:
	mode_pill.select(StringName(MODES[m][0]))


func _layout() -> void:
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return
	var tablet := w > 600.0
	var pad := float(Tokens.SPACE_4)
	var top_y := pad + (24.0 if not tablet else 0.0)
	var me := nav[&"my_kato"]
	me.position = Vector2(pad, top_y)
	me.size = me.custom_minimum_size
	var gear := nav[&"settings"]
	gear.position = Vector2(w - pad - 52.0, top_y)
	gear.size = gear.custom_minimum_size
	var pill_w := minf(240.0, w - 2.0 * (pad + 64.0))
	mode_pill.position = Vector2((w - pill_w) / 2.0, top_y - 4.0)
	mode_pill.size = Vector2(pill_w, 60.0)
	var bar_h := 84.0
	var bar_w := minf(w - 2.0 * pad, 720.0)
	_bar.position = Vector2((w - bar_w) / 2.0, h - pad - bar_h)
	_bar.size = Vector2(bar_w, bar_h)
	var recent_h := 72.0
	_recent.position = Vector2(_bar.position.x, _bar.position.y - Tokens.SPACE_3 - recent_h)
	_recent.size = Vector2(bar_w, recent_h)
	var grid_w := bar_w
	var tile := (grid_w - 2.0 * Tokens.SPACE_3) / 3.0
	var tile_h := minf(tile * (0.62 if tablet else 0.92), 190.0)
	var grid_h := tile_h * 2.0 + Tokens.SPACE_3
	_grid.position = Vector2(_bar.position.x, _recent.position.y - Tokens.SPACE_4 - grid_h)
	_grid.size = Vector2(grid_w, grid_h)
	for b: Button in tiles.values():
		b.custom_minimum_size = Vector2(0, tile_h)
	var hero_top := top_y + 56.0
	_hero.position = Vector2(0, hero_top)
	_hero.size = Vector2(w, maxf(_grid.position.y - hero_top + 30.0, 120.0))
	_world.position = Vector2.ZERO
	_world.size = Vector2(w, _grid.position.y + tile_h * 0.6)
	_fade.position = Vector2(0, _grid.position.y - tile_h * 0.5)
	_fade.size = Vector2(w, tile_h * 1.1)
	if stage.is_inside_tree():
		var was := BrandSettings.reduced_motion
		BrandSettings.reduced_motion = true
		# Kato presents from the front left, close up (head and shoulders), as in the hub image.
		stage.frame_to(1.45, 0.42 if tablet else 0.6, 0.0, _hero.size.y)
		if stage.camera != null:
			stage.camera.h_offset = 1.35 if tablet else 0.7
		BrandSettings.reduced_motion = was
