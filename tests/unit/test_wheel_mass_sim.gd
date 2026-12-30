class_name TestWheelMassSim
extends GdUnitTestSuite


func test_mass_depends_on_assembly_rim_material_ply_and_air() -> void:
	var forged_4 := TireState.new()
	forged_4.rim_material = TireState.RimMaterial.FORGED
	forged_4.ply_rating = 4
	forged_4.psi = 32.0

	var alloy_4 := TireState.new()
	alloy_4.rim_material = TireState.RimMaterial.ALLOY
	alloy_4.ply_rating = 4
	alloy_4.psi = 32.0

	var steel_14 := TireState.new()
	steel_14.rim_material = TireState.RimMaterial.STEEL
	steel_14.ply_rating = 14
	steel_14.psi = 32.0

	var tire_only := TireState.new()
	tire_only.assembly_state = TireState.AssemblyState.TIRE_ONLY
	tire_only.ply_rating = 4

	var rim_only := TireState.new()
	rim_only.assembly_state = TireState.AssemblyState.RIM_ONLY
	rim_only.rim_material = TireState.RimMaterial.ALLOY

	assert_float(WheelMassSim.compute_mass_kg(steel_14)).is_greater(WheelMassSim.compute_mass_kg(alloy_4))
	assert_float(WheelMassSim.compute_mass_kg(alloy_4)).is_greater(WheelMassSim.compute_mass_kg(forged_4))
	assert_float(WheelMassSim.compute_mass_kg(alloy_4)).is_greater(WheelMassSim.compute_mass_kg(tire_only))
	assert_float(WheelMassSim.compute_mass_kg(alloy_4)).is_greater(WheelMassSim.compute_mass_kg(rim_only))


func test_heavy_wheel_reduces_lift_height_speed_and_push_and_blocked_velocity() -> void:
	var light := TireState.new()
	light.assembly_state = TireState.AssemblyState.RIM_ONLY
	light.rim_material = TireState.RimMaterial.FORGED

	var heavy := TireState.new()
	heavy.assembly_state = TireState.AssemblyState.FULL_WHEEL
	heavy.rim_material = TireState.RimMaterial.STEEL
	heavy.ply_rating = 14
	heavy.psi = 4.0

	var h_light: Dictionary = WheelMassSim.compute_handling_profile(light)
	var h_heavy: Dictionary = WheelMassSim.compute_handling_profile(heavy)

	assert_float(float(h_light["max_lift_offset_y"])).is_greater(float(h_heavy["max_lift_offset_y"]) + 0.4)
	assert_float(float(h_light["carry_speed_mult"])).is_greater(float(h_heavy["carry_speed_mult"]) + 0.2)
	assert_float(float(h_light["push_impulse_mult"])).is_greater(float(h_heavy["push_impulse_mult"]) + 0.3)

	# Bloqueo de avance contra pared (normal apunta hacia +Z, avanzar hacia -Z se frena, retroceder +Z se permite)
	var blocked_fwd: Vector3 = Hands.evaluate_blocked_velocity(Vector3(1.0, 0.0, -3.0), Vector3(0.0, 0.0, 1.0))
	assert_float(blocked_fwd.z).is_equal_approx(0.0, 0.001)
	assert_float(blocked_fwd.x).is_equal_approx(1.0, 0.001)

	var allowed_back: Vector3 = Hands.evaluate_blocked_velocity(Vector3(0.0, 0.0, 2.5), Vector3(0.0, 0.0, 1.0))
	assert_float(allowed_back.z).is_equal_approx(2.5, 0.001)
