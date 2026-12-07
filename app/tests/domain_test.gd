extends GdUnitTestSuite

const FIXTURES := "res://../fixtures/projects/"


func _fixture(name: String) -> String:
	return FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../fixtures/projects/" + name))


func _project() -> Project:
	return Project.new("p1", "Test")


func _kato() -> Character:
	var c := Character.new("kato", "Kato")
	c.parts.append({"slot": "body", "part_id": "bean", "colour": "#FF6B5A"})
	return c


func test_fixture_loads_and_round_trips() -> void:
	var res := Project.from_json(_fixture("v1_basic.json"))
	assert_bool(res["ok"]).is_true()
	var p: Project = res["value"]
	assert_str(p.name).is_equal("Synthetic demo")
	assert_int(p.characters.size()).is_equal(1)
	var again := Project.from_json(p.to_json())
	assert_str((again["value"] as Project).to_json()).is_equal(p.to_json())


func test_future_schema_is_rejected_without_data_loss() -> void:
	var res := Project.from_json(_fixture("v999_future.json"))
	assert_bool(res["ok"]).is_false()
	assert_str(res["code"]).is_equal("future_version")


func test_malformed_inputs_are_rejected() -> void:
	var bad := [
		"not json", "[]", "{}",
		'{"schemaVersion":1,"id":"A B","name":"x","revision":0,"characters":[]}',
		'{"schemaVersion":1,"id":"p","name":"","revision":0,"characters":[]}',
		'{"schemaVersion":1,"id":"p","name":"x","revision":-1,"characters":[]}',
		'{"schemaVersion":1,"id":"p","name":"x","revision":0,"characters":{}}',
		'{"schemaVersion":1,"id":"p","name":"x","revision":0,"characters":[{"id":"c","name":"c","parts":[{"slot":"s","part_id":"p","colour":"nope"}]}]}',
		'{"schemaVersion":1,"id":"p","name":"x","revision":0,"characters":[{"id":"c","name":"c","parts":[]},{"id":"c","name":"d","parts":[]}]}',
		'{"schemaVersion":1,"id":"../x","name":"x","revision":0,"characters":[]}',
	]
	for text: String in bad:
		assert_bool(Project.from_json(text)["ok"]).is_false()


func test_non_finite_numbers_are_rejected() -> void:
	assert_bool(Validation.is_finite_number(INF)).is_false()
	assert_bool(Validation.is_finite_number(NAN)).is_false()
	assert_bool(Validation.is_finite_number(1.5)).is_true()
	assert_bool(Validation.as_int(2.0) == 2).is_true()
	assert_bool(Validation.as_int(2.5) == null).is_true()


func test_add_undo_redo_character() -> void:
	var bus := CommandBus.new(_project())
	assert_str(bus.execute(Commands.AddCharacter.new(_kato()))).is_empty()
	assert_int(bus.project.characters.size()).is_equal(1)
	assert_bool(bus.undo()).is_true()
	assert_int(bus.project.characters.size()).is_equal(0)
	assert_bool(bus.redo()).is_true()
	assert_int(bus.project.characters.size()).is_equal(1)


func test_rejected_command_changes_nothing_and_is_not_in_history() -> void:
	var bus := CommandBus.new(_project())
	bus.execute(Commands.AddCharacter.new(_kato()))
	var before := bus.project.to_json()
	assert_str(bus.execute(Commands.AddCharacter.new(_kato()))).is_not_empty()
	assert_str(bus.execute(Commands.SetPart.new("kato", {"slot": "hat", "part_id": "x", "colour": "zzzzzz"}))).is_not_empty()
	assert_str(bus.execute(Commands.SetPart.new("missing", {"slot": "hat", "part_id": "x", "colour": "#FFFFFF"}))).is_not_empty()
	assert_str(bus.execute(Commands.RenameProject.new("   "))).is_not_empty()
	assert_str(bus.project.to_json()).is_equal(before)
	assert_bool(bus.undo()).is_true()  # undoes the add only
	assert_bool(bus.can_undo()).is_false()


func test_recolour_part_and_undo_restores_exact_previous_state() -> void:
	var bus := CommandBus.new(_project())
	bus.execute(Commands.AddCharacter.new(_kato()))
	var before := (bus.project.characters["kato"] as Character).to_dict()
	bus.execute(Commands.SetPart.new("kato", {"slot": "body", "part_id": "bean", "colour": "#2DD4BF"}))
	bus.execute(Commands.SetPart.new("kato", {"slot": "hat", "part_id": "cap", "colour": "#FFB020"}))
	bus.undo()
	bus.undo()
	assert_dict((bus.project.characters["kato"] as Character).to_dict()).is_equal(before)


func test_new_edit_clears_redo() -> void:
	var bus := CommandBus.new(_project())
	bus.execute(Commands.RenameProject.new("One"))
	bus.undo()
	assert_bool(bus.can_redo()).is_true()
	bus.execute(Commands.RenameProject.new("Two"))
	assert_bool(bus.can_redo()).is_false()


func test_remove_character_is_undoable() -> void:
	var bus := CommandBus.new(_project())
	bus.execute(Commands.AddCharacter.new(_kato()))
	bus.execute(Commands.RemoveCharacter.new("kato"))
	assert_int(bus.project.characters.size()).is_equal(0)
	bus.undo()
	assert_bool(bus.project.characters.has("kato")).is_true()


func test_added_character_is_copied_not_shared() -> void:
	var bus := CommandBus.new(_project())
	var c := _kato()
	bus.execute(Commands.AddCharacter.new(c))
	c.name = "Changed outside"
	assert_str((bus.project.characters["kato"] as Character).name).is_equal("Kato")
