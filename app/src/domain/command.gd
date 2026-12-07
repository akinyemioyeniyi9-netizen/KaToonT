class_name Command
extends RefCounted
## One undoable edit. `apply` validates and mutates; on failure it must leave
## the project untouched and return a non-empty error. `undo` restores exactly
## the state before `apply`.

var label: String = "edit"


func apply(_project: Project) -> String:
	return "not implemented"


func undo(_project: Project) -> void:
	pass
