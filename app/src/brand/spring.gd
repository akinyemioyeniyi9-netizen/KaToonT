class_name Spring
extends RefCounted
## Damped spring driven by stiffness and damping ratio (unit mass), from the
## KAT-004 spring tokens. Interruptible: change `target` at any time and the
## motion continues from the current position and velocity.

var stiffness: float
var damping_ratio: float
var position: float
var velocity: float = 0.0
var target: float


static func from_token(token: StringName, start: float = 0.0) -> Spring:
	var spec: Dictionary = Tokens.SPRINGS[token]
	return Spring.new(spec["stiffness"], spec["damping_ratio"], start)


func _init(p_stiffness: float, p_damping_ratio: float, start: float = 0.0) -> void:
	stiffness = p_stiffness
	damping_ratio = p_damping_ratio
	position = start
	target = start


## Advances by `delta` seconds using fixed 1 ms sub-steps so results do not
## depend on the frame rate. Returns the new position.
func step(delta: float) -> float:
	var omega := sqrt(stiffness)
	var remaining := delta
	while remaining > 0.0:
		var dt := minf(remaining, 0.001)
		var accel := -stiffness * (position - target) - 2.0 * damping_ratio * omega * velocity
		velocity += accel * dt
		position += velocity * dt
		remaining -= dt
	return position


func is_settled(tolerance: float = 0.001) -> bool:
	return absf(position - target) < tolerance and absf(velocity) < tolerance * 10.0


func snap_to(value: float) -> void:
	position = value
	target = value
	velocity = 0.0
