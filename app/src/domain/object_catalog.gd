class_name ObjectCatalog
extends RefCounted
## The bundled primitives and ready-made objects for the Object Studio
## (KAT-F03). Presets are starting points the child can change; they are
## copied into the project with fresh IDs, never edited in place.

const DEFAULT_PATH := "res://assets/catalogue/objects.json"
const FINISH_SPEC := {
	"matte": {"roughness": 0.9, "metallic": 0.0, "clearcoat": 0.0},
	"glossy": {"roughness": 0.25, "metallic": 0.0, "clearcoat": 1.0},
	"metal": {"roughness": 0.3, "metallic": 1.0, "clearcoat": 0.0},
}

var primitives: Array[Dictionary] = []  ## {"id", "name"}
var presets: Array[Dictionary] = []  ## raw preset dictionaries, validated on load
var _prim_ids := {}


static func load_default() -> ObjectCatalog:
	return from_json(FileAccess.get_file_as_string(DEFAULT_PATH))


static func from_json(text: String) -> ObjectCatalog:
	var cat := ObjectCatalog.new()
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		return cat
	for p: Variant in data.get("primitives", []):
		if typeof(p) == TYPE_DICTIONARY and Validation.is_valid_id(p.get("id")):
			cat.primitives.append({"id": str(p["id"]), "name": str(p.get("name", p["id"]))})
			cat._prim_ids[str(p["id"])] = true
	for pr: Variant in data.get("presets", []):
		var res := ObjectDef.from_dict(pr)
		if res["ok"]:
			cat.presets.append(pr)
	return cat


func has_primitive(primitive_id: String) -> bool:
	return _prim_ids.has(primitive_id)


func preset_ids() -> Array[String]:
	var out: Array[String] = []
	for p in presets:
		out.append(p["id"])
	return out


## A fresh copy of a preset under a new object ID.
func make_from_preset(preset_id: String, new_id: String, new_name: String = "") -> ObjectDef:
	for p in presets:
		if p["id"] == preset_id:
			var obj: ObjectDef = ObjectDef.from_dict(p)["value"]
			obj.id = new_id
			if new_name != "":
				obj.name = new_name
			return obj
	return null
