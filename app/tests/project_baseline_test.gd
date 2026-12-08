extends GdUnitTestSuite
## Baseline checks for the Phase 0 project settings and boot scene.
## Proves the GdUnit4 headless pipeline works end to end (KAT-005 PR-02).


func test_main_scene_home_names_the_app() -> void:
	var scene: PackedScene = load("res://src/main.tscn")
	assert_object(scene).is_not_null()
	var main: Control = auto_free(scene.instantiate())
	main.play_launch_identity = false
	add_child(main)
	await get_tree().process_frame
	var shell: AppShell = main.get_node("AppShell")
	# Creative Hub V2 follows the Sponsor's images (no wordmark on Home); the app
	# name is the home screen's accessible name, and the launch screen keeps the logo.
	var home: Control = shell._screens[AppShell.HOME]
	assert_str(home.accessibility_name).is_equal("KaToonT")


func test_uses_mobile_renderer() -> void:
	assert_str(ProjectSettings.get_setting("rendering/renderer/rendering_method")).is_equal("mobile")


func test_fallback_locale_is_british_english() -> void:
	assert_str(ProjectSettings.get_setting("internationalization/locale/fallback")).is_equal("en_GB")


func test_main_scene_is_boot_screen() -> void:
	assert_str(ProjectSettings.get_setting("application/run/main_scene")).is_equal("res://src/main.tscn")
