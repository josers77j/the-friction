class_name CameraSpring
extends RefCounted

const MAX_SUBSTEP: float = 0.016

var stiffness: float = 140.0
var damping: float = 16.0
var value: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO


func configure(new_stiffness: float, new_damping: float) -> void:
	stiffness = maxf(1.0, new_stiffness)
	damping = maxf(0.1, new_damping)


func add_impulse(impulse: Vector3) -> void:
	velocity += impulse


func reset() -> void:
	value = Vector3.ZERO
	velocity = Vector3.ZERO


func step(delta: float, target: Vector3 = Vector3.ZERO) -> Vector3:
	var remaining: float = clampf(delta, 0.0, 0.25)
	while remaining > 0.0:
		var dt: float = minf(remaining, MAX_SUBSTEP)
		var accel: Vector3 = (target - value) * stiffness - velocity * damping
		velocity += accel * dt
		value += velocity * dt
		remaining -= dt
	return value
