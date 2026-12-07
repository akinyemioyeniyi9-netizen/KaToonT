class_name ObjectDef
extends RefCounted
## A reusable object made of components (KAT-F03). The editable composition is
## stored, never a flat image. Duplicating gives new IDs, so a copy can never
## edit the original (AC-F03.3).

var id: String
var name: String
var components: Array[ObjectComponent] = []  ## drawing order, back first


func _init(p_id: String = "", p_name: String = "") -> void:
	id = p_id
	name = p_name


func to_dict() -> Dictionary:
	var list: Array = []
	for c in components:
		list.append(c.to_dict())
	return {"id": id, "name": name, "components": list}


func duplicate_deep() -> ObjectDef:
	return ObjectDef.from_dict(to_dict())["value"]


func find(component_id: String) -> int:
	for i in components.size():
		if components[i].id == component_id:
			return i
	return -1


func component(component_id: String) -> ObjectComponent:
	var i := find(component_id)
	return components[i] if i != -1 else null


static func from_dict(d: Variant) -> Dictionary:
	if typeof(d) != TYPE_DICTIONARY:
		return {"ok": false, "value": null, "error": "object is not an object"}
	if not Validation.is_valid_id(d.get("id")) or not Validation.is_valid_name(d.get("name")):
		return {"ok": false, "value": null, "error": "object id or name is invalid"}
	var raw: Variant = d.get("components")
	if typeof(raw) != TYPE_ARRAY or raw.size() > Validation.MAX_COMPONENTS:
		return {"ok": false, "value": null, "error": "object components are invalid"}
	var obj := ObjectDef.new(d["id"], d["name"])
	var seen := {}
	for entry: Variant in raw:
		var r := ObjectComponent.from_dict(entry)
		if not r["ok"]:
			return {"ok": false, "value": null, "error": r["error"]}
		var c: ObjectComponent = r["value"]
		if seen.has(c.id):
			return {"ok": false, "value": null, "error": "duplicate component id " + c.id}
		seen[c.id] = true
		obj.components.append(c)
	return {"ok": true, "value": obj, "error": ""}
