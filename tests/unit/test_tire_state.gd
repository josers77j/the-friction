class_name TestTireState
extends GdUnitTestSuite


func test_angle_diff_wraparound() -> void:
	assert_float(TireState.angle_diff(355.0, 5.0)).is_equal_approx(10.0, 0.001)
	assert_float(TireState.angle_diff(5.0, 355.0)).is_equal_approx(10.0, 0.001)
	assert_float(TireState.angle_diff(180.0, 0.0)).is_equal_approx(180.0, 0.001)


func test_spray_hit_leak_tread_and_sidewall() -> void:
	var tire := TireState.new()
	tire.damage_type = TireState.DamageType.NAIL_TREAD
	tire.leak_angle_deg = 355.0

	assert_bool(tire.is_spray_hit_leak(5.0, true)).is_true()
	assert_bool(tire.is_spray_hit_leak(30.0, true)).is_false()
	assert_bool(tire.is_spray_hit_leak(5.0, false)).is_false()

	var sidewall_tire := TireState.new()
	sidewall_tire.damage_type = TireState.DamageType.SIDEWALL_CUT
	sidewall_tire.leak_angle_deg = 90.0
	assert_bool(sidewall_tire.is_spray_hit_leak(95.0, false)).is_true()
	assert_bool(sidewall_tire.is_spray_hit_leak(95.0, true)).is_false()


func test_random_generation_deterministic_and_in_range() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42

	for i in range(100):
		var tire: TireState = TireState.random(rng)
		assert_float(tire.leak_angle_deg).is_greater_equal(0.0)
		assert_float(tire.leak_angle_deg).is_less(360.0)
		if tire.is_on_sidewall():
			assert_float(tire.leak_size_mm).is_between(3.0, 10.0)
		else:
			assert_float(tire.leak_size_mm).is_between(1.0, 8.0)
