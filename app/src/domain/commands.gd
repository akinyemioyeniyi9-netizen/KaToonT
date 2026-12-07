class_name Commands
extends RefCounted
## Built-in commands for the Phase 0 domain. More arrive with each studio.


class RenameProject extends Command:
	var _new: String
	var _old: String

	func _init(new_name: String) -> void:
		label = "Rename project"
		_new = new_name

	func apply(project: Project) -> String:
		if not Validation.is_valid_name(_new):
			return "project name is invalid"
		_old = project.name
		project.name = _new
		return ""

	func undo(project: Project) -> void:
		project.name = _old


class AddCharacter extends Command:
	var _character: Character

	func _init(character: Character) -> void:
		label = "Add character"
		_character = character

	func apply(project: Project) -> String:
		if not Validation.is_valid_id(_character.id) or not Validation.is_valid_name(_character.name):
			return "character is invalid"
		if project.characters.has(_character.id):
			return "character already exists"
		if project.characters.size() >= Validation.MAX_CHARACTERS:
			return "too many characters"
		project.characters[_character.id] = _character.duplicate_deep()
		return ""

	func undo(project: Project) -> void:
		project.characters.erase(_character.id)


class RemoveCharacter extends Command:
	var _id: String
	var _removed: Character

	func _init(character_id: String) -> void:
		label = "Remove character"
		_id = character_id

	func apply(project: Project) -> String:
		if not project.characters.has(_id):
			return "character not found"
		_removed = project.characters[_id]
		project.characters.erase(_id)
		return ""

	func undo(project: Project) -> void:
		project.characters[_id] = _removed


class SetPart extends Command:
	var _character_id: String
	var _part: Dictionary
	var _catalog: PartCatalog
	var _before: Variant = null  ## previous part dictionary, or null if the slot was empty

	## With a catalog, unknown slots and part IDs are rejected (PR-05 manifest).
	func _init(character_id: String, part: Dictionary, catalog: PartCatalog = null) -> void:
		label = "Change part"
		_character_id = character_id
		_part = part
		_catalog = catalog

	func apply(project: Project) -> String:
		var err := Character.validate_part(_part) if _catalog == null else _catalog.validate(_part)
		if err != "":
			return err
		if not project.characters.has(_character_id):
			return "character not found"
		var c: Character = project.characters[_character_id]
		var index := -1
		for i in c.parts.size():
			if c.parts[i]["slot"] == _part["slot"]:
				index = i
		if index == -1 and c.parts.size() >= Validation.MAX_PARTS:
			return "too many parts"
		_before = c.parts[index].duplicate() if index != -1 else null
		var clean := Character.clean_part(_part)
		if index == -1:
			c.parts.append(clean)
		else:
			c.parts[index] = clean
		return ""

	func undo(project: Project) -> void:
		var c: Character = project.characters[_character_id]
		for i in c.parts.size():
			if c.parts[i]["slot"] == _part["slot"]:
				if _before == null:
					c.parts.remove_at(i)
				else:
					c.parts[i] = _before
				return


class RemovePart extends Command:
	var _character_id: String
	var _slot: String
	var _catalog: PartCatalog
	var _removed: Dictionary = {}
	var _index := -1

	func _init(character_id: String, slot: String, catalog: PartCatalog = null) -> void:
		label = "Remove part"
		_character_id = character_id
		_slot = slot
		_catalog = catalog

	func apply(project: Project) -> String:
		if not project.characters.has(_character_id):
			return "character not found"
		if _catalog != null and _catalog.is_required(_slot):
			return "slot " + _slot + " is required"
		var c: Character = project.characters[_character_id]
		for i in c.parts.size():
			if c.parts[i]["slot"] == _slot:
				_index = i
				_removed = c.parts[i].duplicate()
				c.parts.remove_at(i)
				return ""
		return "nothing in slot " + _slot

	func undo(project: Project) -> void:
		var c: Character = project.characters[_character_id]
		c.parts.insert(mini(_index, c.parts.size()), _removed)


## Sets a worn part's size and turn (whole numbers, within Validation limits).
class SetPartTransform extends Command:
	var _character_id: String
	var _slot: String
	var _scale_pct: int
	var _yaw_deg: int
	var _before: Dictionary = {}

	func _init(character_id: String, slot: String, scale_pct: int, yaw_deg: int) -> void:
		label = "Change size or turn"
		_character_id = character_id
		_slot = slot
		_scale_pct = scale_pct
		_yaw_deg = yaw_deg

	func apply(project: Project) -> String:
		var probe := {"slot": _slot, "part_id": "x", "colour": "#FFFFFF", "scale_pct": _scale_pct, "yaw_deg": _yaw_deg}
		var err := Character.validate_part(probe)
		if err != "":
			return err
		if not project.characters.has(_character_id):
			return "character not found"
		var c: Character = project.characters[_character_id]
		for i in c.parts.size():
			if c.parts[i]["slot"] == _slot:
				_before = c.parts[i].duplicate()
				c.parts[i]["scale_pct"] = _scale_pct
				c.parts[i]["yaw_deg"] = _yaw_deg
				return ""
		return "nothing in slot " + _slot

	func undo(project: Project) -> void:
		var c: Character = project.characters[_character_id]
		for i in c.parts.size():
			if c.parts[i]["slot"] == _slot:
				c.parts[i] = _before
				return
