class_name WheelHubSim
extends RefCounted

enum ActionKind {
	REMOVE_LUG,
	APPLY_OIL,
	KICK,
	HAMMER,
}

enum Outcome {
	LUG_REMOVED,
	NO_LUGS_LEFT,
	OIL_APPLIED,
	STILL_SEIZED,
	DETACHED,
	HELD_BY_CAR_WEIGHT,
	ALREADY_DETACHED,
}


static func evaluate(
	hub: WheelHubState,
	action: int,
	is_car_raised: bool,
	balance: WheelRemovalBalance
) -> WheelHubStepResult:
	var res := WheelHubStepResult.new()
	res.next_lug_nuts = hub.lug_nuts_remaining
	res.next_seized_resistance = hub.seized_resistance
	res.next_lubricated = hub.lubricated
	res.next_detached = hub.detached

	if hub.detached:
		res.outcome = Outcome.ALREADY_DETACHED
		return res

	match action:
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
				# Libertad sistémica: se puede golpear antes de quitar birlos, pero con menos efecto y sin soltar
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
	hub.lug_nuts_remaining = res.next_lug_nuts
	hub.seized_resistance = res.next_seized_resistance
	hub.lubricated = res.next_lubricated
	hub.detached = res.next_detached
