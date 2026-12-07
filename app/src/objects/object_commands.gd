class_name ObjectCommands
extends RefCounted
## Undoable commands for the Object Studio (KAT-F03, AC-F03.1 to AC-F03.4).
## Each validates before it touches the project and returns a reason on refusal.


static func _obj(project: Project, id: String) -> ObjectDef:
	return project.objects.get(id)


class Create extends Command:
	var _obj: ObjectDef

	func _init(obj: ObjectDef) -> void:
		label = "New object"
		_obj = obj

	func apply(project: Project) -> String:
		if not Validation.is_valid_id(_obj.id) or not Validation.is_valid_name(_obj.name):
			return "object is invalid"
		if project.objects.has(_obj.id):
			return "object already exists"
		if project.objects.size() >= Validation.MAX_OBJECTS:
			return "too many objects"
		for c in _obj.components:
			var err := c.validate()
			if err != "":
				return err
		project.objects[_obj.id] = _obj.duplicate_deep()
		return ""

	func undo(project: Project) -> void:
		project.objects.erase(_obj.id)


class Delete extends Command:
	var _id: String
	var _removed: ObjectDef

	func _init(object_id: String) -> void:
		label = "Delete object"
		_id = object_id

	func apply(project: Project) -> String:
		if not project.objects.has(_id):
			return "object not found"
		_removed = project.objects[_id]
		project.objects.erase(_id)
		return ""

	func undo(project: Project) -> void:
		project.objects[_id] = _removed


class Rename extends Command:
	var _id: String
	var _new: String
	var _old: String

	func _init(object_id: String, new_name: String) -> void:
		label = "Rename object"
		_id = object_id
		_new = new_name

	func apply(project: Project) -> String:
		var o := ObjectCommands._obj(project, _id)
		if o == null:
			return "object not found"
		if not Validation.is_valid_name(_new):
			return "object name is invalid"
		_old = o.name
		o.name = _new
		return ""

	func undo(project: Project) -> void:
		project.objects[_id].name = _old


class AddComponent extends Command:
	var _object_id: String
	var _comp: ObjectComponent
	var _catalog: ObjectCatalog

	func _init(object_id: String, comp: ObjectComponent, catalog: ObjectCatalog) -> void:
		label = "Add piece"
		_object_id = object_id
		_comp = comp
		_catalog = catalog

	func apply(project: Project) -> String:
		var o := ObjectCommands._obj(project, _object_id)
		if o == null:
			return "object not found"
		if not _catalog.has_primitive(_comp.primitive):
			return "unknown piece " + _comp.primitive
		var err := _comp.validate()
		if err != "":
			return err
		if o.find(_comp.id) != -1:
			return "piece already exists"
		if o.components.size() >= Validation.MAX_COMPONENTS:
			return "too many pieces"
		o.components.append(_comp.duplicate_deep())
		return ""

	func undo(project: Project) -> void:
		var o: ObjectDef = project.objects[_object_id]
		o.components.remove_at(o.find(_comp.id))


class RemoveComponent extends Command:
	var _object_id: String
	var _id: String
	var _removed: ObjectComponent
	var _index := -1

	func _init(object_id: String, component_id: String) -> void:
		label = "Remove piece"
		_object_id = object_id
		_id = component_id

	func apply(project: Project) -> String:
		var o := ObjectCommands._obj(project, _object_id)
		if o == null or o.find(_id) == -1:
			return "piece not found"
		_index = o.find(_id)
		_removed = o.components[_index]
		o.components.remove_at(_index)
		return ""

	func undo(project: Project) -> void:
		project.objects[_object_id].components.insert(_index, _removed)


## Changes fields of one piece (position, turn, size, colour, finish).
class EditComponent extends Command:
	const FIELDS := ["x", "y", "z", "yaw_deg", "tilt_deg", "size_pct", "colour", "finish"]
	var _object_id: String
	var _id: String
	var _changes: Dictionary
	var _before := {}

	func _init(object_id: String, component_id: String, changes: Dictionary, p_label := "Edit piece") -> void:
		label = p_label
		_object_id = object_id
		_id = component_id
		_changes = changes

	func apply(project: Project) -> String:
		var o := ObjectCommands._obj(project, _object_id)
		if o == null or o.find(_id) == -1:
			return "piece not found"
		var c := o.component(_id)
		var trial := c.duplicate_deep()
		for key: String in _changes:
			if not FIELDS.has(key):
				return "unknown piece field " + key
			trial.set(key, _changes[key])
		var err := trial.validate()
		if err != "":
			return err
		_before = {}
		for key: String in _changes:
			_before[key] = c.get(key)
			c.set(key, _changes[key])
		return ""

	func undo(project: Project) -> void:
		var c: ObjectComponent = project.objects[_object_id].component(_id)
		for key: String in _before:
			c.set(key, _before[key])


