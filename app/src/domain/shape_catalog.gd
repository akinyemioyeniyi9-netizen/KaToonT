class_name ShapeCatalog
extends RefCounted
## The 20 shape presets in four categories of five (KAT-F02, AC-F02.1 and
## AC-F02.7). IDs are shape.<lowercase-name> and never change if a label does.

const DEFAULT_PATH := "res://assets/catalogue/shapes.json"

var categories: Array[Dictionary] = []  ## {"id", "name"}
var shapes: Array[Dictionary] = []  ## {"id", "name", "category"}
var _by_id: Dictionary = {}


static func load_default() -> ShapeCatalog:
	return from_json(FileAccess.get_file_as_string(DEFAULT_PATH))


static func from_json(text: String) -> ShapeCatalog:
	var cat := ShapeCatalog.new()
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		return cat
	for c: Variant in data.get("categories", []):
		if typeof(c) == TYPE_DICTIONARY:
			cat.categories.append(c)
	for s: Variant in data.get("shapes", []):
		if typeof(s) == TYPE_DICTIONARY and Validation.is_valid_id(s.get("id")):
			var clean := {"id": str(s["id"]), "name": str(s["name"]), "category": str(s["category"])}
			cat.shapes.append(clean)
			cat._by_id[clean["id"]] = clean
	return cat


func has_shape(shape_id: String) -> bool:
	return _by_id.has(shape_id)


func shape(shape_id: String) -> Dictionary:
	return _by_id.get(shape_id, {})


func in_category(category_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in shapes:
		if s["category"] == category_id:
			out.append(s)
	return out
