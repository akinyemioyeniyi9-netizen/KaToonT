class_name Validation
extends RefCounted
## Boundary checks shared by every domain entity (KAT-R04): finite numbers,
## bounded strings and stable IDs. Pure functions, no engine node calls.

const MAX_NAME_LENGTH := 60
const MAX_CHARACTERS := 500
const MAX_PARTS := 64
const MAX_SHAPES := 200
## Object Studio (KAT-F03): whole numbers, positions in centimetres from the object's centre.
const MAX_OBJECTS := 200
const MAX_COMPONENTS := 40
const POS_LIMIT := 100
const OBJ_SIZE_MIN := 20
const OBJ_SIZE_MAX := 300
const TILT_LIMIT := 180
## Shape item limits (KAT-F02): whole numbers on a 1000 x 1000 board.
const BOARD := 1000
const ALPHA_PCT_MIN := 10
const ALPHA_PCT_MAX := 100
const SHAPE_SIZE_MIN := 20
const SHAPE_SIZE_MAX := 300
const ROTATION_MIN := -180
const ROTATION_MAX := 180
## Permitted part transforms (KAT-F01 AC-F01.5): whole numbers, so saved files compare exactly.
const SCALE_PCT_MIN := 80
const SCALE_PCT_MAX := 125
const YAW_DEG_MIN := -45
const YAW_DEG_MAX := 45
const ID_PATTERN := "^[a-z0-9][a-z0-9_.-]{0,63}$"

static var _id_regex: RegEx


static func is_valid_id(value: Variant) -> bool:
	if typeof(value) != TYPE_STRING:
		return false
	if _id_regex == null:
		_id_regex = RegEx.create_from_string(ID_PATTERN)
	return _id_regex.search(value) != null


static func is_valid_name(value: Variant) -> bool:
	if typeof(value) != TYPE_STRING:
		return false
	var s: String = value
	return s.strip_edges().length() > 0 and s.length() <= MAX_NAME_LENGTH


static func is_finite_number(value: Variant) -> bool:
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return false
	var f := float(value)
	return not is_nan(f) and not is_inf(f)


## True for whole numbers whether JSON gave an int or a float such as 2.0.
static func as_int(value: Variant) -> Variant:
	if not is_finite_number(value):
		return null
	var f := float(value)
	return int(f) if f == floorf(f) else null
