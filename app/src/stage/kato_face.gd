class_name KatoFace
extends SkeletonModifier3D
## Procedural face layer on top of the clips (KAT-004 kato.idle): blinks every
## 3 to 6 s, and the eyes and head follow the pointer. Runs after the
## AnimationPlayer each frame, so clips never fight it. Under reduced motion
## only the blink stays (the static fallback in the behaviour library).

const BLINK_SECONDS := 0.16
const LID_CLOSE_DEG := 74.0
const EYE_YAW_MAX := 22.0
const EYE_PITCH_MAX := 14.0
const HEAD_FOLLOW := 0.35  ## share of the eye turn the head takes

var look_target: Vector3 = Vector3.ZERO  ## global position
var has_target := false
var blink_amount := 0.0  ## 0 open, 1 closed

var _rng := RandomNumberGenerator.new()
var _until_blink := 2.0
var _blink_t := -1.0
var _bones := {}
var _eye_turn := Vector2.ZERO
var _greet_left := -1.0  ## seconds of eye contact left in a greeting
var _greet_blink_in := -1.0
var _saved_target := Vector3.ZERO
var _saved_has_target := false


func _ready() -> void:
	_rng.seed = 7
	_until_blink = next_blink_delay(_rng)


static func next_blink_delay(rng: RandomNumberGenerator) -> float:
	return rng.randf_range(3.0, 6.0)


## Lid closure for a blink that started `t` seconds ago (0 open, 1 closed).
static func blink_curve(t: float) -> float:
	if t < 0.0 or t > BLINK_SECONDS:
		return 0.0
	return sin(t / BLINK_SECONDS * PI)


func blink_now() -> void:
	_blink_t = 0.0


## Say hello: look at `viewer` (the camera) for `seconds`, with a friendly
## blink just after the arm comes up, then go back to what the eyes followed.
## Under reduced motion the eyes stay still and only the blink happens.
func greet(viewer: Vector3, seconds: float = 1.4, blink_after: float = 0.34) -> void:
	if _greet_left < 0.0:
		_saved_target = look_target
		_saved_has_target = has_target
	look_target = viewer
	has_target = true
	_greet_left = seconds
	_greet_blink_in = blink_after


func is_greeting() -> bool:
	return _greet_left >= 0.0


func _process(delta: float) -> void:
	if _greet_blink_in >= 0.0:
		_greet_blink_in -= delta
		if _greet_blink_in < 0.0:
			blink_now()
	if _greet_left >= 0.0:
		_greet_left -= delta
		if _greet_left < 0.0:
			look_target = _saved_target
			has_target = _saved_has_target
	if _blink_t >= 0.0:
		_blink_t += delta
		blink_amount = blink_curve(_blink_t)
		if _blink_t > BLINK_SECONDS:
			_blink_t = -1.0
			blink_amount = 0.0
			_until_blink = next_blink_delay(_rng)
	else:
		_until_blink -= delta
		if _until_blink <= 0.0:
			_blink_t = 0.0
	var want := Vector2.ZERO
	if has_target and not BrandSettings.reduced_motion:
		want = _target_angles()
	_eye_turn = _eye_turn.lerp(want, clampf(delta * 10.0, 0.0, 1.0))


func _target_angles() -> Vector2:
	var sk := get_skeleton()
	if sk == null:
		return Vector2.ZERO
	var head := _bone(&"head")
	if head < 0:
		return Vector2.ZERO
	# Look from between the eyes (the eye bones' heads), so the gaze stays
	# right whatever the shape of Kato's head.
	var eye_origin := Vector3.ZERO
	var eyes := 0
	for side in ["L", "R"]:
		var eye := _bone(StringName("eye." + side))
		if eye >= 0:
			eye_origin += (sk.global_transform * sk.get_bone_global_pose(eye)).origin
			eyes += 1
	if eyes == 0:
		return Vector2.ZERO
	eye_origin /= float(eyes)
	var local := sk.global_transform.basis.inverse() * (look_target - eye_origin)
	if local.z <= 0.05:
		return Vector2.ZERO
	var yaw := rad_to_deg(atan2(local.x, local.z))
	var pitch := rad_to_deg(atan2(local.y, Vector2(local.x, local.z).length()))
	return Vector2(clampf(yaw, -EYE_YAW_MAX, EYE_YAW_MAX), clampf(pitch, -EYE_PITCH_MAX, EYE_PITCH_MAX))


func _bone(name: StringName) -> int:
	if not _bones.has(name):
		var sk := get_skeleton()
		_bones[name] = sk.find_bone(name) if sk else -1
	return _bones[name]


## Rotation `q` given in skeleton space, applied to a bone around its own
## origin on top of `local` (the bone's pose relative to its parent).
func _rotate_in_skeleton(bone: int, local: Basis, q: Quaternion) -> Basis:
	var sk := get_skeleton()
	var parent := sk.get_bone_parent(bone)
	var parent_rest := sk.get_bone_global_rest(parent).basis if parent >= 0 else Basis()
	var q_parent := Quaternion(parent_rest.inverse() * Basis(q) * parent_rest)
	return Basis(q_parent) * local


func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var yaw := deg_to_rad(_eye_turn.x)
	var pitch := deg_to_rad(_eye_turn.y)
	var look := Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, -pitch)
	for side in ["L", "R"]:
		var eye := _bone(StringName("eye." + side))
		if eye >= 0:
			var rest := sk.get_bone_rest(eye).basis
			sk.set_bone_pose_rotation(eye, _rotate_in_skeleton(eye, rest, look).get_rotation_quaternion())
		var lid := _bone(StringName("lid." + side))
		if lid >= 0:
			var rest_lid := sk.get_bone_rest(lid).basis
			var close := Quaternion(Vector3.RIGHT, deg_to_rad(LID_CLOSE_DEG * blink_amount))
			var b := _rotate_in_skeleton(lid, rest_lid, look * close)
			sk.set_bone_pose_rotation(lid, b.get_rotation_quaternion())
	var head := _bone(&"head")
	if head >= 0 and not _eye_turn.is_zero_approx():
		var turn := Quaternion(Vector3.UP, yaw * HEAD_FOLLOW) * Quaternion(Vector3.RIGHT, -pitch * HEAD_FOLLOW)
		var current := Basis(sk.get_bone_pose_rotation(head))
		sk.set_bone_pose_rotation(head, _rotate_in_skeleton(head, current, turn).get_rotation_quaternion())
