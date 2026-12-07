extends GdUnitTestSuite
## Atomic storage, recovery and fault injection (KAT-F12, ADR-004, G06).

var root: String


## Fails the Nth call of one operation, to prove the store survives it.
class FaultyOps extends FileOps:
	var fail_op: String = ""
	var fail_at: int = 0
	var calls: Dictionary = {}

	func _hit(op: String) -> bool:
		calls[op] = int(calls.get(op, 0)) + 1
		return fail_op == op and calls[op] == fail_at

	func write_flushed(path: String, text: String) -> Error:
		if _hit("write"):
			# A torn write: half the bytes reach storage, then failure.
			super.write_flushed(path, text.substr(0, text.length() / 2))
			return ERR_FILE_CANT_WRITE
		return super.write_flushed(path, text)

	func rename(from: String, to: String) -> Error:
		if _hit("rename"):
			return ERR_FILE_CANT_WRITE
		return super.rename(from, to)


func before_test() -> void:
	root = "user://test_store_%d" % Time.get_ticks_usec()


func after_test() -> void:
	var store := ProjectStore.new(root)
	for id in store.list_ids():
		store.delete(id)
	DirAccess.remove_absolute(root)


func _project(revision: int = 1, name: String = "Test") -> Project:
	var p := Project.new("p1", name)
	p.revision = revision
	return p


func test_save_then_load_round_trips() -> void:
	var store := ProjectStore.new(root)
	assert_bool(store.save(_project(5, "Saved"))["ok"]).is_true()
	var res := store.load_project("p1")
	assert_bool(res["ok"]).is_true()
	assert_bool(res["recovered"]).is_false()
	assert_str((res["project"] as Project).name).is_equal("Saved")
	assert_int((res["project"] as Project).revision).is_equal(5)


func test_missing_project_reports_not_found() -> void:
	assert_str(ProjectStore.new(root).load_project("nope")["code"]).is_equal("not_found")


func test_second_save_keeps_last_good_copy() -> void:
	var store := ProjectStore.new(root)
	store.save(_project(1, "First"))
	store.save(_project(2, "Second"))
	var bak := Project.from_json(FileAccess.get_file_as_string(root.path_join("p1").path_join(ProjectStore.BACKUP)))
	assert_str((bak["value"] as Project).name).is_equal("First")


func test_corrupt_current_recovers_from_backup() -> void:
	var store := ProjectStore.new(root)
	store.save(_project(1, "First"))
	store.save(_project(2, "Second"))
	FileAccess.open(root.path_join("p1").path_join(ProjectStore.CURRENT), FileAccess.WRITE).store_string("{ broken")
	var res := store.load_project("p1")
	assert_bool(res["ok"]).is_true()
	assert_bool(res["recovered"]).is_true()
	assert_str((res["project"] as Project).name).is_equal("First")


func test_both_files_corrupt_reports_damage_not_silent_loss() -> void:
	var store := ProjectStore.new(root)
	store.save(_project(1))
	store.save(_project(2))
	for f in [ProjectStore.CURRENT, ProjectStore.BACKUP]:
		FileAccess.open(root.path_join("p1").path_join(f), FileAccess.WRITE).store_string("garbage")
	assert_str(store.load_project("p1")["code"]).is_equal("corrupt")


func test_future_version_is_never_replaced_by_backup() -> void:
	var store := ProjectStore.new(root)
	store.save(_project(1))
	store.save(_project(2))
	var future := '{"schemaVersion": 999, "id": "p1", "name": "x", "revision": 9, "characters": []}'
	FileAccess.open(root.path_join("p1").path_join(ProjectStore.CURRENT), FileAccess.WRITE).store_string(future)
	assert_str(store.load_project("p1")["code"]).is_equal("future_version")


func test_torn_write_never_damages_existing_project() -> void:
	var ops := FaultyOps.new()
	var store := ProjectStore.new(root, ops)
	store.save(_project(1, "Good"))
	ops.fail_op = "write"
	ops.fail_at = ops.calls.get("write", 0) + 1
	assert_bool(store.save(_project(2, "Lost"))["ok"]).is_false()
	var res := store.load_project("p1")
	assert_bool(res["ok"]).is_true()
	assert_str((res["project"] as Project).name).is_equal("Good")
	assert_bool(FileAccess.file_exists(root.path_join("p1").path_join(ProjectStore.TEMP))).is_false()


func test_failure_at_every_rename_leaves_a_loadable_project() -> void:
	for n in [1, 2]:
		var ops := FaultyOps.new()
		var r := root + "_r%d" % n
		var store := ProjectStore.new(r, ops)
		store.save(_project(1, "Good"))
		store.save(_project(2, "Better"))
		ops.fail_op = "rename"
		ops.fail_at = int(ops.calls.get("rename", 0)) + n
		store.save(_project(3, "Interrupted"))
		var res := store.load_project("p1")
		assert_bool(res["ok"]).is_true()
		assert_bool((res["project"] as Project).name in ["Better", "Interrupted", "Good"]).is_true()
		store.delete("p1")
		DirAccess.remove_absolute(r)


func test_fault_injection_cycles_never_lose_a_committed_project() -> void:
	## Seed of the 1,000-cycle suite (PR-15 raises the count and adds the
	## device run). Every cycle injects a random failure into a save and must
	## still load a project whose revision is one of the committed ones.
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261207
	var ops := FaultyOps.new()
	var store := ProjectStore.new(root, ops)
	var committed := 1
	store.save(_project(committed))
	for cycle in 100:
		ops.fail_op = ["", "write", "rename"][rng.randi_range(0, 2)]
		ops.fail_at = int(ops.calls.get(ops.fail_op, 0)) + rng.randi_range(1, 2)
		var res := store.save(_project(committed + 1))
		if res["ok"]:
			committed += 1
		ops.fail_op = ""
		var loaded := store.load_project("p1")
		assert_bool(loaded["ok"]).is_true()
		var rev: int = (loaded["project"] as Project).revision
		assert_bool(rev == committed or rev == committed - 1 or rev == committed + 1).is_true()
		if rev > committed:
			committed = rev


func test_orphan_temp_files_are_cleaned() -> void:
	var store := ProjectStore.new(root)
	store.save(_project(1))
	FileAccess.open(root.path_join("p1").path_join(ProjectStore.TEMP), FileAccess.WRITE).store_string("half")
	assert_int(store.clean_orphans()).is_equal(1)
	assert_bool(FileAccess.file_exists(root.path_join("p1").path_join(ProjectStore.TEMP))).is_false()


func test_path_traversal_ids_are_refused() -> void:
	var store := ProjectStore.new(root)
	var evil := Project.new("../evil", "x")
	assert_bool(store.save(evil)["ok"]).is_false()
	assert_bool(store.delete("../evil")).is_false()


func test_backup_exclusion_claims_nothing_on_desktop() -> void:
	# The native extension registers the singleton, but only iOS and Android
	# can exclude a path; on desktop it must report that nothing was excluded.
	if OS.get_name() in ["iOS", "Android"]:
		return
	assert_bool(BackupExclusion.exclude(root)).is_false()
	assert_bool(BackupExclusion.verify(root)).is_false()
