class_name KatoView
extends Node3D
## Kato on the stage: a projection of a domain Character (ADR-004), never
## saved itself. Loads the pipeline GLB, swaps its glTF materials for the
## KaToonT plush, eye and candy materials, adds shell fur, attaches hats to
## the hat socket and plays the behaviour clips. Everything Kato-specific is
## read from the manifest, so a replacement character drops in the same way.

signal behaviour_finished(name: StringName)

const PLUSH_SHADER := preload("res://src/stage/plush.gdshader")
const SHELL_SHADER := preload("res://src/stage/plush_shell.gdshader")
const BODY_MESH := &"Kato_Body"
## Fur shells per device tier (KAT-003 s5.1): Tier A 8, Tier B 4, distant 0.
const SHELLS_TIER_A := 8
const SHELLS_TIER_B := 4
const WAVE_QUIET := &"wave_quiet"

var catalog: PartCatalog
var skeleton: Skeleton3D
var anim: AnimationPlayer
var face: KatoFace
var voice: AudioStreamPlayer3D
var hat_root: Node3D  ## follows the hat socket; the hat part is its child
var hat_id := ""
var body_colour := Tokens.COLOR_BRAND_CORAL
var shells := SHELLS_TIER_A

var _model: Node3D
var _plush: Array[ShaderMaterial] = []  ## every material tinted by body colour
var _slot_roots: Dictionary = {}  ## slot -> Node3D at the slot's socket
var _slot_parts: Dictionary = {}  ## slot -> part id showing ('' when empty)
var _slot_main: Dictionary = {}  ## slot -> Array of tinted materials
var _squash: Spring = Spring.from_token(&"spring.bounce", 1.0)
var _pulse: Spring = Spring.from_token(&"spring.bounce", 1.0)


func _init(p_catalog: PartCatalog = null, p_shells: int = SHELLS_TIER_A) -> void:
	catalog = p_catalog if p_catalog != null else PartCatalog.load_default()
	shells = p_shells


func _ready() -> void:
	var path: String = catalog.character.get("file", "res://assets/characters/kato/kato.glb")
	_model = (load(path) as PackedScene).instantiate()
	add_child(_model)
	skeleton = _model.find_child("Skeleton3D", true, false)
	anim = _model.find_child("AnimationPlayer", true, false)
	_apply_materials()
	face = KatoFace.new()
	face.name = "KatoFace"
	skeleton.add_child(face)
	voice = Sfx.make_stage_voice()
	voice.name = "Voice"
	add_child(voice)
	voice.position = Vector3(0, 1.4, 0)
	_attach_socket()
	if anim.has_animation(&"idle"):
		anim.get_animation(&"idle").loop_mode = Animation.LOOP_LINEAR
	anim.animation_finished.connect(_on_clip_finished)
	start_idle()


# ------------------------------------------------------------- materials --

