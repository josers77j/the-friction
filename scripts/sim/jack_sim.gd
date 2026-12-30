class_name JackSim
extends RefCounted

enum PumpOutcome {
	RAISED,
	ALREADY_MAX,
	VALVE_OPEN,
	NOT_PLACED,
}


static func evaluate_pump(jack: JackState, balance: WheelRemovalBalance) -> Dictionary:
	if not jack.placed:
		return {
			"outcome": PumpOutcome.NOT_PLACED,
			"next_lift_progress": jack.lift_progress,
			"note_key": "",
		}
	if not jack.valve_locked:
		return {
			"outcome": PumpOutcome.VALVE_OPEN,
			"next_lift_progress": jack.lift_progress,
			"note_key": "MSG_JACK_VALVE_OPEN",
		}
	if jack.lift_progress >= 1.0:
		return {
			"outcome": PumpOutcome.ALREADY_MAX,
			"next_lift_progress": 1.0,
			"note_key": "MSG_JACK_MAX_HEIGHT",
		}

	var next_progress: float = minf(1.0, jack.lift_progress + balance.jack_pump_step)
	return {
		"outcome": PumpOutcome.RAISED,
		"next_lift_progress": next_progress,
		"note_key": "MSG_JACK_MAX_HEIGHT" if next_progress >= 1.0 else "",
	}


static func apply_pump(jack: JackState, res: Dictionary) -> void:
	if res.has("next_lift_progress"):
		jack.lift_progress = float(res["next_lift_progress"])


static func evaluate_lower(jack: JackState, delta: float, balance: WheelRemovalBalance) -> float:
	if not jack.valve_locked and jack.lift_progress > 0.0:
		return maxf(0.0, jack.lift_progress - balance.jack_lower_speed * delta)
	return jack.lift_progress


static func toggle_valve(jack: JackState) -> bool:
	jack.valve_locked = not jack.valve_locked
	return jack.valve_locked


static func evaluate_release_step(
	jack: JackState,
	delta: float,
	balance: WheelRemovalBalance
) -> float:
	if not jack.placed or jack.lift_progress <= 0.0:
		return jack.lift_progress
	return maxf(0.0, jack.lift_progress - balance.jack_lower_speed * maxf(0.0, delta))


static func evaluate_smooth_display(
	current_display: float,
	target_lift: float,
	delta: float,
	smooth_speed: float
) -> float:
	var t: float = 1.0 - exp(-maxf(0.1, smooth_speed) * maxf(0.0, delta))
	var next_val: float = lerpf(current_display, target_lift, t)
	if absf(target_lift - next_val) < 0.0005:
		return target_lift
	return next_val
