class_name RepairBalance
extends Resource

@export var nail_tread_quality: Array[float] = [0.6, 0.8, 0.95, 1.0]
@export var cut_tread_quality: Array[float] = [0.35, 0.6, 0.8, 1.0]
@export var sidewall_cut_quality: Array[float] = [0.15, 0.2, 0.25, 1.0]
@export var large_leak_threshold_mm: float = 6.0
@export var large_leak_penalty: float = 0.2
@export var blind_repair_multiplier: float = 0.5
@export var min_working_quality: float = 0.1
@export var min_durability_days: int = 1
@export var max_durability_days: int = 365
@export var method_time_sec: Array[int] = [30, 90, 120, 60]
@export var method_material_cost: Array[int] = [2, 5, 8, 60]


func get_base_quality(damage_type: int, method: int) -> float:
	var table: Array[float]
	match damage_type:
		TireState.DamageType.NAIL_TREAD:
			table = nail_tread_quality
		TireState.DamageType.CUT_TREAD:
			table = cut_tread_quality
		TireState.DamageType.SIDEWALL_CUT:
			table = sidewall_cut_quality
		_:
			table = sidewall_cut_quality

	if method < 0 or method >= table.size():
		return 0.0
	return table[method]