## Moves every piece of a group by the same amount, all or nothing.
class MoveGroup extends Command:
	var _object_id: String
	var _group: String
	var _dx: int
	var _dy: int
	var _dz: int

	func _init(object_id: String, group_id: String, dx: int, dy: int, dz: int) -> void:
		label = "Move group"
		_object_id = object_id
		_group = group_id
		_dx = dx
		_dy = dy
		_dz = dz

	func apply(project: Project) -> String:
		var o := ObjectCommands._obj(project, _object_id)
		if o == null:
			return "object not found"
		var members: Array[ObjectComponent] = []
		for c in o.components:
			if c.group == _group:
				members.append(c)
		if members.is_empty():
			return "group not found"
		for c in members:
			var trial := c.duplicate_deep()
			trial.x += _dx
			trial.y += _dy
			trial.z += _dz
			var err := trial.validate()
			if err != "":
				return err
		for c in members:
			c.x += _dx
			c.y += _dy
			c.z += _dz
		return ""

	func undo(project: Project) -> void:
		for c in project.objects[_object_id].components:
			if c.group == _group:
				c.x -= _dx
				c.y -= _dy
				c.z -= _dz


## Groups the listed pieces (two or more) or ungroups them with group_id "".
class Group extends Command:
	var _object_id: String
	var _ids: PackedStringArray
	var _group: String
	var _before := {}

	func _init(object_id: String, component_ids: PackedStringArray, group_id: String) -> void:
		label = "Group pieces" if group_id != "" else "Ungroup pieces"
		_object_id = object_id
		_ids = component_ids
		_group = group_id

	func apply(project: Project) -> String:
		var o := ObjectCommands._obj(project, _object_id)
		if o == null:
			return "object not found"
		if _group != "" and not Validation.is_valid_id(_group):
			return "group id is invalid"
		if _group != "" and _ids.size() < 2:
			return "a group needs at least two pieces"
		for id in _ids:
			if o.find(id) == -1:
				return "piece not found"
		_before = {}
		for id in _ids:
			var c := o.component(id)
			_before[id] = c.group
			c.group = _group
		return ""

	func undo(project: Project) -> void:
		var o: ObjectDef = project.objects[_object_id]
		for id: String in _before:
			o.component(id).group = _before[id]


## Copies one piece (nudged so it shows) under a new ID. A copy is never grouped.
class DuplicateComponent extends Command:
	var _object_id: String
	var _id: String
	var _new_id: String

	func _init(object_id: String, component_id: String, new_component_id: String) -> void:
		label = "Duplicate piece"
		_object_id = object_id
		_id = component_id
		_new_id = new_component_id

	func apply(project: Project) -> String:
		var o := ObjectCommands._obj(project, _object_id)
		if o == null or o.find(_id) == -1:
			return "piece not found"
		if o.find(_new_id) != -1:
			return "piece already exists"
		if o.components.size() >= Validation.MAX_COMPONENTS:
			return "too many pieces"
		var copy := o.component(_id).duplicate_deep()
		copy.id = _new_id
		copy.group = ""
		copy.x = clampi(copy.x + 6, -Validation.POS_LIMIT, Validation.POS_LIMIT)
		copy.y = clampi(copy.y + 6, -Validation.POS_LIMIT, Validation.POS_LIMIT)
		o.components.append(copy)
		return ""

	func undo(project: Project) -> void:
		var o: ObjectDef = project.objects[_object_id]
		o.components.remove_at(o.find(_new_id))


## Copies a whole object under a new ID with all-new piece data: no shared state.
class DuplicateObject extends Command:
	var _id: String
	var _new_id: String
	var _new_name: String

	func _init(object_id: String, new_object_id: String, new_name: String) -> void:
		label = "Duplicate object"
		_id = object_id
		_new_id = new_object_id
		_new_name = new_name

	func apply(project: Project) -> String:
		var o := ObjectCommands._obj(project, _id)
		if o == null:
			return "object not found"
		if project.objects.has(_new_id):
			return "object already exists"
		if project.objects.size() >= Validation.MAX_OBJECTS:
			return "too many objects"
		if not Validation.is_valid_name(_new_name):
			return "object name is invalid"
		var copy := o.duplicate_deep()
		copy.id = _new_id
		copy.name = _new_name
		project.objects[_new_id] = copy
		return ""

	func undo(project: Project) -> void:
		project.objects.erase(_new_id)
