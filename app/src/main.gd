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
	$Label.queue_free()  # the wordmark now lives on the Home screen
	var shell := AppShell.new()
	shell.name = "AppShell"
	add_child(shell)
	move_child(shell, 0)
	if OS.is_debug_build() and FileAccess.file_exists(BENCH_FLAG):
		shell.go(AppShell.CHECKS)
		_start_device_bench(shell.proof)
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
