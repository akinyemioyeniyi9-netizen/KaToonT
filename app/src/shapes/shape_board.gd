class_name ShapeBoard
extends Control
## The board the shapes sit on: draws every ShapeItem bottom layer first,
## selects on tap, and moves a selected shape by dragging. Drag is a shortcut:
## the studio's steppers do the same without a gesture (KAT-F08, AC-F08.2).

signal selected(item_id: String)
signal moved(item_id: String, x: int, y: int)
signal tapped_empty(at_board: Vector2i)

var project: Project
var selected_id := ""
var _drag_id := ""
var _drag_offset := Vector2.ZERO
var _press_at := Vector2.INF
var _drag_pos := Vector2i.ZERO  ## live position while dragging; committed on release
var _dragging := false


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	accessibility_name = "Shape board"


func _board_rect() -> Rect2:
	var s := minf(size.x, size.y)
	return Rect2((size - Vector2.ONE * s) / 2.0, Vector2.ONE * s)


func to_px(x: int, y: int) -> Vector2:
	var r := _board_rect()
	return r.position + Vector2(x, y) / float(Validation.BOARD) * r.size.x


func to_board(px: Vector2) -> Vector2i:
	var r := _board_rect()
	var b := (px - r.position) / r.size.x * float(Validation.BOARD)
	return Vector2i(clampi(roundi(b.x), 0, Validation.BOARD), clampi(roundi(b.y), 0, Validation.BOARD))


func px_size(item: ShapeItem) -> float:
	return _board_rect().size.x * 0.25 * item.size_pct / 100.0


func item_at(px: Vector2) -> String:
	for i in range(project.shapes.size() - 1, -1, -1):
		var item := project.shapes[i]
		var local := (px - to_px(item.x, item.y)).rotated(-deg_to_rad(item.rotation_deg)) / px_size(item)
		var pts := ShapeGeometry.outline(item.shape_id)
		if ShapeGeometry.has_hole(item.shape_id):
			if local.length() <= 0.5:
				return item.id
		elif Geometry2D.is_point_in_polygon(local, pts):
			return item.id
	return ""


func _draw() -> void:
	var r := _board_rect()
	draw_rect(r, Tokens.COLOR_BRAND_INK_PANEL)
	draw_rect(r, Tokens.COLOR_THEME_DARK_TEXT_SECONDARY, false, 1.0)
	if project == null:
		return
	for item in project.shapes:
		var at := to_px(_drag_pos.x, _drag_pos.y) if _dragging and item.id == _drag_id else to_px(item.x, item.y)
		ShapeDraw.draw(self, item.shape_id, at, px_size(item), item.rotation_deg,
			PartCatalog.colour_of(item.fill), PartCatalog.colour_of(item.outline), item.alpha_pct / 100.0)
	for item in project.shapes:
		if item.id == selected_id:
			var c := to_px(_drag_pos.x, _drag_pos.y) if _dragging and item.id == _drag_id else to_px(item.x, item.y)
			var half := px_size(item) * 0.62
			draw_rect(Rect2(c - Vector2.ONE * half, Vector2.ONE * half * 2.0), BrandSettings.mode_colour(), false, 3.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_at = event.position
			var hit := item_at(event.position)
			if hit != "":
				selected.emit(hit)
				_drag_id = hit
				var item := _item(hit)
				_drag_offset = to_px(item.x, item.y) - event.position
		else:
			if _drag_id == "" and _press_at.distance_to(event.position) < 12.0:
				tapped_empty.emit(to_board(event.position))
			if _dragging:
				moved.emit(_drag_id, _drag_pos.x, _drag_pos.y)  # one undoable step per drag
			_dragging = false
			_drag_id = ""
			queue_redraw()
	elif event is InputEventMouseMotion and _drag_id != "" and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_drag_pos = to_board(event.position + _drag_offset)
		_dragging = true
		queue_redraw()


func _item(item_id: String) -> ShapeItem:
	for item in project.shapes:
		if item.id == item_id:
			return item
	return null
