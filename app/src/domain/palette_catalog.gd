class_name PaletteCatalog
extends RefCounted
## The 48 preset colours in six groups (KAT-F02, AC-F02.3 and AC-F02.6). The
## same list is shown in every mode. Colours are data (the child's choices),
## not interface styling, so they come from the JSON catalogue.

const DEFAULT_PATH := "res://assets/catalogue/palette.json"

var groups: Array[Dictionary] = []  ## {"id", "name"}
var colours: Array[Dictionary] = []  ## {"id", "name", "group", "hex"}
var _by_hex: Dictionary = {}
var _by_id: Dictionary = {}


static func load_default() -> PaletteCatalog:
	return from_json(FileAccess.get_file_as_string(DEFAULT_PATH))


static func from_json(text: String) -> PaletteCatalog:
	var cat := PaletteCatalog.new()
	var data: Variant = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		return cat
	for g: Variant in data.get("groups", []):
		if typeof(g) == TYPE_DICTIONARY:
			cat.groups.append(g)
	for c: Variant in data.get("colours", []):
		if typeof(c) != TYPE_DICTIONARY or not (str(c.get("hex", "")) as String).is_valid_html_color():
			continue
		var clean := {"id": str(c["id"]), "name": str(c["name"]), "group": str(c["group"]), "hex": str(c["hex"]).to_upper()}
		cat.colours.append(clean)
		cat._by_hex[clean["hex"]] = clean
		cat._by_id[clean["id"]] = clean
	return cat


func in_group(group_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for c in colours:
		if c["group"] == group_id:
			out.append(c)
	return out


func has_hex(hex: String) -> bool:
	return _by_hex.has(hex.to_upper())


## Spoken name of a palette colour, "" for a colour that is not in the palette.
func name_of(hex: String) -> String:
	return _by_hex.get(hex.to_upper(), {}).get("name", "")
