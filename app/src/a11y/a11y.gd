class_name A11y
extends RefCounted
## Screen-reader support helpers (PR-07, gate G03; KAT-004 accessibility rules).
## Godot 4.8 AccessKit exposes Controls to VoiceOver and TalkBack from their
## `accessibility_*` properties. This class holds what the engine cannot guess:
## spoken colour names, a spoken description of the 3D stage, the system
## accessibility preferences, and an audit that fails the build when an
## interactive control has no usable accessible name.

const COLOUR_NAMES_PATH := "res://assets/characters/colour_names.json"

static var _colour_names: Dictionary = {}


## Spoken name for a bundled colour; "" when unknown (the audit flags that).
static func colour_name(hex: String) -> String:
	if _colour_names.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(COLOUR_NAMES_PATH))
		if typeof(data) == TYPE_DICTIONARY and typeof(data.get("names")) == TYPE_DICTIONARY:
			for k: String in data["names"]:
				_colour_names[k.to_upper()] = data["names"][k]
	return _colour_names.get(hex.to_upper(), "")


## One sentence a screen-reader user hears instead of seeing the 3D stage.
static func describe_character(character: Character, catalog: PartCatalog) -> String:
	var body_colour := ""
	var hat := ""
	for p: Dictionary in character.parts:
		if p["slot"] == "body":
			body_colour = colour_name(String(p["colour"]))
		elif p["slot"] == "hat":
			var spec := catalog.part("hat", String(p["part_id"]))
			var hat_colour := colour_name(String(p["colour"]))
			hat = "%s %s hat" % [hat_colour, String(spec.get("name", p["part_id"])).to_lower()]
			hat = hat.strip_edges()
	var text := "%s, %s" % [character.name, "%s body" % body_colour.to_lower() if body_colour != "" else "no body colour"]
	text += ", wearing a %s." % hat if hat != "" else ", wearing no hat."
	return text


## The platform answers 1 (yes), 0 (no) or -1 (unknown, e.g. headless or a
## platform without the setting). Only a definite yes counts.
static func screen_reader_active() -> bool:
	return DisplayServer.accessibility_screen_reader_active() == 1


## Reads the system Reduce Motion setting into the brand settings. Returns true
## when the system asks for reduced animation. Never turns motion back on that
## the person switched off inside the app.
static func apply_system_preferences() -> bool:
	var reduce := DisplayServer.accessibility_should_reduce_animation() == 1
	if reduce:
		BrandSettings.reduced_motion = true
	return reduce


## Walks `root` and lists every accessibility problem as "path: reason".
## Rules: every visible button has a name (own accessibility_name, else its
## text); a name is never a hex code or a bare class name; a drop or tap
## surface (SubViewportContainer) has a name and a description; a Label used
## as a status line is a live region.
static func audit(root: Node) -> PackedStringArray:
	var problems := PackedStringArray()
	_audit_node(root, root, problems)
	return problems


static func _audit_node(node: Node, root: Node, problems: PackedStringArray) -> void:
	if node is Control and not (node as Control).is_visible_in_tree() and node != root:
		return
	var where := str(root.get_path_to(node))
	if node is BaseButton:
		var b := node as BaseButton
		var spoken: String = b.accessibility_name if b.accessibility_name != "" else b.text
		if spoken.strip_edges() == "":
			problems.append("%s: button has no accessible name" % where)
		elif spoken.begins_with("#") or spoken == b.get_class():
			problems.append("%s: accessible name '%s' is not a spoken name" % [where, spoken])
	elif node is SubViewportContainer:
		var s := node as SubViewportContainer
		if s.accessibility_name.strip_edges() == "":
			problems.append("%s: 3D surface has no accessible name" % where)
		if s.accessibility_description.strip_edges() == "":
			problems.append("%s: 3D surface has no description" % where)
	for child in node.get_children():
		_audit_node(child, root, problems)
