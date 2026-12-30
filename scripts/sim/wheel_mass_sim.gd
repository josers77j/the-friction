class_name WheelMassSim
extends RefCounted


static func compute_mass_kg(state: TireState) -> float:
	if state == null:
		return 16.5
	var rubber: float = 0.0
	if state.assembly_state != TireState.AssemblyState.RIM_ONLY:
		rubber = 8.2 + maxf(0.0, float(state.ply_rating - 4)) * 0.825

	var rim: float = 0.0
	if state.assembly_state != TireState.AssemblyState.TIRE_ONLY:
		match state.rim_material:
			TireState.RimMaterial.FORGED:
				rim = 6.2
			TireState.RimMaterial.STEEL:
				rim = 11.8
			_:
				rim = 8.4

	var air: float = 0.0
	if state.assembly_state != TireState.AssemblyState.RIM_ONLY and state.damage_type != TireState.DamageType.BLOWN_OUT:
		air = maxf(0.0, state.psi) * 0.0045

	return maxf(2.0, rubber + rim + air)


static func compute_handling_profile(state: TireState) -> Dictionary:
	var mass_kg: float = compute_mass_kg(state)
	var weight_t: float = clampf((mass_kg - 8.0) / 22.0, 0.0, 1.0)
	var flat_penalty: float = 0.0
	if state != null and state.assembly_state != TireState.AssemblyState.RIM_ONLY:
		flat_penalty = 1.0 - clampf(state.psi / maxf(1.0, state.recommended_psi), 0.0, 1.0)

	return {
		"mass_kg": mass_kg,
		"max_lift_offset_y": lerpf(1.38, 0.48, weight_t),
		"carry_speed_mult": lerpf(0.92, 0.50, weight_t),
		"hold_spring_mult": lerpf(1.0, 0.62, weight_t),
		"roll_launch_mult": lerpf(1.05, 0.58, weight_t) * lerpf(1.0, 0.65, flat_penalty),
		"push_impulse_mult": lerpf(1.15, 0.35, weight_t) * lerpf(1.0, 0.55, flat_penalty),
	}
