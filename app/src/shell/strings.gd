class_name Strings
extends RefCounted
## The localisation scaffold (PR-11). All shell text comes from
## res://assets/i18n/<locale>.json; British English (en_GB) is the source.
## A missing key returns the key itself and is reported by `missing()`, so a
## test can fail the build on a typo instead of showing blank text.

const SOURCE_LOCALE := "en_GB"

static var _table: Dictionary = {}
static var _seen_missing: PackedStringArray = []


static func load_locale(locale: String = SOURCE_LOCALE) -> void:
	var path := "res://assets/i18n/%s.json" % locale
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	_table = data["strings"] if typeof(data) == TYPE_DICTIONARY and typeof(data.get("strings")) == TYPE_DICTIONARY else {}


static func t(key: String, args: Array = []) -> String:
	if _table.is_empty():
		load_locale()
	if not _table.has(key):
		if not _seen_missing.has(key):
			_seen_missing.append(key)
		return key
	var text: String = _table[key]
	return text % args if not args.is_empty() else text


static func has_key(key: String) -> bool:
	if _table.is_empty():
		load_locale()
	return _table.has(key)


static func missing() -> PackedStringArray:
	return _seen_missing


static func keys() -> Array:
	if _table.is_empty():
		load_locale()
	return _table.keys()
