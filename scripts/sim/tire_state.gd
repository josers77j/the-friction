class_name TireState
extends RefCounted

enum DamageType {
	NAIL_TREAD,
	CUT_TREAD,
	SIDEWALL_CUT,
	BLOWN_OUT,
}

enum AssemblyState {
	FULL_WHEEL,
	TIRE_ONLY,
	RIM_ONLY,
}

enum RimMaterial {
	ALLOY,
	STEEL,
	FORGED,
}

enum PunctureStage {
	NONE,
	OBJECT_EMBEDDED,
	HOLE_OPEN,
	HOLE_REAMED,
	PLUGGED_SEALED,
	PLUGGED_SLOW_LEAK,
}

var damage_type: int = DamageType.NAIL_TREAD
var assembly_state: int = AssemblyState.FULL_WHEEL
var rim_material: int = RimMaterial.ALLOY
var ply_rating: int = 4
var wheel_scale: float = 1.0
var puncture_stage: int = PunctureStage.NONE
var leak_angle_deg: float = 0.0
var leak_size_mm: float = 3.0
var leak_found: bool = false
var repaired: bool = false
var applied_method: int = -1
var wear: float = 0.0
var psi: float = 32.0
var recommended_psi: float = 32.0
var burst_psi: float = 58.0
var valve_core_present: bool = true


static func random(rng: RandomNumberGenerator) -> TireState:
	var state := TireState.new()
	var roll: float = rng.randf()
	if roll < 0.5:
		state.damage_type = DamageType.NAIL_TREAD
	elif roll < 0.8:
		state.damage_type = DamageType.CUT_TREAD
	else:
		state.damage_type = DamageType.SIDEWALL_CUT

	state.leak_angle_deg = fposmod(rng.randf_range(0.0, 360.0), 360.0)
	if state.is_on_sidewall():
		state.leak_size_mm = rng.randf_range(3.0, 10.0)
	else:
		state.leak_size_mm = rng.randf_range(1.0, 8.0)

	state.wear = rng.randf_range(0.0, 0.8)
	return state


static func angle_diff(a: float, b: float) -> float:
	var diff: float = fposmod(a - b + 180.0, 360.0) - 180.0
	return absf(diff)


func is_on_sidewall() -> bool:
	return damage_type == DamageType.SIDEWALL_CUT


func is_spray_hit_leak(angle_deg: float, on_tread: bool, tolerance_deg: float = 15.0) -> bool:
	if on_tread == is_on_sidewall():
		return false
	return angle_diff(angle_deg, leak_angle_deg) <= tolerance_deg


func has_active_puncture_visual() -> bool:
	return puncture_stage != PunctureStage.NONE
