class_name BodyYawSim
extends RefCounted

const NECK_LIMIT_DEG: float = 55.0
const NECK_LIMIT_LOOK_DOWN_DEG: float = 75.0
const LOOK_DOWN_PITCH_DEG: float = -45.0
const WALK_ALIGN_SPEED: float = 7.5
const MOVE_SPEED_THRESHOLD: float = 0.22


static func get_neck_limit_deg(pitch_rad: float) -> float:
	if rad_to_deg(pitch_rad) <= LOOK_DOWN_PITCH_DEG:
		return NECK_LIMIT_LOOK_DOWN_DEG
	return NECK_LIMIT_DEG


static func evaluate_body_yaw(
	current_body_yaw: float,
	head_yaw: float,
	horiz_speed: float,
	delta: float,
	neck_limit_deg: float = NECK_LIMIT_DEG,
	align_speed: float = WALK_ALIGN_SPEED
) -> Dictionary:
	var limit_rad: float = deg_to_rad(maxf(5.0, neck_limit_deg))
	var next_body_yaw: float = current_body_yaw
	var turned_by_limit: bool = false

	if horiz_speed >= MOVE_SPEED_THRESHOLD:
		var t: float = 1.0 - exp(-align_speed * maxf(0.0, delta))
		next_body_yaw = lerp_angle(current_body_yaw, head_yaw, t)

	var neck_diff: float = wrapf(head_yaw - next_body_yaw, -PI, PI)
	if neck_diff > limit_rad:
		next_body_yaw = wrapf(head_yaw - limit_rad, -PI, PI)
		neck_diff = limit_rad
		turned_by_limit = true
	elif neck_diff < -limit_rad:
		next_body_yaw = wrapf(head_yaw + limit_rad, -PI, PI)
		neck_diff = -limit_rad
		turned_by_limit = true

	var body_delta: float = wrapf(next_body_yaw - current_body_yaw, -PI, PI)
	return {
		"next_body_yaw": next_body_yaw,
		"neck_yaw": neck_diff,
		"body_delta": body_delta,
		"turned_by_limit": turned_by_limit,
	}
