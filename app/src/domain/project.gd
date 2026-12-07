class_name Project
extends RefCounted
## The canonical project state (ADR-004). Engine nodes are a projection of this
## and are never saved. Every entity carries schemaVersion; unknown future
## versions are rejected without touching anything (AC-F12.6).

const SCHEMA_VERSION := 3

var id: String
var name: String
var revision: int = 0
var characters: Dictionary = {}  ## id -> Character, insertion ordered
var shapes: Array[ShapeItem] = []  ## the shape board, bottom layer first (schema 2)
var objects: Dictionary = {}  ## id -> ObjectDef, insertion ordered (schema 3)


func _init(p_id: String = "", p_name: String = "") -> void:
	id = p_id
	name = p_name


func to_dict() -> Dictionary:
	var chars: Array = []
	for c: Character in characters.values():
		chars.append(c.to_dict())
	var items: Array = []
	for item in shapes:
		items.append(item.to_dict())
	var objs: Array = []
	for o: ObjectDef in objects.values():
		objs.append(o.to_dict())
	return {
		"schemaVersion": SCHEMA_VERSION,
		"shapes": items,
		"objects": objs,
		"id": id,
		"name": name,
		"revision": revision,
		"characters": chars,
	}


func to_json() -> String:
	return JSON.stringify(to_dict(), "\t", true)


func snapshot() -> Project:
	var p := Project.new(id, name)
	p.revision = revision
	for key: String in characters:
		p.characters[key] = (characters[key] as Character).duplicate_deep()
	for item in shapes:
		p.shapes.append(item.duplicate_deep())
	for key: String in objects:
		p.objects[key] = (objects[key] as ObjectDef).duplicate_deep()
	return p


static func from_dict(d: Variant) -> Dictionary:
	## Returns {"ok": bool, "value": Project, "error": String, "code": String}.
	if typeof(d) != TYPE_DICTIONARY:
		return _fail("project is not an object", "malformed")
	var version: Variant = Validation.as_int(d.get("schemaVersion"))
	if version == null:
		return _fail("schemaVersion missing", "malformed")
	if version > SCHEMA_VERSION:
		return _fail("project was saved by a newer version (%d)" % version, "future_version")
	if version < 1:
		return _fail("schemaVersion is invalid", "malformed")
	var migrated: Dictionary = Migrations.migrate(d, version)
	if not Validation.is_valid_id(migrated.get("id")):
		return _fail("project id is invalid", "malformed")
	if not Validation.is_valid_name(migrated.get("name")):
		return _fail("project name is invalid", "malformed")
	var revision: Variant = Validation.as_int(migrated.get("revision"))
	if revision == null or revision < 0:
		return _fail("revision is invalid", "malformed")
	var raw: Variant = migrated.get("characters")
	if typeof(raw) != TYPE_ARRAY or raw.size() > Validation.MAX_CHARACTERS:
		return _fail("characters are invalid", "malformed")
	var project := Project.new(migrated["id"], migrated["name"])
	project.revision = revision
	for item: Variant in raw:
		var res := Character.from_dict(item)
		if not res["ok"]:
			return _fail(res["error"], "malformed")
		var c: Character = res["value"]
		if project.characters.has(c.id):
			return _fail("duplicate character id " + c.id, "malformed")
		project.characters[c.id] = c
	var raw_shapes: Variant = migrated.get("shapes", [])
	if typeof(raw_shapes) != TYPE_ARRAY or raw_shapes.size() > Validation.MAX_SHAPES:
		return _fail("shapes are invalid", "malformed")
	var seen := {}
	for entry: Variant in raw_shapes:
		var sr := ShapeItem.from_dict(entry)
		if not sr["ok"]:
			return _fail(sr["error"], "malformed")
		var item: ShapeItem = sr["value"]
		if seen.has(item.id):
			return _fail("duplicate shape id " + item.id, "malformed")
		seen[item.id] = true
		project.shapes.append(item)
	var raw_objects: Variant = migrated.get("objects", [])
	if typeof(raw_objects) != TYPE_ARRAY or raw_objects.size() > Validation.MAX_OBJECTS:
		return _fail("objects are invalid", "malformed")
	for entry: Variant in raw_objects:
		var orr := ObjectDef.from_dict(entry)
		if not orr["ok"]:
			return _fail(orr["error"], "malformed")
		var obj: ObjectDef = orr["value"]
		if project.objects.has(obj.id):
			return _fail("duplicate object id " + obj.id, "malformed")
		project.objects[obj.id] = obj
	return {"ok": true, "value": project, "error": "", "code": ""}


static func from_json(text: String) -> Dictionary:
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return _fail("not valid JSON", "malformed")
	return from_dict(parser.data)


static func _fail(message: String, code: String) -> Dictionary:
	return {"ok": false, "value": null, "error": message, "code": code}
