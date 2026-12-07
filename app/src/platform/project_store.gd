class_name ProjectStore
extends RefCounted
## Atomic, recoverable project storage (ADR-004, KAT-F12).
##
## Layout: <root>/<project id>/project.json (current), project.bak.json (last
## verified good), project.tmp.json (in-flight, never trusted).
## Save: write tmp, flush, re-read and validate it, move current to .bak, then
## rename tmp over current. A crash at any step leaves a loadable file.
## Load: current if valid, else .bak, else a reported failure. Nothing is ever
## overwritten with unvalidated data.

const CURRENT := "project.json"
const BACKUP := "project.bak.json"
const TEMP := "project.tmp.json"

var root: String
var ops: FileOps


func _init(p_root: String, p_ops: FileOps = null) -> void:
	root = p_root
	ops = p_ops if p_ops != null else FileOps.new()


func project_dir(id: String) -> String:
	return root.path_join(id)


## Returns {"ok": bool, "error": String}. On failure the previous files remain.
func save(project: Project) -> Dictionary:
	if not Validation.is_valid_id(project.id):
		return {"ok": false, "error": "invalid project id"}
	var dir := project_dir(project.id)
	var err := ops.make_dir(dir)
	if err != OK:
		return {"ok": false, "error": "cannot create folder (%d)" % err}
	BackupExclusion.exclude(root)

	var tmp := dir.path_join(TEMP)
	var current := dir.path_join(CURRENT)
	var backup := dir.path_join(BACKUP)
	var text := project.to_json()

	err = ops.write_flushed(tmp, text)
	if err != OK:
		ops.remove(tmp)
		return {"ok": false, "error": "write failed (%d)" % err}
	# Validate what actually reached storage before it can replace anything.
	var check := Project.from_json(ops.read_text(tmp))
	if not check["ok"] or (check["value"] as Project).to_json() != text:
		ops.remove(tmp)
		return {"ok": false, "error": "verification failed"}

	if ops.exists(current):
		if ops.exists(backup):
			ops.remove(backup)
		err = ops.rename(current, backup)
		if err != OK:
			ops.remove(tmp)
			return {"ok": false, "error": "cannot keep last good copy (%d)" % err}
	err = ops.rename(tmp, current)
	if err != OK:
		# Put the last good file back so the project is never left without one.
		if ops.exists(backup) and not ops.exists(current):
			ops.rename(backup, current)
		ops.remove(tmp)
		return {"ok": false, "error": "cannot publish (%d)" % err}
	return {"ok": true, "error": ""}


## Returns {"ok", "project", "recovered": bool, "error", "code"}.
## code: "" | "not_found" | "future_version" | "corrupt".
func load_project(id: String) -> Dictionary:
	var dir := project_dir(id)
	if not ops.exists(dir.path_join(CURRENT)) and not ops.exists(dir.path_join(BACKUP)):
		return _fail("project not found", "not_found")
	var res := Project.from_json(ops.read_text(dir.path_join(CURRENT)))
	if res["ok"]:
		return {"ok": true, "project": res["value"], "recovered": false, "error": "", "code": ""}
	if res["code"] == "future_version":
		return _fail(res["error"], "future_version")  # never fall back over newer data
	var fallback := Project.from_json(ops.read_text(dir.path_join(BACKUP)))
	if fallback["ok"]:
		return {"ok": true, "project": fallback["value"], "recovered": true, "error": "", "code": ""}
	return _fail("project is damaged and no good copy exists", "corrupt")


## Removes orphaned temp files left by an interrupted save. Returns the count.
func clean_orphans() -> int:
	var removed := 0
	if not ops.exists(root) and DirAccess.open(root) == null:
		return 0
	var root_dir := DirAccess.open(root)
	if root_dir == null:
		return 0
	for sub in root_dir.get_directories():
		var tmp := root.path_join(sub).path_join(TEMP)
		if ops.exists(tmp):
			ops.remove(tmp)
			removed += 1
	return removed


func list_ids() -> PackedStringArray:
	var out := PackedStringArray()
	var d := DirAccess.open(root)
	if d == null:
		return out
	for sub in d.get_directories():
		if Validation.is_valid_id(sub):
			out.append(sub)
	return out


func delete(id: String) -> bool:
	if not Validation.is_valid_id(id):
		return false
	var dir := project_dir(id)
	for f in ops.list_files(dir):
		ops.remove(dir.path_join(f))
	return ops.remove(dir) == OK


func _fail(message: String, code: String) -> Dictionary:
	return {"ok": false, "project": null, "recovered": false, "error": message, "code": code}