func _plush_material(source: BaseMaterial3D, with_shells: bool, density: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PLUSH_SHADER
	m.resource_name = source.resource_name
	var ao: Texture2D = source.ao_texture
	if ao != null:
		m.set_shader_parameter(&"ao_map", ao)
		m.set_shader_parameter(&"ao_strength", 1.0)
	m.set_shader_parameter(&"fuzz_scale", density * 0.8)
	_plush.append(m)
	var prev: Material = m
	if with_shells:
		for i in shells:
			var s := ShaderMaterial.new()
			s.shader = SHELL_SHADER
			s.resource_name = "%s_shell%d" % [source.resource_name, i]
			s.set_shader_parameter(&"shell_t", float(i + 1) / shells)
			s.set_shader_parameter(&"density", density)
			if ao != null:
				s.set_shader_parameter(&"ao_map", ao)
				s.set_shader_parameter(&"ao_strength", 1.0)
			_plush.append(s)
			prev.next_pass = s
			prev = s
	return m


static func _candy(colour: Color, roughness: float = 0.3) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = roughness
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.06
	m.rim_enabled = true
	m.rim = 0.25
	m.rim_tint = 0.6
	return m


func _apply_materials() -> void:
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if src == null:
				continue
			var mat: Material = null
			match src.resource_name:
				"kato_plush":
					mat = _plush_material(src, true, 1400.0)
				"kato_plush_soft":
					var fur := not mi.name.begins_with("Kato_Lid")
					mat = _plush_material(src, fur, 420.0)
				"kato_felt", "kato_inner_ear", "kato_blush":
					var felt := _plush_material(src, false, 500.0)
					felt.set_shader_parameter(&"albedo", src.albedo_color)
					mat = felt
				"kato_eye":
					var eye := src.duplicate() as StandardMaterial3D
					eye.roughness = 0.04
					eye.metallic_specular = 0.7
					eye.clearcoat_enabled = true
					eye.clearcoat = 1.0
					eye.clearcoat_roughness = 0.02
					mat = eye
				"kato_accent", "kato_mouth":
					mat = _candy(src.albedo_color, 0.4)
			if mat != null:
				mi.set_surface_override_material(s, mat)
	set_body_colour(body_colour)


func set_body_colour(c: Color) -> void:
	body_colour = c
	for m in _plush:
		m.set_shader_parameter(&"albedo", c)
		m.set_shader_parameter(&"sheen_color", c.lightened(0.55))


func set_rim_colour(c: Color) -> void:
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		for s in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(s)
			while m is ShaderMaterial:
				(m as ShaderMaterial).set_shader_parameter(&"rim_color", c)
				m = m.next_pass


func triangle_count() -> int:
	var total := 0
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			total += idx.size() / 3 if idx.size() > 0 else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return total


# ------------------------------------------------------------------- hats --

func _attach_socket() -> void:
	# One BoneAttachment3D per slot in the manifest. Parts are modelled upright
	# with their origin at the socket, so each root cancels the socket's rest tilt.
	var sockets: Dictionary = catalog.character.get("sockets", {"hat": "hat_socket"})
	for slot: String in sockets:
		var socket_name: String = sockets[slot]
		var idx := skeleton.find_bone(socket_name)
		if idx == -1:
			continue
		var att := BoneAttachment3D.new()
		att.name = slot.capitalize() + "Socket"
		att.bone_name = socket_name
		skeleton.add_child(att)
		var root := Node3D.new()
		root.name = slot.capitalize()
		att.add_child(root)
		var rest := skeleton.get_bone_global_rest(idx).basis.orthonormalized()
		var tilt := Basis(Quaternion(Vector3.UP, rest.y.normalized()))
		root.basis = rest.inverse() * tilt
		_slot_roots[slot] = root
		_slot_parts[slot] = ""
		_slot_main[slot] = []
	hat_root = _slot_roots["hat"]


func hat_socket_position() -> Vector3:
	return hat_root.global_position


## Shows `part_id` (or nothing for "") in the hat slot. Pure projection.
func set_hat(part_id: String, colour: Color = Color.WHITE) -> void:
	set_slot_part("hat", part_id, colour)
	hat_id = part_id


## The part showing in `slot` ("" when empty).
func slot_part(slot: String) -> String:
	return _slot_parts.get(slot, "")


func slot_root(slot: String) -> Node3D:
	return _slot_roots.get(slot)


## Shows `part_id` (or nothing for "") in `slot`, tinted `colour`. Materials
## named "*_candy" take the tint, "*_gold" and "*_gem" keep their own look.
func set_slot_part(slot: String, part_id: String, colour: Color = Color.WHITE) -> void:
	if not _slot_roots.has(slot):
		return
	if part_id == _slot_parts[slot]:
		_tint_slot(slot, colour)
		return
	var root: Node3D = _slot_roots[slot]
	for c in root.get_children():
		root.remove_child(c)
		c.queue_free()
	var main: Array = []
	_slot_main[slot] = main
	_slot_parts[slot] = part_id
	if part_id == "":
		return
	var spec := catalog.part(slot, part_id)
	if spec.is_empty():
		_slot_parts[slot] = ""
		return
	var node: Node3D = (load(spec["file"]) as PackedScene).instantiate()
	node.name = part_id
	root.add_child(node)
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s) as BaseMaterial3D
			if src == null:
				continue
			var m: StandardMaterial3D
			var mat_name := src.resource_name
			if mat_name.ends_with("_gold"):
				m = _candy(src.albedo_color, 0.25)
				m.metallic = 1.0
			elif mat_name.ends_with("_gem"):
				m = _candy(src.albedo_color, 0.06)
			else:
				m = _candy(src.albedo_color, 0.3)
			if mat_name.ends_with("_candy"):
				main.append(m)
			mi.set_surface_override_material(s, m)
	_tint_slot(slot, colour)


