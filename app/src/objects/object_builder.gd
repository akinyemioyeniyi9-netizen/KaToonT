class_name ObjectBuilder
extends RefCounted
## Turns an ObjectDef into 3D nodes (a projection; the project is the truth).
## One unit is one metre; a component's centimetres become x, z, and "up".
## Every primitive is 30 cm across at 100%.

const BASE := 0.30


static func mesh_for(primitive_id: String) -> Mesh:
	match primitive_id:
		"prim.cube":
			var b := BoxMesh.new()
			b.size = Vector3.ONE * BASE
			return b
		"prim.sphere":
			var s := SphereMesh.new()
			s.radius = BASE / 2.0
			s.height = BASE
			s.radial_segments = 48
			s.rings = 24
			return s
		"prim.cylinder":
			var c := CylinderMesh.new()
			c.top_radius = BASE / 2.0
			c.bottom_radius = BASE / 2.0
			c.height = BASE
			c.radial_segments = 48
			return c
		"prim.cone":
			var k := CylinderMesh.new()
			k.top_radius = 0.0
			k.bottom_radius = BASE / 2.0
			k.height = BASE
			k.radial_segments = 48
			return k
		"prim.capsule":
			var cap := CapsuleMesh.new()
			cap.radius = BASE / 3.0
			cap.height = BASE * 1.4
			cap.radial_segments = 40
			return cap
		"prim.torus":
			var t := TorusMesh.new()
			t.inner_radius = BASE * 0.32
			t.outer_radius = BASE * 0.5
			return t
	return null


static func material_for(colour_hex: String, finish: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = PartCatalog.colour_of(colour_hex)
	var spec: Dictionary = ObjectCatalog.FINISH_SPEC.get(finish, ObjectCatalog.FINISH_SPEC["glossy"])
	m.roughness = spec["roughness"]
	m.metallic = spec["metallic"]
	if spec["clearcoat"] > 0.0:
		m.clearcoat_enabled = true
		m.clearcoat = spec["clearcoat"]
		m.clearcoat_roughness = 0.08
	return m


static func transform_for(c: ObjectComponent) -> Transform3D:
	var basis := Basis(Vector3.UP, deg_to_rad(c.yaw_deg)) * Basis(Vector3.RIGHT, deg_to_rad(c.tilt_deg))
	basis = basis.scaled(Vector3.ONE * c.size_pct / 100.0)
	return Transform3D(basis, Vector3(c.x, c.z, c.y) / 100.0)


## A MeshInstance3D for one component, or null for an unknown primitive.
static func node_for(c: ObjectComponent) -> MeshInstance3D:
	var mesh := mesh_for(c.primitive)
	if mesh == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = c.id
	mi.mesh = mesh
	mi.material_override = material_for(c.colour, c.finish)
	mi.transform = transform_for(c)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi
