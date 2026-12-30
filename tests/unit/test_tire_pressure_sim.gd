class_name TestTirePressureSim
extends GdUnitTestSuite


func test_flatness_scales_with_psi_and_load() -> void:
	var s := TireState.new()
	s.repaired = true

	s.psi = 32.0
	assert_float(TirePressureSim.compute_flatness(s, true, false)).is_equal_approx(0.0, 0.001)

	s.psi = 14.0
	var mid_flat: float = TirePressureSim.compute_flatness(s, true, false)
	assert_float(mid_flat).is_greater(0.3)
	assert_float(mid_flat).is_less(0.7)

	s.psi = 0.0
	var loose_flat: float = TirePressureSim.compute_flatness(s, true, false)
	var car_flat: float = TirePressureSim.compute_flatness(s, true, true)
	var air_flat: float = TirePressureSim.compute_flatness(s, false, false)
	assert_float(loose_flat).is_greater(0.85)
	assert_float(car_flat).is_greater_equal(loose_flat)
	assert_float(air_flat).is_less(0.2)

	# Apachamiento progresivo continuo al quitar carga con el gato (1.0 -> 0.5 -> 0.0)
	var load_full: float = TirePressureSim.compute_flatness(s, true, true, 1.0)
	var load_half: float = TirePressureSim.compute_flatness(s, true, true, 0.5)
	var load_zero: float = TirePressureSim.compute_flatness(s, true, true, 0.0)
	assert_float(load_full).is_greater(load_half)
	assert_float(load_half).is_greater(load_zero)


func test_physics_props_bounce_and_radius_depend_on_psi() -> void:
	var s_firm := TireState.new()
	s_firm.psi = 32.0
	var p_firm: Dictionary = TirePressureSim.compute_physics_props(s_firm)

	var s_flat := TireState.new()
	s_flat.psi = 0.0
	var p_flat: Dictionary = TirePressureSim.compute_physics_props(s_flat)

	assert_float(float(p_firm["bounce"])).is_greater(0.4)
	assert_float(float(p_flat["bounce"])).is_less(0.1)
	assert_float(float(p_firm["collision_radius"])).is_equal_approx(0.33, 0.002)
	assert_float(float(p_flat["collision_radius"])).is_less(0.27)
	assert_float(float(p_flat["linear_damp"])).is_greater(float(p_firm["linear_damp"]))


func test_deflate_slowly_and_overpressure_burst() -> void:
	var s := TireState.new()
	s.repaired = true
	s.psi = 32.0

	var after_deflate: float = TirePressureSim.evaluate_deflate(s, 1.0)
	assert_float(after_deflate).is_less(32.0)
	assert_float(after_deflate).is_greater(20.0)
	assert_float(TirePressureSim.evaluate_deflate(s, 20.0)).is_equal_approx(0.0, 0.001)

	# Inflar hasta reventar
	var burst_limit: float = TirePressureSim.get_effective_burst_psi(s)
	s.psi = burst_limit - 1.0
	var res: Dictionary = TirePressureSim.evaluate_inflate(s, 0.5)
	assert_bool(bool(res["burst"])).is_true()
	TirePressureSim.apply_inflate(s, res)
	assert_int(s.damage_type).is_equal(TireState.DamageType.BLOWN_OUT)
	assert_float(s.psi).is_equal_approx(0.0, 0.001)
