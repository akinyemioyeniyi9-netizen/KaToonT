class_name LaunchScreen
extends Control
## Animated launch identity (KAT-004 brand asset package).
##
## Plays the 3D logo launch animation exported from the Blender master
## (assets/brand/launch/KaToonT_Launch.glb) with its synthesised sting
## (silent when interface sound is off), then
## fades out and emits `finished`. Tap or click skips. With reduced motion the
## final pose shows at once, without the sting, and fades after a short hold.
## The boot splash (project settings) shows the same mark on the same ground,
## so the hand-over from the OS launch screen to this scene is seamless.

signal finished

const LAUNCH_GLB := "res://assets/brand/launch/KaToonT_Launch.glb"
const STING := "res://assets/brand/launch/KaToonT_Launch_Sting.ogg"
const ANIMATION := "launch"
const GROUND := Tokens.COLOR_LOGO_GROUND
const HOLD_SECONDS := 0.7
const FADE_SECONDS := 0.35
const LOGO_CENTRE := Vector3(0.0, 1.02, 0.0)
const CAMERA_FOV := 31.0
const CAMERA_FROM := 14.6
const CAMERA_TO := 12.6

var logo: Node3D
var animation_player: AnimationPlayer
var sting_player: AudioStreamPlayer
var camera: Camera3D
var _done := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = GROUND
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var container := SubViewportContainer.new()
	container.stretch = true
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	var viewport := SubViewport.new()
	viewport.transparent_bg = false
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.own_world_3d = true
	container.add_child(viewport)
	_build_stage(viewport)

	# Plays on the Interface bus at the interface level (KAT-004: on at 60 %).
	Sfx.ensure_buses()
	sting_player = AudioStreamPlayer.new()
	sting_player.stream = load(STING)
	sting_player.bus = &"Interface"
	sting_player.volume_db = linear_to_db(maxf(Sfx.interface_volume, 0.0001))
	add_child(sting_player)

	if BrandSettings.reduced_motion:
		_show_final_pose()
		get_tree().create_timer(HOLD_SECONDS * 2.0).timeout.connect(_finish)
	else:
		_play()


func _build_stage(viewport: SubViewport) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = GROUND
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Tokens.COLOR_LOGO_LIGHT_KEY
	sky_mat.sky_horizon_color = Tokens.COLOR_LOGO_SKY_HORIZON
	sky_mat.ground_horizon_color = Tokens.COLOR_LOGO_SKY_HORIZON
	sky_mat.ground_bottom_color = GROUND
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.45
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.1
	var world := WorldEnvironment.new()
	world.environment = env
	viewport.add_child(world)

	var key := DirectionalLight3D.new()
	key.light_color = Tokens.COLOR_LOGO_LIGHT_KEY
	key.light_energy = 2.2
	key.rotation_degrees = Vector3(-38.0, -32.0, 0.0)
	viewport.add_child(key)
	_add_omni(viewport, "RimMagenta", Vector3(5.0, 4.0, -3.0), Tokens.COLOR_LOGO_LIGHT_RIM_MAGENTA, 6.0)
	_add_omni(viewport, "RimBlue", Vector3(-5.5, 1.0, -3.0), Tokens.COLOR_LOGO_LIGHT_RIM_BLUE, 4.0)
	_add_omni(viewport, "Fill", Vector3(5.5, 0.5, 7.0), Tokens.COLOR_LOGO_LIGHT_FILL, 2.0)

	var scene: PackedScene = load(LAUNCH_GLB)
	logo = scene.instantiate()
	viewport.add_child(logo)
	animation_player = _find_animation_player(logo)

	camera = Camera3D.new()
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = CAMERA_FOV
	camera.position = LOGO_CENTRE + Vector3(0.0, 0.0, CAMERA_FROM)
	viewport.add_child(camera)
	camera.make_current()


func _add_omni(parent: Node, node_name: String, pos: Vector3, colour: Color, energy: float) -> void:
	var light := OmniLight3D.new()
	light.name = node_name
	light.position = pos
	light.light_color = colour
	light.light_energy = energy
	light.omni_range = 14.0
	parent.add_child(light)


static func _find_animation_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root
	for child in root.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null


func animation_length() -> float:
	if animation_player and animation_player.has_animation(ANIMATION):
		return animation_player.get_animation(ANIMATION).length
	return 0.0


func _play() -> void:
	if animation_player and animation_player.has_animation(ANIMATION):
		animation_player.play(ANIMATION)
		animation_player.animation_finished.connect(func(_n: StringName) -> void: _hold_then_finish())
	else:
		_hold_then_finish()
	if Sfx.enabled:
		sting_player.play()
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(camera, "position:z", LOGO_CENTRE.z + CAMERA_TO, maxf(animation_length(), 0.1))


func _show_final_pose() -> void:
	if animation_player and animation_player.has_animation(ANIMATION):
		animation_player.play(ANIMATION)
		animation_player.seek(animation_length(), true)
		animation_player.pause()
	camera.position.z = LOGO_CENTRE.z + CAMERA_TO


func _hold_then_finish() -> void:
	if is_inside_tree():
		get_tree().create_timer(HOLD_SECONDS).timeout.connect(_finish)


## Skips straight to the end (tap, click or any key).
func skip() -> void:
	if _done:
		return
	_show_final_pose()
	sting_player.stop()
	_finish()


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed):
		skip()
		accept_event()


func _finish() -> void:
	if _done:
		return
	_done = true
	if not is_inside_tree():
		finished.emit()
		return
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, FADE_SECONDS)
	tw.tween_callback(func() -> void:
		finished.emit()
		queue_free()
	)
