class_name StudioSheet
extends Control
## A bottom sheet with a grabber and three snap points (peek, half, full).
## Drag the grabber or the header to resize it with velocity, or press the
## grabber to step through the sizes (the accessible way). Under Reduce Motion
## it jumps instead of gliding. The sheet never covers the `bottom_inset`
## strip, where the fixed action bar lives.

signal snapped(index: int)
signal height_changed(height: float)

const NAMES: Array[String] = ["small", "medium", "large"]
const GRAB_HEIGHT := 36.0
const MARGIN := 16.0

var snaps: Array[float] = [200.0, 320.0, 420.0]
var snap_index := 0
var height := 200.0
var bottom_inset := 0.0:
	set(value):
		bottom_inset = value
		_layout()
var content: VBoxContainer  ## put the sheet's controls here

var _panel: Panel
var _grab: Button
var _scroll: ScrollContainer
var _tween: Tween
var _dragging := false
var _drag_y0 := 0.0
var _drag_h0 := 0.0
var _last_y := 0.0
var _last_t := 0.0
var _velocity := 0.0
var _moved := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	_panel = Panel.new()
	var sb := KuiTheme.box(Tokens.COLOR_BRAND_INK_PANEL, Tokens.RADIUS_PANEL, Tokens.COLOR_BRAND_INK_PANEL.lightened(0.12), 1)
	sb.corner_radius_bottom_left = 0
	sb.corner_radius_bottom_right = 0
	sb.shadow_color = Tokens.COLOR_BRAND_INK
	sb.shadow_color.a = 0.6
	sb.shadow_size = 12
	_panel.add_theme_stylebox_override(&"panel", sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.clip_contents = true
	add_child(_panel)
	_grab = Button.new()
	_grab.flat = true
	_grab.focus_mode = Control.FOCUS_ALL
	Kui.identify(_grab, "Panel size", "studio.sheet.grab")
	_grab.pressed.connect(_on_grab_pressed)
	_grab.gui_input.connect(_on_grab_input)
	_grab.add_theme_stylebox_override(&"focus", KuiTheme.focus_ring())
	_grab.draw.connect(_draw_pill)
	_panel.add_child(_grab)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.follow_focus = true
	_panel.add_child(_scroll)
	var pad := MarginContainer.new()
	for side: StringName in [&"margin_left", &"margin_right", &"margin_bottom"]:
		pad.add_theme_constant_override(side, int(MARGIN))
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(pad)
	content = VBoxContainer.new()
	content.add_theme_constant_override(&"separation", Tokens.SPACE_3)
	pad.add_child(content)
	resized.connect(_layout)
	_update_description()
	_layout()


func _draw_pill() -> void:
	var colour := Tokens.COLOR_THEME_DARK_TEXT_SECONDARY
	var pill := Rect2(Vector2((_grab.size.x - 44.0) / 2.0, (_grab.size.y - 5.0) / 2.0), Vector2(44.0, 5.0))
	_grab.draw_rect(pill, colour)


## Sets the three snap heights (small to large). Keeps the current snap.
func set_snaps(heights: Array[float]) -> void:
	snaps = heights
	if _tween != null:
		_tween.kill()
	height = snaps[snap_index]
	_layout()
	height_changed.emit(height)


func snap_to(index: int, animate := true) -> void:
	snap_index = clampi(index, 0, snaps.size() - 1)
	_update_description()
	if _tween != null:
		_tween.kill()
	if not animate or BrandSettings.reduced_motion or not is_inside_tree():
		_set_height(snaps[snap_index])
	else:
		_tween = create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		_tween.tween_method(_set_height, height, snaps[snap_index], 0.38)
	snapped.emit(snap_index)


func top_y() -> float:
	return size.y - bottom_inset - height


func _set_height(h: float) -> void:
	height = h
	_layout()
	height_changed.emit(height)


func _layout() -> void:
	if _panel == null:
		return
	var h := minf(height, maxf(0.0, size.y - bottom_inset))
	_panel.position = Vector2(0, size.y - bottom_inset - h)
	_panel.size = Vector2(size.x, h)
	_grab.position = Vector2.ZERO
	_grab.size = Vector2(size.x, GRAB_HEIGHT)
	_scroll.position = Vector2(0, GRAB_HEIGHT)
	_scroll.size = Vector2(size.x, maxf(0.0, h - GRAB_HEIGHT))


func _update_description() -> void:
	if _grab == null:
		return
	_grab.accessibility_description = "The panel is %s. Press to make it %s." % [NAMES[snap_index], NAMES[(snap_index + 1) % snaps.size()]]


func _on_grab_pressed() -> void:
	if _moved > 8.0:
		return  # that was a drag, not a press
	snap_to((snap_index + 1) % snaps.size())


func _on_grab_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_moved = 0.0
			_drag_y0 = event.global_position.y
			_drag_h0 = height
			_last_y = _drag_y0
			_last_t = Time.get_ticks_msec() / 1000.0
			_velocity = 0.0
			if _tween != null:
				_tween.kill()
		elif _dragging:
			_dragging = false
			if _moved > 8.0:
				_release()
	elif event is InputEventMouseMotion and _dragging:
		var y: float = event.global_position.y
		_moved = maxf(_moved, absf(y - _drag_y0))
		var now := Time.get_ticks_msec() / 1000.0
		if now > _last_t:
			_velocity = lerpf(_velocity, (y - _last_y) / (now - _last_t), 0.5)
		_last_y = y
		_last_t = now
		if _moved > 8.0:
			_set_height(clampf(_drag_h0 - (y - _drag_y0), snaps[0] * 0.85, snaps[snaps.size() - 1]))


## Lands on the snap nearest to where the sheet would coast to.
func _release() -> void:
	var target := height - _velocity * 0.12
	var best := 0
	for i in snaps.size():
		if absf(snaps[i] - target) < absf(snaps[best] - target):
			best = i
	snap_to(best)
