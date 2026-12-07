class_name DeviceChecks
extends PanelContainer
## Phase 0 device checks (gates G04 and G07): two buttons the Sponsor can tap on
## a real phone, with a plain PASS or FAIL line for each. It exists because the
## export proof and the frame-rate benchmark otherwise only run in CI on
## software rendering. Removed when the app shell arrives (PR-11).

signal closed

const BENCH_SECONDS := 20.0

var proof: AssemblyProof
var _status: Label
var _export_button: KuiButton
var _bench_button: KuiButton
var _busy := false


func _ready() -> void:
	theme_type_variation = &"KuiCard"
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(340, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", Tokens.SPACE_3)
	add_child(box)
	var title := Label.new()
	title.text = "Device checks"
	title.add_theme_font_size_override(&"font_size", Tokens.FONT_SIZE_SECTION)
	box.add_child(title)
	_export_button = _button("Run export proof (10 s movie)", _run_export)
	_bench_button = _button("Run benchmark (%d s)" % int(BENCH_SECONDS), _run_bench)
	var close := _button("Close", func() -> void: closed.emit())
	close.style = KuiButton.Style.SECONDARY
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.accessibility_live = AccessibilityServer.LIVE_POLITE
	_status.text = "Tap a check. Keep the app open until it says PASS or FAIL."
	for n: Control in [_export_button, _bench_button, _status, close]:
		box.add_child(n)


func _button(text: String, action: Callable) -> KuiButton:
	var b := KuiButton.new()
	b.text = text
	b.accessibility_name = text
	b.pressed.connect(action)
	return b


func _set_busy(busy: bool) -> void:
	_busy = busy
	_export_button.disabled = busy
	_bench_button.disabled = busy


func _run_export() -> void:
	if _busy:
		return
	_set_busy(true)
	_status.text = "Export proof running..."
	var renderer := MovieRenderer.new()
	add_child(renderer)
	renderer.progress.connect(func(done: int, total: int) -> void: _status.text = "Export proof: frame %d of %d" % [done, total])
	var sink := MovieExport.make_sink()
	var native := sink is NativeMp4Sink
	var path := "user://device_checks/proof.mp4"
	var res: Dictionary = await renderer.render(sink, path)
	renderer.queue_free()
	var bytes := 0
	if native and FileAccess.file_exists(path):
		bytes = FileAccess.open(path, FileAccess.READ).get_length()
	var ok: bool = res["ok"] and (bytes > 0 or not native)
	_status.text = "EXPORT: %s. %d frames in %.1f s. Encoder: %s. %s" % [
		"PASS" if ok else "FAIL", int(res["frames"]), float(res["seconds"]),
		"phone MP4 encoder, file %.1f MB" % (bytes / 1048576.0) if native else "NOT the phone encoder (PNG frames), so G04 is NOT proven",
		"" if ok else "Reason: " + String(res["error"])]
	_save("export", {"ok": ok, "native": native, "bytes": bytes, "result": res})
	_set_busy(false)


func _run_bench() -> void:
	if _busy or proof == null:
		return
	_set_busy(true)
	var runner := BenchRunner.new()
	runner.seconds = BENCH_SECONDS
	runner.proof = proof
	add_child(runner)
	_status.text = "Benchmark running for %d s: Kato is being dressed automatically." % int(BENCH_SECONDS)
	runner.start()
	var report: Dictionary = await runner.finished
	runner.queue_free()
	var capable := FrameStats.meets_target(report, "capable")
	var lower := FrameStats.meets_target(report, "lower")
	_status.text = "BENCH: median %.1f ms, p95 %.1f ms, p99 %.1f ms, %d janky frames. Top phones (needs 16.7 ms): %s. Older phones (needs 33.3 ms): %s. %s, %s." % [
		report["median_ms"], report["p95_ms"], report["p99_ms"], report["jank_frames"],
		"PASS" if capable else "FAIL", "PASS" if lower else "FAIL", report["device"], report["renderer"]]
	_save("bench", report)
	_set_busy(false)


func _save(kind: String, data: Dictionary) -> void:
	var f := FileAccess.open("user://device_checks/%s.json" % kind, FileAccess.WRITE)
	if f == null:
		DirAccess.make_dir_recursive_absolute("user://device_checks")
		f = FileAccess.open("user://device_checks/%s.json" % kind, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data))
