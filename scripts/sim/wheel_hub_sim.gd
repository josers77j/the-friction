class_name WheelHubSim
extends RefCounted

const ALIGN_TOLERANCE_DEG: float = 16.0
const FACE_ALIGN_TOLERANCE_DEG: float = 35.0
const BACKWARDS_DETECT_TOLERANCE_DEG: float = 40.0
const MAGNET_HINT_RANGE: float = 0.68
const MAGNET_ENGAGE_RANGE: float = 0.42
const MAGNET_SNAP_DIST: float = 0.16
const MAGNET_HOVER_OFFSET := Vector3(-0.19, 0.0, 0.0)

enum MountAlignStatus {
	READY,
	WRONG_FACE_SIDEWAYS,
	WRONG_FACE_BACKWARDS,
	HOLES_MISALIGNED,
}

enum MagnetPhase {
	OUT_OF_RANGE,
	HINT_APPROACH,
	HINT_WRONG_FACE,
	MAGNET_HOVER_ALIGN_HOLES,
	SNAP_MOUNT_NOW,
}

enum ActionKind {
	REMOVE_LUG,
	APPLY_OIL,
	KICK,
	HAMMER,
	PLACE_LUG_HAND,
	TIGHTEN_LUG,
}

enum Outcome {
	LUG_REMOVED,
	NO_LUGS_LEFT,
	OIL_APPLIED,
	STILL_SEIZED,
	DETACHED,
	HELD_BY_CAR_WEIGHT,
	ALREADY_DETACHED,
	LUG_PLACED_LOOSE,
	LUG_TIGHTENED,
	ALL_LUGS_TIGHT,
}


static func alignment_error_deg(roll_angle_rad: float, lug_count: int = 5) -> float:
	var period: float = 360.0 / float(maxi(1, lug_count))
	var rem: float = fposmod(rad_to_deg(roll_angle_rad), period)
	return minf(rem, period - rem)


static func is_bolt_pattern_aligned(
	roll_angle_rad: float,
	lug_count: int = 5,
	tolerance_deg: float = ALIGN_TOLERANCE_DEG
) -> bool:
	return alignment_error_deg(roll_angle_rad, lug_count) <= tolerance_deg


static func evaluate_mount_alignment(
	tire_inner_axle: Vector3,
	hub_inner_axle: Vector3,
	roll_angle_rad: float,
	lug_count: int = 5
) -> int:
	var t_flat := Vector3(tire_inner_axle.x, 0.0, tire_inner_axle.z)
	var h_flat := Vector3(hub_inner_axle.x, 0.0, hub_inner_axle.z)
	if t_flat.length_squared() < 0.0001 or h_flat.length_squared() < 0.0001:
		return MountAlignStatus.WRONG_FACE_SIDEWAYS
	t_flat = t_flat.normalized()
	h_flat = h_flat.normalized()
	var angle_deg: float = rad_to_deg(t_flat.angle_to(h_flat))
	if angle_deg > FACE_ALIGN_TOLERANCE_DEG:
		if rad_to_deg(t_flat.angle_to(-h_flat)) <= BACKWARDS_DETECT_TOLERANCE_DEG:
			return MountAlignStatus.WRONG_FACE_BACKWARDS
		return MountAlignStatus.WRONG_FACE_SIDEWAYS
	if not is_bolt_pattern_aligned(roll_angle_rad, lug_count):
		return MountAlignStatus.HOLES_MISALIGNED
	return MountAlignStatus.READY


static func evaluate_magnetic_snap(
	hub_local_target_pos: Vector3,
	hub_local_actual_pos: Vector3,
	tire_inner_axle: Vector3,
	hub_inner_axle: Vector3,
	roll_angle_rad: float,
	is_detached: bool,
	is_car_raised: bool,
	is_full_wheel: bool,
	lug_count: int = 5
) -> Dictionary:
	var out_of_range := {
		"phase": MagnetPhase.OUT_OF_RANGE,
		"align_status": MountAlignStatus.WRONG_FACE_SIDEWAYS,
		"dist": INF,
	}
	if not is_detached or not is_car_raised or not is_full_wheel:
		return out_of_range
	var dist: float = hub_local_target_pos.length()
	if hub_local_target_pos.x > 0.22 or dist > MAGNET_HINT_RANGE:
		return out_of_range
	var align_status: int = evaluate_mount_alignment(tire_inner_axle, hub_inner_axle, roll_angle_rad, lug_count)
	if align_status == MountAlignStatus.WRONG_FACE_SIDEWAYS or align_status == MountAlignStatus.WRONG_FACE_BACKWARDS:
		return {
			"phase": MagnetPhase.HINT_WRONG_FACE,
			"align_status": align_status,
			"dist": dist,
		}
	if dist > MAGNET_ENGAGE_RANGE or hub_local_actual_pos.length() > MAGNET_ENGAGE_RANGE + 0.14:
		return {
			"phase": MagnetPhase.HINT_APPROACH,
			"align_status": align_status,
			"dist": dist,
		}
	var hover_dist: float = (hub_local_actual_pos - MAGNET_HOVER_OFFSET).length()
	if align_status == MountAlignStatus.READY and hover_dist <= MAGNET_SNAP_DIST:
		return {
			"phase": MagnetPhase.SNAP_MOUNT_NOW,
			"align_status": align_status,
			"dist": dist,
		}
	return {
		"phase": MagnetPhase.MAGNET_HOVER_ALIGN_HOLES,
		"align_status": align_status,
		"dist": dist,
	}


