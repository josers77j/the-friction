class_name TwoBoneIkSim
extends RefCounted


static func solve_elbow(
	shoulder: Vector3,
	hand: Vector3,
	pole_dir: Vector3,
	upper_len: float,
	lower_len: float
) -> Dictionary:
	var safe_upper: float = maxf(0.05, upper_len)
	var safe_lower: float = maxf(0.05, lower_len)
	var to_hand: Vector3 = hand - shoulder
	var raw_dist: float = to_hand.length()
	var min_dist: float = absf(safe_upper - safe_lower) + 0.01
	var max_dist: float = maxf(min_dist + 0.01, (safe_upper + safe_lower) - 0.005)
	var dist: float = clampf(raw_dist, min_dist, max_dist)

	var dir: Vector3 = to_hand / raw_dist if raw_dist > 0.0001 else Vector3.DOWN
	var clamped_hand: Vector3 = shoulder + dir * dist

	var cos_a: float = clampf(
		(safe_upper * safe_upper + dist * dist - safe_lower * safe_lower) / (2.0 * safe_upper * dist),
		-1.0,
		1.0
	)
	var along: float = safe_upper * cos_a
	var perp: float = safe_upper * sqrt(maxf(0.0, 1.0 - cos_a * cos_a))

	var bend_dir: Vector3 = pole_dir - dir * pole_dir.dot(dir)
	if bend_dir.length_squared() < 0.0001:
		bend_dir = dir.cross(Vector3.UP)
		if bend_dir.length_squared() < 0.0001:
			bend_dir = dir.cross(Vector3.RIGHT)
	bend_dir = bend_dir.normalized()

	var elbow: Vector3 = shoulder + dir * along + bend_dir * perp
	return {
		"elbow": elbow,
		"hand": clamped_hand,
	}
