class_name Character
extends RefCounted
## A reusable character assembled from bundled parts (KAT-F01). Parts refer to
## the asset manifest by ID only; unknown IDs are rejected when the manifest
## arrives in PR-05. Colours are stored as hex strings.

var id: String
var name: String
var parts: Array[Dictionary] = []  ## each {"slot": String, "part_id": String, "colour": String}


func _init(p_id: String = "", p_name: String = "") -> void:
	id = p_id
	name = p_name


func to_dict() -> Dictionary:
	return {"id": id, "name": name, "parts": parts.duplicate(true)}


func duplicate_deep() -> Character:
	var c := Character.new(id, name)
	c.parts.assign(parts.duplicate(true))
	return c


static func from_dict(d: Variant) -> Dictionary:
	## Returns {"ok": bool, "value": Character, "error": String}.
	if typeof(d) != TYPE_DICTIONARY:
		return _fail("character is not an object")
	if not Validation.is_valid_id(d.get("id")):
		return _fail("character id is invalid")
	if not Validation.is_valid_name(d.get("name")):
		return _fail("character name is invalid")
	var raw_parts: Variant = d.get("parts")
	if typeof(raw_parts) != TYPE_ARRAY or raw_parts.size() > Validation.MAX_PARTS:
		return _fail("character parts are invalid")
	var c := Character.new(d["id"], d["name"])
	var seen := {}
	for p: Variant in raw_parts:
		var err := validate_part(p)
		if err != "":
			return _fail(err)
		if seen.has(p["slot"]):
			return _fail("duplicate slot " + p["slot"])
		seen[p["slot"]] = true
		c.parts.append(clean_part(p))
	return {"ok": true, "value": c, "error": ""}


static func validate_part(p: Variant) -> String:
	if typeof(p) != TYPE_DICTIONARY:
		return "part is not an object"
	if not Validation.is_valid_id(p.get("slot")) or not Validation.is_valid_id(p.get("part_id")):
		return "part slot or part_id is invalid"
	var colour: Variant = p.get("colour")
	if typeof(colour) != TYPE_STRING or not (colour as String).is_valid_html_color():
		return "part colour is invalid"
	return validate_transform(p.get("scale_pct", 100), p.get("yaw_deg", 0))


## Size (per cent) and turn (degrees) must be whole numbers within the limits.
static func validate_transform(scale_pct: Variant, yaw_deg: Variant) -> String:
	var s: Variant = Validation.as_int(scale_pct)
	var y: Variant = Validation.as_int(yaw_deg)
	if s == null or y == null:
		return "part size or turn is not a whole number"
	if s < Validation.SCALE_PCT_MIN or s > Validation.SCALE_PCT_MAX:
		return "part size is outside %d to %d per cent" % [Validation.SCALE_PCT_MIN, Validation.SCALE_PCT_MAX]
	if y < Validation.YAW_DEG_MIN or y > Validation.YAW_DEG_MAX:
		return "part turn is outside %d to %d degrees" % [Validation.YAW_DEG_MIN, Validation.YAW_DEG_MAX]
	return ""


## A part dictionary with only the known keys; transforms are optional and
## stored as integers.
static func clean_part(p: Dictionary) -> Dictionary:
	var clean := {"slot": p["slot"], "part_id": p["part_id"], "colour": p["colour"]}
	for key: String in ["scale_pct", "yaw_deg"]:
		if p.has(key):
			clean[key] = int(p[key])
	return clean


static func _fail(message: String) -> Dictionary:
	return {"ok": false, "value": null, "error": message}
