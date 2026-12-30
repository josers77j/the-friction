class_name TestBodyYawAndIk
extends GdUnitTestSuite


func test_free_neck_keeps_body_stationary_within_limit_and_drags_beyond() -> void:
	# Quieto y girando la cabeza 30°: el cuerpo NO debe girar
	var res_free: Dictionary = BodyYawSim.evaluate_body_yaw(0.0, deg_to_rad(30.0), 0.0, 0.016)
	assert_float(float(res_free["next_body_yaw"])).is_equal_approx(0.0, 0.0001)
	assert_float(float(res_free["neck_yaw"])).is_equal_approx(deg_to_rad(30.0), 0.0001)
	assert_bool(bool(res_free["turned_by_limit"])).is_false()

	# Girando más allá de +55° (a +75°): el cuerpo se arrastra a +20° manteniendo cuello en +55°
	var res_pos: Dictionary = BodyYawSim.evaluate_body_yaw(0.0, deg_to_rad(75.0), 0.0, 0.016)
	assert_float(float(res_pos["next_body_yaw"])).is_equal_approx(deg_to_rad(20.0), 0.001)
	assert_float(float(res_pos["neck_yaw"])).is_equal_approx(deg_to_rad(55.0), 0.001)
	assert_bool(bool(res_pos["turned_by_limit"])).is_true()

	# Girando hacia el otro lado (-75°): el cuerpo se arrastra a -20°
	var res_neg: Dictionary = BodyYawSim.evaluate_body_yaw(0.0, deg_to_rad(-75.0), 0.0, 0.016)
	assert_float(float(res_neg["next_body_yaw"])).is_equal_approx(deg_to_rad(-20.0), 0.001)
	assert_bool(bool(res_neg["turned_by_limit"])).is_true()

	# Al caminar, el cuerpo se alinea suavemente hacia la cabeza
	var body_yaw: float = 0.0
	for i in range(25):
		var r_walk: Dictionary = BodyYawSim.evaluate_body_yaw(body_yaw, deg_to_rad(40.0), 3.0, 0.05)
		body_yaw = float(r_walk["next_body_yaw"])
	assert_float(body_yaw).is_equal_approx(deg_to_rad(40.0), 0.02)


func test_two_bone_ik_preserves_bone_lengths_and_bends_toward_pole() -> void:
	var shoulder := Vector3(0.22, 1.36, 0.08)
	var pole := Vector3(0.75, -0.55, 0.45)
	var upper_len: float = 0.31
	var lower_len: float = 0.29

	# Alcance normal
	var hand_normal := Vector3(0.24, 1.15, -0.30)
	var r1: Dictionary = TwoBoneIkSim.solve_elbow(shoulder, hand_normal, pole, upper_len, lower_len)
	var elbow1: Vector3 = r1["elbow"]
	var hand1: Vector3 = r1["hand"]
	assert_bool(elbow1.is_finite()).is_true()
	assert_float(shoulder.distance_to(elbow1)).is_equal_approx(upper_len, 0.002)
	assert_float(elbow1.distance_to(hand1)).is_equal_approx(lower_len, 0.002)
	assert_float(elbow1.x).is_greater(shoulder.x)

	# Alcance sobre-extendido: se sujeta sin NaN manteniendo longitudes exactas
	var hand_far := Vector3(0.24, 1.20, -2.5)
	var r2: Dictionary = TwoBoneIkSim.solve_elbow(shoulder, hand_far, pole, upper_len, lower_len)
	var elbow2: Vector3 = r2["elbow"]
	var hand2: Vector3 = r2["hand"]
	assert_bool(elbow2.is_finite()).is_true()
	assert_bool(hand2.is_finite()).is_true()
	assert_float(shoulder.distance_to(elbow2)).is_equal_approx(upper_len, 0.002)
	assert_float(elbow2.distance_to(hand2)).is_equal_approx(lower_len, 0.002)


func test_look_down_widens_neck_limit_and_wall_retract_math() -> void:
	assert_float(BodyYawSim.get_neck_limit_deg(0.0)).is_equal_approx(55.0, 0.01)
	assert_float(BodyYawSim.get_neck_limit_deg(deg_to_rad(-65.0))).is_equal_approx(75.0, 0.01)

	# Mirando abajo (-65°), girar 70° la cabeza NO debe girar el cuerpo
	var limit_down: float = BodyYawSim.get_neck_limit_deg(deg_to_rad(-65.0))
	var res_down: Dictionary = BodyYawSim.evaluate_body_yaw(0.0, deg_to_rad(70.0), 0.0, 0.016, limit_down)
	assert_float(float(res_down["next_body_yaw"])).is_equal_approx(0.0, 0.001)
	assert_bool(bool(res_down["turned_by_limit"])).is_false()

	# Fórmula de retracción de manos contra paredes
	assert_float(Hands.evaluate_wall_retract(false, 0.0, 0.68, 0.78)).is_equal_approx(0.0, 0.001)
	assert_float(Hands.evaluate_wall_retract(true, 0.95, 0.68, 0.78)).is_equal_approx(0.0, 0.001)
	assert_float(Hands.evaluate_wall_retract(true, 0.35, 0.68, 0.78)).is_greater(0.5)
	assert_float(Hands.evaluate_wall_retract(true, 0.05, 0.68, 0.78)).is_equal_approx(1.0, 0.001)
