class_name RepairSim
extends RefCounted

enum Method {
	PLUG,
	PATCH,
	PATCH_PLUG,
	NEW_TIRE,
}


static func method_name_key(m: int) -> String:
	match m:
		Method.PLUG:
			return "REPAIR_METHOD_PLUG"
		Method.PATCH:
			return "REPAIR_METHOD_PATCH"
		Method.PATCH_PLUG:
			return "REPAIR_METHOD_PATCH_PLUG"
		Method.NEW_TIRE:
			return "REPAIR_METHOD_NEW_TIRE"
		_:
			return "REPAIR_METHOD_UNKNOWN"


static func evaluate(tire: TireState, method: int, balance: RepairBalance) -> RepairResult:
	var result := RepairResult.new()
	result.method = method

	var quality: float = balance.get_base_quality(tire.damage_type, method)

	if method != Method.NEW_TIRE:
		if tire.leak_size_mm > balance.large_leak_threshold_mm:
			quality -= balance.large_leak_penalty
		if not tire.leak_found:
			quality *= balance.blind_repair_multiplier
			result.note_keys.append("NOTE_BLIND_REPAIR")
		if tire.is_on_sidewall():
			result.note_keys.append("NOTE_SIDEWALL_BAD_PRACTICE")

	quality = clampf(quality, 0.0, 1.0)
	result.quality = quality
	result.works_now = (method == Method.NEW_TIRE) or (quality >= balance.min_working_quality)

	var span: float = float(balance.max_durability_days - balance.min_durability_days)
	result.durability_days = int(round(float(balance.min_durability_days) + span * quality * quality))

	result.time_sec = balance.method_time_sec[method] if method >= 0 and method < balance.method_time_sec.size() else 0
	result.material_cost = balance.method_material_cost[method] if method >= 0 and method < balance.method_material_cost.size() else 0

	return result


static func apply(tire: TireState, result: RepairResult) -> void:
	tire.repaired = true
	tire.applied_method = result.method
