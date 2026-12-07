class_name FxLand
extends Node3D
## fx.land (KAT-004 effects library): 12 dust puffs in a ring that drift out,
## rise a little and fade, plus a soft shadow pulse handled by the caller.
## Reduced motion: no dust (the caller also skips the squash).

const PUFFS := 12
const LIFETIME := 0.55

## The puff tween; movie export pauses it and steps it from the frame clock.
var tween: Tween

static var _mesh: SphereMesh
static var _material: StandardMaterial3D


static func spawn(parent: Node3D, at: Vector3, radius: float = 0.35, tint: Color = Tokens.COLOR_STAGE_DUST) -> FxLand:
	var fx := FxLand.new()
	parent.add_child(fx)
	fx.global_position = at
	if BrandSettings.reduced_motion:
		fx.queue_free()
		return fx
	fx._burst(radius, tint)
	return fx


func _burst(radius: float, tint: Color) -> void:
	if _mesh == null:
		_mesh = SphereMesh.new()
		_mesh.radius = 0.5
		_mesh.height = 1.0
		_mesh.radial_segments = 10
		_mesh.rings = 5
		_material = StandardMaterial3D.new()
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		_material.roughness = 1.0
		_material.vertex_color_use_as_albedo = false
	tween = create_tween().set_parallel(true)
	for i in PUFFS:
		var a := TAU * i / PUFFS
		var dir := Vector3(cos(a), 0, sin(a))
		var puff := MeshInstance3D.new()
		puff.mesh = _mesh
		var mat := _material.duplicate() as StandardMaterial3D
		mat.albedo_color = tint
		puff.material_override = mat
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.position = dir * radius * 0.5
		puff.scale = Vector3.ONE * 0.06
		add_child(puff)
		var end := dir * radius * 1.6 + Vector3(0, 0.12 + 0.05 * sin(a * 3.0), 0)
		tween.tween_property(puff, "position", end, LIFETIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(puff, "scale", Vector3.ONE * 0.13, LIFETIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(mat, "albedo_color:a", 0.0, LIFETIME).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(queue_free)


func puff_count() -> int:
	return get_child_count()
