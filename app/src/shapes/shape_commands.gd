class_name ShapeCommands
extends RefCounted
## Commands for the shape board (KAT-F02, AC-F02.2). Every edit is undoable and
## validated before it touches the project (KAT-R04).


static func _find(project: Project, item_id: String) -> int:
	for i in project.shapes.size():
		if project.shapes[i].id == item_id:
			return i
	return -1


class Place extends Command:
	var _item: ShapeItem
	var _catalog: ShapeCatalog

	func _init(item: ShapeItem, catalog: ShapeCatalog) -> void:
		label = "Place shape"
		_item = item
		_catalog = catalog

	func apply(project: Project) -> String:
		if not _catalog.has_shape(_item.shape_id):
			return "unknown shape " + _item.shape_id
		var err := _item.validate()
		if err != "":
			return err
		if ShapeCommands._find(project, _item.id) != -1:
			return "shape already placed"
		if project.shapes.size() >= Validation.MAX_SHAPES:
			return "too many shapes"
		project.shapes.append(_item.duplicate_deep())
		return ""

	func undo(project: Project) -> void:
		project.shapes.remove_at(ShapeCommands._find(project, _item.id))


class Remove extends Command:
	var _id: String
	var _removed: ShapeItem
	var _index := -1

	func _init(item_id: String) -> void:
		label = "Remove shape"
		_id = item_id

	func apply(project: Project) -> String:
		_index = ShapeCommands._find(project, _id)
		if _index == -1:
			return "shape not found"
		_removed = project.shapes[_index]
		project.shapes.remove_at(_index)
		return ""

	func undo(project: Project) -> void:
		project.shapes.insert(_index, _removed)


## Replaces numbers and colours of one shape at once; `changes` holds only the
## fields to change (fill, outline, alpha_pct, rotation_deg, size_pct, x, y).
class Edit extends Command:
	const FIELDS := ["fill", "outline", "alpha_pct", "rotation_deg", "size_pct", "x", "y"]
	var _id: String
	var _changes: Dictionary
	var _before: Dictionary = {}

	func _init(item_id: String, changes: Dictionary, p_label := "Edit shape") -> void:
		label = p_label
		_id = item_id
		_changes = changes

	func apply(project: Project) -> String:
		var i := ShapeCommands._find(project, _id)
		if i == -1:
			return "shape not found"
		var item: ShapeItem = project.shapes[i]
		var trial := item.duplicate_deep()
		for key: String in _changes:
			if not FIELDS.has(key):
				return "unknown shape field " + key
			trial.set(key, _changes[key])
		var err := trial.validate()
		if err != "":
			return err
		_before = {}
		for key: String in _changes:
			_before[key] = item.get(key)
			item.set(key, _changes[key])
		return ""

	func undo(project: Project) -> void:
		var item: ShapeItem = project.shapes[ShapeCommands._find(project, _id)]
		for key: String in _before:
			item.set(key, _before[key])


## Moves a shape one layer up (towards the front) or down.
class Layer extends Command:
	var _id: String
	var _delta: int
	var _from := -1

	func _init(item_id: String, delta: int) -> void:
		label = "Change layer"
		_id = item_id
		_delta = delta

	func apply(project: Project) -> String:
		_from = ShapeCommands._find(project, _id)
		if _from == -1:
			return "shape not found"
		var to := _from + _delta
		if to < 0 or to >= project.shapes.size():
			return "shape is already at the " + ("front" if _delta > 0 else "back")
		var item: ShapeItem = project.shapes[_from]
		project.shapes.remove_at(_from)
		project.shapes.insert(to, item)
		return ""

	func undo(project: Project) -> void:
		var now := ShapeCommands._find(project, _id)
		var item: ShapeItem = project.shapes[now]
		project.shapes.remove_at(now)
		project.shapes.insert(_from, item)


## Puts the listed shapes in one group (or ungroups them with group_id "").
class Group extends Command:
	var _ids: PackedStringArray
	var _group: String
	var _before := {}

	func _init(item_ids: PackedStringArray, group_id: String) -> void:
		label = "Group shapes" if group_id != "" else "Ungroup shapes"
		_ids = item_ids
		_group = group_id

	func apply(project: Project) -> String:
		if _group != "" and not Validation.is_valid_id(_group):
			return "group id is invalid"
		if _group != "" and _ids.size() < 2:
			return "a group needs at least two shapes"
		_before = {}
		for id in _ids:
			if ShapeCommands._find(project, id) == -1:
				return "shape not found"
		for id in _ids:
			var item: ShapeItem = project.shapes[ShapeCommands._find(project, id)]
			_before[id] = item.group
			item.group = _group
		return ""

	func undo(project: Project) -> void:
		for id: String in _before:
			project.shapes[ShapeCommands._find(project, id)].group = _before[id]