static func evaluate(
	hub: WheelHubState,
	action: int,
	is_car_raised: bool,
	balance: WheelRemovalBalance
) -> WheelHubStepResult:
	var res := WheelHubStepResult.new()
	res.next_lug_nuts = hub.lug_nuts_remaining
	res.next_lug_nuts_tightened = mini(hub.lug_nuts_tightened, hub.lug_nuts_remaining)
	res.next_seized_resistance = hub.seized_resistance
	res.next_lubricated = hub.lubricated
	res.next_detached = hub.detached

	if hub.detached:
		res.outcome = Outcome.ALREADY_DETACHED
		return res

	match action:
		ActionKind.PLACE_LUG_HAND:
			if hub.lug_nuts_remaining >= balance.initial_lug_nuts:
				res.outcome = Outcome.ALL_LUGS_TIGHT
				return res
			res.next_lug_nuts = hub.lug_nuts_remaining + 1
			res.consumed_lug_nut = true
			res.outcome = Outcome.LUG_PLACED_LOOSE
			res.note_key = "MSG_LUG_PLACED_LOOSE"
			return res

		ActionKind.TIGHTEN_LUG:
			if hub.lug_nuts_tightened >= hub.lug_nuts_remaining:
				res.outcome = Outcome.ALL_LUGS_TIGHT
				return res
			res.next_lug_nuts_tightened = hub.lug_nuts_tightened + 1
			if res.next_lug_nuts_tightened >= balance.initial_lug_nuts:
				res.outcome = Outcome.ALL_LUGS_TIGHT
				res.note_key = "MSG_WHEEL_FULLY_TIGHTENED"
			else:
				res.outcome = Outcome.LUG_TIGHTENED
				res.note_key = "MSG_LUG_TIGHTENED"
			return res

		ActionKind.APPLY_OIL:
			if not hub.lubricated:
				res.next_seized_resistance = maxf(0.0, hub.seized_resistance - balance.lubricant_initial_reduction)
				res.next_lubricated = true
			res.outcome = Outcome.OIL_APPLIED
			res.note_key = "MSG_OIL_APPLIED"
			return res

		ActionKind.REMOVE_LUG:
			if hub.lug_nuts_remaining <= 0:
				res.outcome = Outcome.NO_LUGS_LEFT
				if not is_car_raised:
					res.outcome = Outcome.HELD_BY_CAR_WEIGHT
					res.note_key = "MSG_CAR_WEIGHT_HOLDING_WHEEL"
				elif hub.seized_resistance > 0.0:
					res.note_key = "MSG_WHEEL_STILL_SEIZED"
				return res

			res.next_lug_nuts = hub.lug_nuts_remaining - 1
			res.next_lug_nuts_tightened = mini(res.next_lug_nuts_tightened, res.next_lug_nuts)
			if res.next_lug_nuts == 0:
				if not is_car_raised:
					res.outcome = Outcome.HELD_BY_CAR_WEIGHT
					res.note_key = "MSG_CAR_WEIGHT_HOLDING_WHEEL"
				elif hub.seized_resistance <= 0.0:
					res.next_detached = true
					res.outcome = Outcome.DETACHED
					res.note_key = "MSG_WHEEL_DETACHED"
				else:
					res.outcome = Outcome.LUG_REMOVED
					res.note_key = "MSG_WHEEL_STILL_SEIZED"
			else:
				res.outcome = Outcome.LUG_REMOVED
				res.note_key = "MSG_LUG_REMOVED"
			return res

		ActionKind.KICK, ActionKind.HAMMER:
			var base_dmg: float = balance.hammer_damage if action == ActionKind.HAMMER else balance.kick_damage
			var mult: float = balance.lubricant_hit_multiplier if hub.lubricated else 1.0
			var dmg: float = base_dmg * mult

			if hub.lug_nuts_remaining > 0:
				res.damage_dealt = dmg * 0.25
				res.next_seized_resistance = maxf(0.0, hub.seized_resistance - res.damage_dealt)
				res.outcome = Outcome.STILL_SEIZED
				res.note_key = "MSG_WHEEL_STILL_SEIZED"
				return res

			if not is_car_raised:
				res.outcome = Outcome.HELD_BY_CAR_WEIGHT
				res.note_key = "MSG_CAR_WEIGHT_HOLDING_WHEEL"
				return res

			res.damage_dealt = dmg
			res.next_seized_resistance = maxf(0.0, hub.seized_resistance - dmg)
			if res.next_seized_resistance <= 0.0:
				res.next_detached = true
				res.outcome = Outcome.DETACHED
				res.note_key = "MSG_WHEEL_DETACHED"
			else:
				res.outcome = Outcome.STILL_SEIZED
				res.note_key = "MSG_WHEEL_STILL_SEIZED"
			return res

	return res


