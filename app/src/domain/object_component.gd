class_name ObjectComponent
extends RefCounted
## One piece of an object (KAT-F03): a bundled primitive with a position,
## turn, size, colour and finish, and an optional group. Whole numbers only.

const FINISHES: Array[String] = ["matte", "glossy", "metal"]

var id: String
var primitive: String  ## ID in the primitive catalogue, e.g. "prim.sphere"
var x := 0  ## centimetres from the object's centre
var y := 0
var z := 0  ## up
var yaw_deg := 0
var tilt_deg := 0
var size_pct := 100
var colour: String = "#" + Tokens.COLOR_BRAND_VIOLET.to_html(false)
var finish := "glossy"
var group := ""


func _init(p_id: String = "", p_primitive: String = "") -> void:
	id = p_id
	primitive = p_primitive


func to_dict() -> Dictionary:
	return {"id": id, "primitive": primitive, "x": x, "y": y, "z": z, "yaw_deg": yaw_deg,
		"tilt_deg": tilt_deg, "size_pct": size_pct, "colour": colour, "finish": finish, "group": group}


func duplicate_deep() -> ObjectComponent:
	return ObjectComponent.from_dict(to_dict())["value"]


## "" when acceptable, else the reason (KAT-R04: validate at every entry point).
func validate() -> String:
	if not Validation.is_valid_id(id) or not Validation.is_valid_id(primitive):
		return "component id is invalid"
	for v in [x, y, z]:
		if v < -Validation.POS_LIMIT or v > Validation.POS_LIMIT:
			return "component position is outside %d to %d cm" % [-Validation.POS_LIMIT, Validation.POS_LIMIT]
	for v in [yaw_deg, tilt_deg]:
		if v < -Validation.TILT_LIMIT or v > Validation.TILT_LIMIT:
			return "component turn is outside %d to %d degrees" % [-Validation.TILT_LIMIT, Validation.TILT_LIMIT]
	if size_pct < Validation.OBJ_SIZE_MIN or size_pct > Validation.OBJ_SIZE_MAX:
		return "component size is outside %d to %d per cent" % [Validation.OBJ_SIZE_MIN, Validation.OBJ_SIZE_MAX]
	if not colour.is_valid_html_color():
		return "component colour is invalid"
	if not FINISHES.has(finish):
		return "component finish is unknown"
	if group != "" and not Validation.is_valid_id(group):
		return "component group is invalid"
	return ""


static func from_dict(d: Variant) -> Dictionary:
	if typeof(d) != TYPE_DICTIONARY:
		return {"ok": false, "value": null, "error": "component is not an object"}
	var c := ObjectComponent.new(str(d.get("id", "")), str(d.get("primitive", "")))
	for key: String in ["x", "y", "z", "yaw_deg", "tilt_deg", "size_pct"]:
		var v: Variant = Validation.as_int(d.get(key))
		if v == null:
			return {"ok": false, "value": null, "error": "component %s is not a whole number" % key}
		c.set(key, v)
	if typeof(d.get("colour")) != TYPE_STRING or typeof(d.get("finish")) != TYPE_STRING:
		return {"ok": false, "value": null, "error": "component colour or finish is invalid"}
	c.colour = d["colour"]
	c.finish = d["finish"]
	c.group = str(d.get("group", ""))
	var err := c.validate()
	if err != "":
		return {"ok": false, "value": null, "error": err}
	return {"ok": true, "value": c, "error": ""}
