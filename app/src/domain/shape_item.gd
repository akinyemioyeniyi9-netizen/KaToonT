class_name ShapeItem
extends RefCounted
## One shape placed on the board (KAT-F02): fill and outline colour,
## transparency, rotation, size, position, layer (its place in the list) and an
## optional group. Everything is a whole number so saved files compare exactly.

var id: String
var shape_id: String
var fill: String = "#" + Tokens.COLOR_BRAND_WHITE.to_html(false)
var outline: String = "#" + Tokens.COLOR_BRAND_INK.to_html(false)
var alpha_pct := 100
var rotation_deg := 0
var size_pct := 100
var x := 500
var y := 500
var group := ""  ## "" when not grouped


func _init(p_id: String = "", p_shape_id: String = "") -> void:
	id = p_id
	shape_id = p_shape_id


func to_dict() -> Dictionary:
	return {"id": id, "shape_id": shape_id, "fill": fill, "outline": outline, "alpha_pct": alpha_pct,
		"rotation_deg": rotation_deg, "size_pct": size_pct, "x": x, "y": y, "group": group}


func duplicate_deep() -> ShapeItem:
	var c: ShapeItem = ShapeItem.from_dict(to_dict())["value"]
	return c


## Returns "" when the numbers and colours are acceptable, else the reason.
func validate() -> String:
	if not Validation.is_valid_id(id) or not Validation.is_valid_id(shape_id):
		return "shape id is invalid"
	if not fill.is_valid_html_color() or not outline.is_valid_html_color():
		return "shape colour is invalid"
	if alpha_pct < Validation.ALPHA_PCT_MIN or alpha_pct > Validation.ALPHA_PCT_MAX:
		return "shape transparency is outside %d to %d per cent" % [Validation.ALPHA_PCT_MIN, Validation.ALPHA_PCT_MAX]
	if size_pct < Validation.SHAPE_SIZE_MIN or size_pct > Validation.SHAPE_SIZE_MAX:
		return "shape size is outside %d to %d per cent" % [Validation.SHAPE_SIZE_MIN, Validation.SHAPE_SIZE_MAX]
	if rotation_deg < Validation.ROTATION_MIN or rotation_deg > Validation.ROTATION_MAX:
		return "shape rotation is outside %d to %d degrees" % [Validation.ROTATION_MIN, Validation.ROTATION_MAX]
	if x < 0 or x > Validation.BOARD or y < 0 or y > Validation.BOARD:
		return "shape position is off the board"
	if group != "" and not Validation.is_valid_id(group):
		return "shape group is invalid"
	return ""


static func from_dict(d: Variant) -> Dictionary:
	## Returns {"ok": bool, "value": ShapeItem, "error": String}.
	if typeof(d) != TYPE_DICTIONARY:
		return {"ok": false, "value": null, "error": "shape is not an object"}
	var item := ShapeItem.new(str(d.get("id", "")), str(d.get("shape_id", "")))
	var ints := {}
	for key: String in ["alpha_pct", "rotation_deg", "size_pct", "x", "y"]:
		var v: Variant = Validation.as_int(d.get(key))
		if v == null:
			return {"ok": false, "value": null, "error": "shape %s is not a whole number" % key}
		ints[key] = v
	if typeof(d.get("fill")) != TYPE_STRING or typeof(d.get("outline")) != TYPE_STRING:
		return {"ok": false, "value": null, "error": "shape colour is invalid"}
	item.fill = d["fill"]
	item.outline = d["outline"]
	item.alpha_pct = ints["alpha_pct"]
	item.rotation_deg = ints["rotation_deg"]
	item.size_pct = ints["size_pct"]
	item.x = ints["x"]
	item.y = ints["y"]
	item.group = str(d.get("group", ""))
	var err := item.validate()
	if err != "":
		return {"ok": false, "value": null, "error": err}
	return {"ok": true, "value": item, "error": ""}
