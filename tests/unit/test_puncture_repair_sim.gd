class_name TestPunctureRepairSim
extends GdUnitTestSuite


func test_full_plug_repair_flow_with_80_20_seal_and_leak_rates() -> void:
	var ts := TireState.new()
	ts.damage_type = TireState.DamageType.NAIL_TREAD
	ts.puncture_stage = TireState.PunctureStage.OBJECT_EMBEDDED
	ts.leak_size_mm = 4.0
	ts.psi = 30.0
	ts.repaired = false

	# 1. Clavo clavado pierde aire moderadamente; al quitarlo con Tenazas fuga más rápido
	var psi_embedded: float = TirePressureSim.evaluate_leak(ts, 1.0)
	var a_nail: Dictionary = PunctureRepairSim.evaluate_action(ts, ToolTypes.Type.PLIERS)
	assert_bool(bool(a_nail["allowed"])).is_true()
	assert_str(String(a_nail["kind"])).is_equal("pull_nail")
	var c_nail: Dictionary = PunctureRepairSim.evaluate_completion(ts, ToolTypes.Type.PLIERS, 0.5)
	PunctureRepairSim.apply_completion(ts, c_nail)
	assert_int(ts.puncture_stage).is_equal(TireState.PunctureStage.HOLE_OPEN)

	var psi_open: float = TirePressureSim.evaluate_leak(ts, 1.0)
	assert_float(psi_open).is_less(psi_embedded)

	# 2. Escariar hoyo con Escariador -> HOLE_REAMED (fuga aún mayor hasta poner mecha)
	var c_ream: Dictionary = PunctureRepairSim.evaluate_completion(ts, ToolTypes.Type.REAMER, 0.5)
	PunctureRepairSim.apply_completion(ts, c_ream)
	assert_int(ts.puncture_stage).is_equal(TireState.PunctureStage.HOLE_REAMED)
	var psi_reamed: float = TirePressureSim.evaluate_leak(ts, 1.0)
	assert_float(psi_reamed).is_less(psi_open)

	# 3. Insertar mecha tras escariar: rápida (1.2s), 80% sella perfecto (0 fuga), 20% microfuga lenta
	var a_plug: Dictionary = PunctureRepairSim.evaluate_action(ts, ToolTypes.Type.PLUG_TOOL)
	assert_bool(bool(a_plug["allowed"])).is_true()
	assert_bool(bool(a_plug["is_hard"])).is_false()
	assert_float(float(a_plug["duration"])).is_equal_approx(PunctureRepairSim.DURATION_PLUG_REAMED, 0.01)

	# Caso 20% microfuga (rng_roll = 0.85 >= 0.80)
	var c_fail: Dictionary = PunctureRepairSim.evaluate_completion(ts, ToolTypes.Type.PLUG_TOOL, 0.85)
	PunctureRepairSim.apply_completion(ts, c_fail)
	assert_int(ts.puncture_stage).is_equal(TireState.PunctureStage.PLUGGED_SLOW_LEAK)
	assert_bool(ts.repaired).is_false()
	var psi_slow: float = TirePressureSim.evaluate_leak(ts, 1.0)
	assert_float(psi_slow).is_less(30.0)
	assert_float(psi_slow).is_greater(psi_embedded)

	# Retirar mecha defectuosa con Tenazas -> vuelve a HOLE_OPEN
	var c_pull_plug: Dictionary = PunctureRepairSim.evaluate_completion(ts, ToolTypes.Type.PLIERS, 0.5)
	PunctureRepairSim.apply_completion(ts, c_pull_plug)
	assert_int(ts.puncture_stage).is_equal(TireState.PunctureStage.HOLE_OPEN)

	# Re-escariar e insertar mecha con roll = 0.40 (< 0.80) -> PLUGGED_SEALED (0 fuga)
	PunctureRepairSim.apply_completion(ts, PunctureRepairSim.evaluate_completion(ts, ToolTypes.Type.REAMER, 0.5))
	PunctureRepairSim.apply_completion(ts, PunctureRepairSim.evaluate_completion(ts, ToolTypes.Type.PLUG_TOOL, 0.40))
	assert_int(ts.puncture_stage).is_equal(TireState.PunctureStage.PLUGGED_SEALED)
	assert_bool(ts.repaired).is_true()
	assert_float(TirePressureSim.evaluate_leak(ts, 5.0)).is_equal_approx(30.0, 0.001)


func test_unreamed_plug_is_allowed_but_harder_slower_and_less_reliable() -> void:
	var ts := TireState.new()
	ts.puncture_stage = TireState.PunctureStage.HOLE_OPEN
	ts.repaired = false

	var a_hard: Dictionary = PunctureRepairSim.evaluate_action(ts, ToolTypes.Type.PLUG_TOOL)
	assert_bool(bool(a_hard["allowed"])).is_true()
	assert_bool(bool(a_hard["is_hard"])).is_true()
	assert_float(float(a_hard["duration"])).is_greater(PunctureRepairSim.DURATION_PLUG_REAMED * 2.5)

	# Con roll = 0.60 (sellaría si estuviera escariada, pero sin escariar falla)
	var c_unreamed: Dictionary = PunctureRepairSim.evaluate_completion(ts, ToolTypes.Type.PLUG_TOOL, 0.60)
	PunctureRepairSim.apply_completion(ts, c_unreamed)
	assert_int(ts.puncture_stage).is_equal(TireState.PunctureStage.PLUGGED_SLOW_LEAK)

	# Despeje mínimo del cuerpo del jugador al cargar llantas siempre supera el radio de cápsula (0.35m)
	var clear_tread: float = Hands.compute_min_body_clearance(Vector3.RIGHT, Vector3.FORWARD, 1.14)
	var clear_rim: float = Hands.compute_min_body_clearance(Vector3.FORWARD, Vector3.FORWARD, 1.14)
	assert_float(clear_tread).is_greater(0.75)
	assert_float(clear_rim).is_greater(0.50)
	assert_float(clear_tread).is_greater(clear_rim)

	# Ajuste posicional anti-clipping ignora suelo, profundidades mínimas y nunca excede 2 cm/frame
	assert_vector(Hands.evaluate_pushback_step(0.3, Vector3.UP)).is_equal(Vector3.ZERO)
	assert_vector(Hands.evaluate_pushback_step(0.005, Vector3.BACK)).is_equal(Vector3.ZERO)
	var capped_step: Vector3 = Hands.evaluate_pushback_step(10.0, Vector3.BACK)
	assert_float(capped_step.length()).is_less_equal(0.0201)
	assert_float(capped_step.z).is_greater(0.015)

	# Herramienta incorrecta NO da pistas/spoilers (prompt_key vacío) y devuelve allowed=false
	var ts_nail := TireState.new()
	ts_nail.puncture_stage = TireState.PunctureStage.OBJECT_EMBEDDED
	var wrong_act: Dictionary = PunctureRepairSim.evaluate_action(ts_nail, ToolTypes.Type.HAMMER)
	assert_bool(bool(wrong_act["allowed"])).is_false()
	assert_str(String(wrong_act["prompt_key"])).is_empty()

	# Cada herramienta tiene ruta de ícono SVG válida
	for t_type in [
		ToolTypes.Type.NONE, ToolTypes.Type.PLIERS, ToolTypes.Type.REAMER,
		ToolTypes.Type.PLUG_TOOL, ToolTypes.Type.PSI_GAUGE, ToolTypes.Type.LUG_WRENCH,
	]:
		assert_str(ToolTypes.icon_path(t_type)).starts_with("res://assets/icons/icon_")
		assert_str(ToolTypes.icon_path(t_type)).ends_with(".svg")