static func apply(hub: WheelHubState, res: WheelHubStepResult) -> void:
	var lugs_changed: bool = (hub.lug_nuts_remaining != res.next_lug_nuts) or (hub.lug_nuts_tightened != res.next_lug_nuts_tightened)
	hub.lug_nuts_remaining = res.next_lug_nuts
	hub.lug_nuts_tightened = res.next_lug_nuts_tightened
	hub.seized_resistance = res.next_seized_resistance
	hub.lubricated = res.next_lubricated
	hub.detached = res.next_detached
	if lugs_changed:
		hub.sync_slots_from_counts()


static func evaluate_slot(
	hub: WheelHubState,
	slot_index: int,
	action: int,
	is_car_raised: bool,
	balance: WheelRemovalBalance
) -> WheelHubStepResult:
	hub.sync_counts_from_slots()
	var res := WheelHubStepResult.new()
	res.next_lug_nuts = hub.lug_nuts_remaining
	res.next_lug_nuts_tightened = hub.lug_nuts_tightened
	res.next_seized_resistance = hub.seized_resistance
	res.next_lubricated = hub.lubricated
	res.next_detached = hub.detached

	if hub.detached or slot_index < 0 or slot_index >= hub.lug_states.size():
		res.outcome = Outcome.ALREADY_DETACHED if hub.detached else Outcome.NO_LUGS_LEFT
		return res

	var slot_state: int = hub.lug_states[slot_index]
	match action:
		ActionKind.PLACE_LUG_HAND:
			if slot_state != WheelHubState.LugState.MISSING:
				res.outcome = Outcome.ALL_LUGS_TIGHT
				return res
			res.next_lug_nuts = hub.lug_nuts_remaining + 1
			res.consumed_lug_nut = true
			res.outcome = Outcome.LUG_PLACED_LOOSE
			res.note_key = "MSG_LUG_PLACED_LOOSE"
			return res

		ActionKind.TIGHTEN_LUG:
			if slot_state != WheelHubState.LugState.LOOSE:
				res.outcome = Outcome.ALL_LUGS_TIGHT
				return res
			res.next_lug_nuts_tightened = hub.lug_nuts_tightened + 1
			if res.next_lug_nuts_tightened >= balance.initial_lug_nuts:
				res.outcome = Outcome.ALL_LUGS_TIGHT
				res.note_key = "MSG_WHEEL_FULLY_TIGHTENED"
			else:
				res.outcome = Outcome.LUG_TIGHTENED
				res.note_key = "MSG_LUG_TIGHTENED"
			return res

		ActionKind.REMOVE_LUG:
			if slot_state == WheelHubState.LugState.MISSING:
				res.outcome = Outcome.NO_LUGS_LEFT
				return res
			res.next_lug_nuts = hub.lug_nuts_remaining - 1
			if slot_state == WheelHubState.LugState.TIGHT:
				res.next_lug_nuts_tightened = maxi(0, hub.lug_nuts_tightened - 1)
			if res.next_lug_nuts == 0:
				if not is_car_raised:
					res.outcome = Outcome.HELD_BY_CAR_WEIGHT
					res.note_key = "MSG_CAR_WEIGHT_HOLDING_WHEEL"
				elif hub.seized_resistance <= 0.0:
					res.next_detached = true
					res.outcome = Outcome.DETACHED
					res.note_key = "MSG_WHEEL_DETACHED"
				else:
					res.outcome = Outcome.LUG_REMOVED
					res.note_key = "MSG_WHEEL_STILL_SEIZED"
			else:
				res.outcome = Outcome.LUG_REMOVED
				res.note_key = "MSG_LUG_REMOVED"
			return res

	return evaluate(hub, action, is_car_raised, balance)


static func apply_slot(
	hub: WheelHubState,
	slot_index: int,
	action: int,
	res: WheelHubStepResult
) -> void:
	if slot_index >= 0 and slot_index < hub.lug_states.size():
		if action == ActionKind.REMOVE_LUG and (res.outcome == Outcome.LUG_REMOVED or res.outcome == Outcome.DETACHED or res.outcome == Outcome.HELD_BY_CAR_WEIGHT):
			hub.lug_states[slot_index] = WheelHubState.LugState.MISSING
		elif action == ActionKind.PLACE_LUG_HAND and res.outcome == Outcome.LUG_PLACED_LOOSE:
			hub.lug_states[slot_index] = WheelHubState.LugState.LOOSE
		elif action == ActionKind.TIGHTEN_LUG and (res.outcome == Outcome.LUG_TIGHTENED or res.outcome == Outcome.ALL_LUGS_TIGHT):
			hub.lug_states[slot_index] = WheelHubState.LugState.TIGHT
	hub.seized_resistance = res.next_seized_resistance
	hub.lubricated = res.next_lubricated
	hub.detached = res.next_detached
	hub.sync_counts_from_slots()
