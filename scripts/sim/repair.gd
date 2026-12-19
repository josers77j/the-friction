class_name Repair
extends RefCounted

enum Method {
	PLUG,
	PATCH,
	PATCH_PLUG,
	NEW_TIRE,
}

const BASE_QUALITY: Dictionary = {
	TireState.DamageType.NAIL_TREAD: [0.6, 0.8, 0.95, 1.0],
	TireState.DamageType.CUT_TREAD: [0.35, 0.6, 0.8, 1.0],
	TireState.DamageType.SIDEWALL_CUT: [0.15, 0.2, 0.25, 1.0],
}

const TIME_SEC: Array[int] = [30, 90, 120, 60]
const MATERIAL_COST: Array[int] = [2, 5, 8, 60]


static func method_name(m: int) -> String:
	match m:
		Method.PLUG:
			return "Tapón (mecha)"
		Method.PATCH:
			return "Parche"
		Method.PATCH_PLUG:
			return "Parche-hongo"
		Method.NEW_TIRE:
			return "Neumático nuevo"
		_:
			return "Desconocido"


static func evaluate(tire: TireState, method: int) -> RepairResult:
	var result := RepairResult.new()
	result.method = method

	var table: Array = BASE_QUALITY.get(tire.damage_type, [0.15, 0.2, 0.25, 1.0])
	var quality: float = float(table[method])

	if method != Method.NEW_TIRE:
		if tire.leak_size_mm > 6.0:
			quality -= 0.2
		if not tire.leak_found:
			quality *= 0.5
			result.notes.append("Reparación a ciegas (no localizaste la fuga)")
		if tire.is_on_sidewall():
			result.notes.append("Mala práctica: el costado no se repara")

	quality = clampf(quality, 0.0, 1.0)
	result.quality = quality
	result.works_now = (method == Method.NEW_TIRE) or (quality >= 0.1)
	result.durability_days = int(round(1.0 + 364.0 * quality * quality))
	result.time_sec = TIME_SEC[method]
	result.material_cost = MATERIAL_COST[method]

	tire.repaired = true
	return result