## Size and turn of the part in `slot` (the permitted transforms, KAT-F01).
func _apply_transform(slot: String, scale_pct: int, yaw_deg: int) -> void:
	var root: Node3D = _slot_roots[slot]
	if not root.has_meta(&"base_basis"):
		root.set_meta(&"base_basis", root.basis)
	var base: Basis = root.get_meta(&"base_basis")
	root.basis = base * Basis(Vector3.UP, deg_to_rad(yaw_deg)) * Basis.from_scale(Vector3.ONE * scale_pct / 100.0)


func _tint_slot(slot: String, colour: Color) -> void:
	for m: StandardMaterial3D in _slot_main.get(slot, []):
		m.albedo_color = colour


## Applies a Character from the project: body colour and every slot's part.
func apply_character(c: Character) -> void:
	var shown := {}
	for p: Dictionary in c.parts:
		if p["slot"] == "body":
			set_body_colour(PartCatalog.colour_of(p["colour"]))
		else:
			shown[p["slot"]] = p
	for slot: String in _slot_roots:
		if shown.has(slot):
			var p: Dictionary = shown[slot]
			set_slot_part(slot, p["part_id"], PartCatalog.colour_of(p["colour"]))
			_apply_transform(slot, int(p.get("scale_pct", 100)), int(p.get("yaw_deg", 0)))
		else:
			set_slot_part(slot, "")
	hat_id = slot_part("hat")


# ------------------------------------------------------------- behaviours --

func start_idle() -> void:
	if BrandSettings.reduced_motion:
		anim.stop()
		skeleton.reset_bone_poses()
		return
	anim.play(&"idle", 0.25)


## kato.react: tapped. Reduced motion: a small scale pulse instead.
func react() -> void:
	_play(&"react")


## kato.land: something landed on Kato (a hat), or Kato landed.
func land() -> void:
	_play(&"land")


## kato.wave (Say hello): a 1.5 s layered wave. With `viewer` (the camera's
## position) his eyes find you and he blinks. Reduced motion plays the quiet
## twin clip instead: no squat or bounce, a gentle raise and a short wave.
func wave(viewer: Variant = null) -> void:
	if viewer is Vector3:
		face.greet(viewer)
	if BrandSettings.reduced_motion:
		anim.play(WAVE_QUIET, 0.15)
		return
	anim.play(&"wave", 0.12)


func _play(clip: StringName) -> void:
	if BrandSettings.reduced_motion:
		_pulse.snap_to(1.0)
		_pulse.velocity = 1.2
		set_process(true)
		behaviour_finished.emit.call_deferred(clip)
		return
	anim.play(clip, 0.08)


## Squash the hat as it lands (fx.land on the part itself).
func squash_hat() -> void:
	if BrandSettings.reduced_motion:
		return
	_squash.snap_to(0.78)
	_squash.target = 1.0
	set_process(true)


func _on_clip_finished(clip: StringName) -> void:
	if clip != &"idle":
		behaviour_finished.emit(&"wave" if clip == WAVE_QUIET else clip)
		start_idle()


func _process(delta: float) -> void:
	var s := _squash.step(delta)
	hat_root.scale = Vector3(1.0 / sqrt(maxf(0.3, s)), s, 1.0 / sqrt(maxf(0.3, s)))
	_pulse.target = 1.0
	var p := _pulse.step(delta)
	_model.scale = Vector3.ONE * clampf(p, 0.96, 1.04)
	if _squash.is_settled() and _pulse.is_settled():
		hat_root.scale = Vector3.ONE
		_model.scale = Vector3.ONE
		set_process(false)
