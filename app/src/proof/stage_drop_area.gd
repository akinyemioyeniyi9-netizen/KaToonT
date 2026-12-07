class_name StageDropArea
extends SubViewportContainer
## The 3D stage as a drop target and tap surface. Drops and taps are passed to
## the AssemblyProof controller; pointer movement feeds Kato's eyes.

signal part_dropped(data: Dictionary, at: Vector2)
signal tapped(at: Vector2)
signal pointer_moved(at: Vector2)
signal dragged(dx: float)  ## pointer moved sideways with the button down (orbit)

var _press_at := Vector2.INF


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	return typeof(data) == TYPE_DICTIONARY and data.get("kind") == "part"


func _drop_data(at: Vector2, data: Variant) -> void:
	part_dropped.emit(data, at)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		pointer_moved.emit(event.position)
		if _press_at != Vector2.INF and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			dragged.emit(event.relative.x)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_at = event.position
		elif _press_at != Vector2.INF and _press_at.distance_to(event.position) < 24.0:
			tapped.emit(event.position)
			_press_at = Vector2.INF
