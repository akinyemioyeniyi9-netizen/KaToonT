class_name CommandBus
extends RefCounted
## Applies commands to a project with undo and redo (KAT-R06). A rejected
## command changes nothing (AC-F01.4) and is not added to history.

signal changed(committed: Project)

const MAX_HISTORY := 200

var project: Project
var _undo: Array[Command] = []
var _redo: Array[Command] = []


func _init(p_project: Project) -> void:
	project = p_project


## Returns "" on success or the rejection reason.
func execute(command: Command) -> String:
	var before := project.snapshot()
	var err := command.apply(project)
	if err != "":
		_restore(before)
		return err
	project.revision += 1
	_undo.append(command)
	if _undo.size() > MAX_HISTORY:
		_undo.pop_front()
	_redo.clear()
	changed.emit(project)
	return ""


func can_undo() -> bool:
	return not _undo.is_empty()


func can_redo() -> bool:
	return not _redo.is_empty()


func undo() -> bool:
	if _undo.is_empty():
		return false
	var command: Command = _undo.pop_back()
	command.undo(project)
	project.revision += 1
	_redo.append(command)
	changed.emit(project)
	return true


func redo() -> bool:
	if _redo.is_empty():
		return false
	var command: Command = _redo.pop_back()
	if command.apply(project) != "":
		return false
	project.revision += 1
	_undo.append(command)
	changed.emit(project)
	return true


func _restore(saved: Project) -> void:
	project.name = saved.name
	project.revision = saved.revision
	project.characters = saved.characters
	project.shapes = saved.shapes
	project.objects = saved.objects
