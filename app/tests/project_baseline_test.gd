extends GdUnitTestSuite
## Baseline checks for the Phase 0 project settings and boot scene.
## Proves the GdUnit4 headless pipeline works end to end (KAT-005 PR-02).


func test_main_scene_shows_wordmark_text() -> void:
	var scene: PackedScene = load("res://src/main.tscn")
	assert_object(scene).is_not_null()
	var main: Control = auto_free(scene.instantiate())
	add_child(main)
	await get_tree().process_frame
	assert_str((main.get_node("Label") as Label).text).is_equal("KaToonT")


func test_uses_mobile_renderer() -> void:
	assert_str(ProjectSettings.get_setting("rendering/renderer/rendering_method")).is_equal("mobile")


func test_fallback_locale_is_british_english() -> void:
	assert_str(ProjectSettings.get_setting("internationalization/locale/fallback")).is_equal("en_GB")


func test_main_scene_is_boot_screen() -> void:
	assert_str(ProjectSettings.get_setting("application/run/main_scene")).is_equal("res://src/main.tscn")
