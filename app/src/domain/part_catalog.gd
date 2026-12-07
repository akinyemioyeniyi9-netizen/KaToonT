class_name PartCatalog
extends RefCounted
## The bundled part catalogue, read from the manifest the asset pipeline
## writes (assets/pipeline/kato/build_kato.py). Commands use it to reject
## unknown slots and part IDs, so a bad ID never reaches the project
## (KAT-R04: validate at every entry point).

const DEFAULT_PATH := "res://assets/characters/manifest.json"

var character: Dictionary = {}
var colours: PackedStringArray = []
var _slots: Dictionary = {}  ## slot -> {"required": bool, "socket": String, "parts": {id: Dictionary}}
var _order: Dictionary = {}  ## slot -> Array[String] of part IDs in manifest order


static func load_default() -> PartCatalog:
	return from_json(FileAccess.get_file_as_string(DEFAULT_PATH))


static func from_json(text: String) -> PartCatalog:
	var data: Variant = JSON.parse_string(text)
	var cat := PartCatalog.new()
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("slots")) != TYPE_DICTIONARY:
		return cat
	cat.character = data.get("character", {})
	for c: Variant in data.get("colours", []):
		if typeof(c) == TYPE_STRING and (c as String).is_valid_html_color():
			cat.colours.append(c)
	for slot: String in data["slots"]:
		var spec: Dictionary = data["slots"][slot]
		var parts := {}
		var order: Array[String] = []
		for p: Dictionary in spec.get("parts", []):
			parts[p["id"]] = p
			order.append(p["id"])
		cat._slots[slot] = {"required": spec.get("required", false), "socket": spec.get("socket", ""), "parts": parts,
			"attach": spec.get("attach", "socket"), "bone": spec.get("bone", ""),
			"replaces": spec.get("replaces", []), "default": spec.get("default", "")}
		cat._order[slot] = order
	return cat


func is_empty() -> bool:
	return _slots.is_empty()


func slot_names() -> Array[String]:
	var names: Array[String] = []
	for s: String in _slots:
		names.append(s)
	return names


## How a slot's parts attach: "socket" (rigid, on a socket bone) or
## "skinned" (bound to Kato's own skeleton), plus the Kato nodes a worn part
## hides ("replaces") and the built-in part shown when nothing is worn.
func slot_info(slot: String) -> Dictionary:
	if not _slots.has(slot):
		return {}
	var s: Dictionary = _slots[slot]
	return {"attach": s["attach"], "bone": s["bone"], "replaces": s["replaces"], "default": s["default"]}


func has_slot(slot: String) -> bool:
	return _slots.has(slot)


func has_part(slot: String, part_id: String) -> bool:
	return _slots.has(slot) and (_slots[slot]["parts"] as Dictionary).has(part_id)


func is_required(slot: String) -> bool:
	return _slots.has(slot) and _slots[slot]["required"]


func part(slot: String, part_id: String) -> Dictionary:
	return _slots[slot]["parts"][part_id] if has_part(slot, part_id) else {}


func parts_in(slot: String) -> Array[String]:
	return _order.get(slot, [] as Array[String])


## Returns "" if the part may be used, otherwise the reason.
## Colours in projects and the manifest are data (the child's choices), not
## interface styling, so they are parsed here rather than taken from Tokens.
static func colour_of(hex: String) -> Color:
	return Color.html(hex)  # data-colour


func validate(part: Dictionary) -> String:
	var err := Character.validate_part(part)
	if err != "":
		return err
	if not has_slot(part["slot"]):
		return "unknown slot " + String(part["slot"])
	if not has_part(part["slot"], part["part_id"]):
		return "unknown part " + String(part["part_id"])
	return ""
