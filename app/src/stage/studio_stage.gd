class_name StudioStage
extends Node3D
## The 3D stage for the proof, lit with one mood, "warm studio" (KAT-004
## lighting): a warm soft key with shadows, a cool fill from the sky, a rim
## tinted in the mode colour, AgX tone mapping and gentle glow. Grounding comes
## from the baked AO on Kato and a soft contact shadow under him. LightmapGI
## for full environments arrives with PR-22.

var kato: KatoView
var camera: Camera3D
var key: DirectionalLight3D
var rim: OmniLight3D
var contact: MeshInstance3D

const KATO_CENTRE := Vector3(0, 1.15, 0)


## The point the camera looks at; the Object Studio lowers it for small things.
var focus := KATO_CENTRE
var with_kato := true
## 1 for Kato; the Object Studio brings the camera closer for small objects.
var zoom := 1.0


func _init(p_kato: KatoView = null, p_with_kato := true) -> void:
	with_kato = p_with_kato
	kato = p_kato if p_kato != null else (KatoView.new() if p_with_kato else null)


func _ready() -> void:
	_build_environment()
	_build_lights()
	_build_floor()
	if with_kato:
		add_child(kato)
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 34.0
	add_child(camera)
	_set_orbit(orbit_deg)
	camera.current = true
	if with_kato:
		kato.set_rim_colour(BrandSettings.mode_colour())


func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Tokens.COLOR_STAGE_SKY_TOP
	sky_mat.sky_horizon_color = Tokens.COLOR_STAGE_SKY_HORIZON
	sky_mat.ground_horizon_color = Tokens.COLOR_STAGE_GROUND_HORIZON
	sky_mat.ground_bottom_color = Tokens.COLOR_BRAND_INK
	sky_mat.sun_angle_max = 1.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Tokens.COLOR_BRAND_INK
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_lights() -> void:
	key = DirectionalLight3D.new()
	key.name = "Key"
	key.light_color = Tokens.COLOR_STAGE_KEY_LIGHT
	key.light_energy = 1.7
	key.shadow_enabled = true
	key.shadow_blur = 2.5
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 14.0
	add_child(key)
	key.rotation_degrees = Vector3(-42, -38, 0)
	var fill := DirectionalLight3D.new()
	fill.name = "Fill"
	fill.light_color = Tokens.COLOR_STAGE_FILL_LIGHT
	fill.light_energy = 0.35
	add_child(fill)
	fill.rotation_degrees = Vector3(-12, 120, 0)
	rim = OmniLight3D.new()
	rim.name = "Rim"
	rim.light_color = BrandSettings.mode_colour()
	rim.light_energy = 3.0
	rim.omni_range = 6.0
	rim.position = Vector3(-1.6, 2.6, -2.2)
	add_child(rim)


func _build_floor() -> void:
	# A soft candy plinth for Kato to stand on.
	var plinth := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.7
	cyl.bottom_radius = 1.8
	cyl.height = 0.24
	cyl.radial_segments = 64
	plinth.mesh = cyl
	plinth.position = Vector3(0, -0.12, 0)
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Tokens.COLOR_STAGE_PLINTH
	pm.roughness = 0.45
	pm.clearcoat_enabled = true
	pm.clearcoat = 0.6
	pm.clearcoat_roughness = 0.25
	pm.rim_enabled = true
	pm.rim = 0.3
	plinth.material_override = pm
	add_child(plinth)
	# Soft contact shadow (KAT-004: contact shadows ground every object).
	contact = MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(2.2, 1.7)
	contact.mesh = quad
	contact.position = Vector3(0, 0.004, 0.02)
	var grad := Gradient.new()
	var shade := Tokens.COLOR_STAGE_CONTACT_SHADOW
	shade.a = 0.6
	grad.set_color(0, shade)
	shade.a = 0.0
	grad.set_color(1, shade)
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 128
	tex.height = 128
	var cm := StandardMaterial3D.new()
	cm.albedo_texture = tex
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	contact.material_override = cm
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(contact)


## Camera yaw round Kato in degrees: 0 front, 90 Kato's left side, 180 rear.
var orbit_deg := 0.0
var _orbit_tween: Tween


## Moves the camera round Kato (an eased glide, or a cut with Reduce Motion).
func orbit_to(deg: float) -> void:
	if _orbit_tween != null:
		_orbit_tween.kill()
	if BrandSettings.reduced_motion or not is_inside_tree():
		_set_orbit(deg)
		return
	_orbit_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_orbit_tween.tween_method(_set_orbit, orbit_deg, deg, 0.45)


func _set_orbit(deg: float) -> void:
	orbit_deg = deg
	var offset := (Vector3(0.8, 0.75, 6.6) * zoom).rotated(Vector3.UP, deg_to_rad(deg))
	camera.position = focus + offset
	camera.look_at(focus + Vector3(0, 0.05, 0))


## Screen position of a world point, in this stage's viewport.
func to_screen(p: Vector3) -> Vector2:
	return camera.unproject_position(p)


## Approximate screen rectangle covering Kato, for taps and drops.
func kato_screen_rect() -> Rect2:
	var pts := [Vector3(-0.85, 0, 0), Vector3(0.85, 0, 0), Vector3(-0.7, 2.45, 0), Vector3(0.7, 2.45, 0)]
	var r := Rect2(to_screen(pts[0]), Vector2.ZERO)
	for p: Vector3 in pts:
		r = r.expand(to_screen(kato.global_transform * p))
	return r
