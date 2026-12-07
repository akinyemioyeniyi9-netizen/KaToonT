extends Control
## Boot screen. Phase 0 shows the PR-05 Kato assembly proof under the
## wordmark; replaced by the app shell in PR-11. The animated launch
## identity (LaunchScreen) plays over it on start.

## Set false to skip the launch identity (tests and tools).
@export var play_launch_identity := true

## Debug builds only: if this file exists, run the G07 benchmark on start and
## write user://bench_report.json. Place it with adb (Android debug build).
const BENCH_FLAG := "user://bench.flag"


func _ready() -> void:
	var label := $Label as Label
	label.text = "KaToonT"
	var proof := AssemblyProof.new()
	proof.name = "AssemblyProof"
	add_child(proof)
	move_child(proof, 0)
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	label.offset_top = Tokens.SPACE_4
	label.add_theme_font_size_override(&"font_size", Tokens.FONT_SIZE_SECTION)
	label.add_theme_color_override(&"font_color", Tokens.COLOR_BRAND_PAPER)
	if BrandFonts.display() != null:
		label.add_theme_font_override(&"font", BrandFonts.display())
	_add_device_checks(proof)
	if OS.is_debug_build() and FileAccess.file_exists(BENCH_FLAG):
		_start_device_bench(proof)
	if play_launch_identity:
		var launch := LaunchScreen.new()
		launch.name = "LaunchScreen"
		add_child(launch)


func _start_device_bench(proof: AssemblyProof) -> void:
	var runner := BenchRunner.new()
	runner.proof = proof
	add_child(runner)
	runner.finished.connect(func(report: Dictionary) -> void:
		var f := FileAccess.open("user://bench_report.json", FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(report))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BENCH_FLAG)))
	runner.start()


## Phase 0: a small button opens the device checks (export proof, benchmark).
func _add_device_checks(proof: AssemblyProof) -> void:
	var open := KuiButton.new()
	open.style = KuiButton.Style.SECONDARY
	open.text = "Checks"
	open.accessibility_name = "Device checks"
	open.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	open.offset_left = -96
	open.offset_top = Tokens.SPACE_4
	open.offset_right = -Tokens.SPACE_4
	add_child(open)
	open.pressed.connect(func() -> void:
		var panel := DeviceChecks.new()
		panel.proof = proof
		panel.closed.connect(panel.queue_free)
		add_child(panel))
