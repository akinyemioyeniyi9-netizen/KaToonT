class_name BenchRunner
extends Node
## Performance benchmark for gate G07. Drives the assembly proof (hats on and
## off, colours, taps), records frame times, and writes a JSON report with the
## evidence-schema fields (device, OS, renderer, engine). It measures; it does
## not judge: PASS or FAIL is decided from the report by a person against the
## agreed thresholds. Desktop and CI numbers are software-rendered and are NOT
## device evidence.

signal finished(report: Dictionary)

@export var seconds := 20.0
@export var proof: AssemblyProof

var _frame_ms := PackedFloat64Array()
var _elapsed := 0.0
var _last_action := 0.0
var _step := 0
var _peak_mem := 0.0
var _running := false


func start() -> void:
	_running = true
	set_process(true)


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	if not _running:
		return
	_elapsed += delta
	_frame_ms.append(delta * 1000.0)
	_peak_mem = maxf(_peak_mem, float(OS.get_static_memory_usage()))
	if proof != null and _elapsed - _last_action >= 0.5:
		_last_action = _elapsed
		_act()
	if _elapsed >= seconds:
		_running = false
		set_process(false)
		finished.emit(report())


func _act() -> void:
	var hats := proof.catalog.parts_in("hat")
	var colours := proof.catalog.colours
	match _step % 3:
		0:
			proof.put_on(hats[(_step / 3) % hats.size()])
		1:
			proof.set_body_colour(colours[(_step / 3) % colours.size()])
		2:
			proof.tap_kato()
	_step += 1


func report() -> Dictionary:
	var out := FrameStats.summarise(_frame_ms)
	out["schemaVersion"] = 1
	out["seconds"] = snappedf(_elapsed, 0.1)
	out["actions"] = _step
	out["peak_static_memory_mb"] = snappedf(_peak_mem / 1048576.0, 0.1)
	out["device"] = OS.get_model_name()
	out["os"] = "%s %s" % [OS.get_name(), OS.get_version()]
	out["renderer"] = RenderingServer.get_current_rendering_method()
	out["gpu"] = RenderingServer.get_video_adapter_name()
	out["engine"] = Engine.get_version_info().get("string", "")
	out["viewport"] = "%dx%d" % [get_viewport().size.x, get_viewport().size.y]
	out["gate_target_note"] = "G07: p95 <= 16.7 ms (capable tier), <= 33.3 ms (lower tier)"
	return out
