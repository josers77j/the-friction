class_name TirePressureSim
extends RefCounted

const INFLATE_RATE_PSI_PER_SEC: float = 12.0
const LOOSE_CHUCK_DEFLATE_RATE_PSI_PER_SEC: float = 5.5
const MIN_EFFECTIVE_BURST_PSI: float = 44.0


static func get_effective_burst_psi(state: TireState) -> float:
	var penalty: float = state.wear * 10.0
	if state.damage_type == TireState.DamageType.SIDEWALL_CUT and not state.repaired:
		penalty += 4.0
	return maxf(MIN_EFFECTIVE_BURST_PSI, state.burst_psi - penalty)


static func evaluate_inflate(
	state: TireState,
	delta: float,
	rate: float = INFLATE_RATE_PSI_PER_SEC
) -> Dictionary:
	if state.damage_type == TireState.DamageType.BLOWN_OUT:
		return {
			"next_psi": 0.0,
			"burst": false,
			"blocked_blown": true,
			"danger_ratio": 0.0,
		}
	var next_psi: float = state.psi + rate * maxf(0.0, delta)
	var limit: float = get_effective_burst_psi(state)
	if next_psi >= limit:
		return {
			"next_psi": 0.0,
			"burst": true,
			"blocked_blown": false,
			"danger_ratio": 1.0,
		}
	var danger_start: float = state.recommended_psi + 10.0
	var danger: float = clampf((next_psi - danger_start) / maxf(4.0, limit - danger_start), 0.0, 1.0)
	return {
		"next_psi": next_psi,
		"burst": false,
		"blocked_blown": false,
		"danger_ratio": danger,
	}


static func apply_inflate(state: TireState, res: Dictionary) -> void:
	if bool(res.get("burst", false)):
		state.damage_type = TireState.DamageType.BLOWN_OUT
		state.repaired = false
		state.psi = 0.0
		return
	if res.has("next_psi"):
		state.psi = float(res["next_psi"])


static func evaluate_deflate(
	state: TireState,
	delta: float,
	rate: float = LOOSE_CHUCK_DEFLATE_RATE_PSI_PER_SEC
) -> float:
	return maxf(0.0, state.psi - rate * maxf(0.0, delta))


static func evaluate_leak(state: TireState, delta: float) -> float:
	if state.damage_type == TireState.DamageType.BLOWN_OUT:
		return 0.0
	if state.psi <= 0.0:
		return 0.0
	if not state.valve_core_present:
		return maxf(0.0, state.psi - 18.0 * maxf(0.0, delta))
	if state.puncture_stage == TireState.PunctureStage.PLUGGED_SEALED:
		return state.psi
	if state.puncture_stage == TireState.PunctureStage.PLUGGED_SLOW_LEAK:
		return maxf(0.0, state.psi - 0.30 * maxf(0.0, delta))
	if state.repaired:
		return state.psi
	var base_mult: float = 0.15
	if state.puncture_stage == TireState.PunctureStage.HOLE_REAMED:
		base_mult = 0.50
	elif state.puncture_stage == TireState.PunctureStage.HOLE_OPEN:
		base_mult = 0.35
	var leak_rate: float = base_mult * maxf(0.5, state.leak_size_mm)
	return maxf(0.0, state.psi - leak_rate * maxf(0.0, delta))


static func compute_flatness(
	state: TireState,
	on_ground: bool,
	under_vehicle_weight: bool,
	load_factor: float = 1.0
) -> float:
	var clamped_load: float = clampf(load_factor, 0.0, 1.0)
	if state.damage_type == TireState.DamageType.BLOWN_OUT:
		return lerpf(0.35, 1.0, clamped_load) if on_ground else 0.35
	var ratio: float = clampf(state.psi / maxf(1.0, state.recommended_psi), 0.0, 1.5)
	var air_flat: float = clampf((1.0 - minf(1.0, ratio)) * 0.15, 0.0, 0.15)
	if not on_ground:
		return air_flat
	var raw_flat: float = pow(clampf(1.0 - ratio, 0.0, 1.0), 1.35)
	var loaded_flat: float = clampf(raw_flat * (1.15 if under_vehicle_weight else 0.92), 0.0, 1.0)
	return lerpf(air_flat, loaded_flat, clamped_load)


static func compute_physics_props(state: TireState) -> Dictionary:
	var blown: bool = state.damage_type == TireState.DamageType.BLOWN_OUT
	var psi: float = 0.0 if blown else maxf(0.0, state.psi)
	var ratio: float = clampf(psi / maxf(1.0, state.recommended_psi), 0.0, 1.6)
	var flat_ratio: float = pow(clampf(1.0 - minf(1.0, ratio), 0.0, 1.0), 1.35)

	var bounce: float = lerpf(0.05, 0.52, minf(1.0, ratio))
	if ratio > 1.0:
		bounce = lerpf(0.52, 0.68, clampf((ratio - 1.0) / 0.6, 0.0, 1.0))

	var linear_damp: float = lerpf(0.05, 0.65, flat_ratio)
	var angular_damp: float = lerpf(0.15, 0.90, flat_ratio)
	var scale_mult: float = maxf(0.5, state.wheel_scale)
	var collision_radius: float = lerpf(0.33, 0.245, flat_ratio) * scale_mult
	if ratio > 1.2:
		collision_radius = 0.334 * scale_mult

	var limit: float = get_effective_burst_psi(state)
	var danger_start: float = state.recommended_psi + 10.0
	var overpressure: float = 0.0 if blown else clampf(
		(psi - danger_start) / maxf(4.0, limit - danger_start),
		0.0,
		1.0
	)

	return {
		"bounce": bounce,
		"linear_damp": linear_damp,
		"angular_damp": angular_damp,
		"collision_radius": collision_radius,
		"overpressure": overpressure,
	}
