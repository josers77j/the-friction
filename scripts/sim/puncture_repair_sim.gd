class_name PunctureRepairSim
extends RefCounted

const DURATION_PULL_NAIL: float = 1.1
const DURATION_PULL_PLUG: float = 1.2
const DURATION_REAM_HOLE: float = 1.4
const DURATION_PLUG_REAMED: float = 1.2
const DURATION_PLUG_UNREAMED: float = 3.8
const PLUG_SEAL_CHANCE_REAMED: float = 0.80
const PLUG_SEAL_CHANCE_UNREAMED: float = 0.45


static func evaluate_action(state: TireState, tool_type: int) -> Dictionary:
	var result := {
		"allowed": false,
		"duration": 0.0,
		"is_hard": false,
		"prompt_key": "",
		"kind": "",
	}
	if state == null or state.damage_type == TireState.DamageType.BLOWN_OUT:
		return result

	if tool_type == ToolTypes.Type.PSI_GAUGE:
		result["allowed"] = true
		result["duration"] = 0.0
		result["prompt_key"] = "INSPECT_ACT_MEASURE_PSI"
		result["kind"] = "measure_psi"
		return result

	match state.puncture_stage:
		TireState.PunctureStage.OBJECT_EMBEDDED:
			if tool_type == ToolTypes.Type.PLIERS:
				result["allowed"] = true
				result["duration"] = DURATION_PULL_NAIL
				result["prompt_key"] = "INSPECT_ACT_PULL_NAIL"
				result["kind"] = "pull_nail"
		TireState.PunctureStage.HOLE_OPEN:
			if tool_type == ToolTypes.Type.REAMER:
				result["allowed"] = true
				result["duration"] = DURATION_REAM_HOLE
				result["prompt_key"] = "INSPECT_ACT_REAM_HOLE"
				result["kind"] = "ream"
			elif tool_type == ToolTypes.Type.PLUG_TOOL:
				result["allowed"] = true
				result["duration"] = DURATION_PLUG_UNREAMED
				result["is_hard"] = true
				result["prompt_key"] = "INSPECT_ACT_PLUG_HARD"
				result["kind"] = "plug_unreamed"
		TireState.PunctureStage.HOLE_REAMED:
			if tool_type == ToolTypes.Type.PLUG_TOOL:
				result["allowed"] = true
				result["duration"] = DURATION_PLUG_REAMED
				result["prompt_key"] = "INSPECT_ACT_PLUG_EASY"
				result["kind"] = "plug_reamed"
		TireState.PunctureStage.PLUGGED_SEALED, TireState.PunctureStage.PLUGGED_SLOW_LEAK:
			if tool_type == ToolTypes.Type.PLIERS:
				result["allowed"] = true
				result["duration"] = DURATION_PULL_PLUG
				result["prompt_key"] = "INSPECT_ACT_PULL_PLUG"
				result["kind"] = "pull_plug"
	return result


static func evaluate_completion(
	state: TireState,
	tool_type: int,
	rng_roll: float
) -> Dictionary:
	var action: Dictionary = evaluate_action(state, tool_type)
	if not bool(action["allowed"]):
		return {"applied": false, "note_key": ""}

	var kind: String = String(action["kind"])
	match kind:
		"pull_nail":
			return {
				"applied": true,
				"next_stage": TireState.PunctureStage.HOLE_OPEN,
				"next_repaired": false,
				"next_leak_found": true,
				"next_method": -1,
				"note_key": "MSG_NAIL_REMOVED",
			}
		"ream":
			return {
				"applied": true,
				"next_stage": TireState.PunctureStage.HOLE_REAMED,
				"next_repaired": false,
				"next_leak_found": true,
				"next_method": -1,
				"note_key": "MSG_HOLE_REAMED",
			}
		"plug_reamed":
			var sealed: bool = rng_roll < PLUG_SEAL_CHANCE_REAMED
			return {
				"applied": true,
				"next_stage": TireState.PunctureStage.PLUGGED_SEALED if sealed else TireState.PunctureStage.PLUGGED_SLOW_LEAK,
				"next_repaired": sealed,
				"next_leak_found": true,
				"next_method": RepairSim.Method.PLUG,
				"note_key": "MSG_PLUG_INSERTED",
			}
		"plug_unreamed":
			var sealed_hard: bool = rng_roll < PLUG_SEAL_CHANCE_UNREAMED
			return {
				"applied": true,
				"next_stage": TireState.PunctureStage.PLUGGED_SEALED if sealed_hard else TireState.PunctureStage.PLUGGED_SLOW_LEAK,
				"next_repaired": sealed_hard,
				"next_leak_found": true,
				"next_method": RepairSim.Method.PLUG,
				"note_key": "MSG_PLUG_INSERTED",
			}
		"pull_plug":
			return {
				"applied": true,
				"next_stage": TireState.PunctureStage.HOLE_OPEN,
				"next_repaired": false,
				"next_leak_found": true,
				"next_method": -1,
				"note_key": "MSG_PLUG_REMOVED",
			}
	return {"applied": false, "note_key": ""}


static func apply_completion(state: TireState, res: Dictionary) -> void:
	if state == null or not bool(res.get("applied", false)):
		return
	state.puncture_stage = int(res["next_stage"])
	state.repaired = bool(res["next_repaired"])
	state.leak_found = bool(res["next_leak_found"])
	state.applied_method = int(res["next_method"])
