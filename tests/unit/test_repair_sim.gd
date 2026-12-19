class_name TestRepairSim
extends GdUnitTestSuite

var _balance: RepairBalance


func before_test() -> void:
	_balance = load("res://data/balance/repair_balance.tres") as RepairBalance


func test_evaluate_is_pure_and_does_not_mutate_tire() -> void:
	var tire := TireState.new()
	tire.damage_type = TireState.DamageType.NAIL_TREAD
	tire.leak_size_mm = 3.0
	tire.leak_found = true

	var res: RepairResult = RepairSim.evaluate(tire, RepairSim.Method.PATCH, _balance)

	assert_bool(tire.repaired).is_false()
	assert_int(tire.applied_method).is_equal(-1)
	assert_float(res.quality).is_equal_approx(0.8, 0.001)

	RepairSim.apply(tire, res)
	assert_bool(tire.repaired).is_true()
	assert_int(tire.applied_method).is_equal(RepairSim.Method.PATCH)


func test_new_tire_full_quality_and_durability() -> void:
	var tire := TireState.new()
	tire.damage_type = TireState.DamageType.SIDEWALL_CUT
	tire.leak_size_mm = 9.0
	tire.leak_found = false

	var res: RepairResult = RepairSim.evaluate(tire, RepairSim.Method.NEW_TIRE, _balance)

	assert_float(res.quality).is_equal_approx(1.0, 0.001)
	assert_int(res.durability_days).is_equal(365)
	assert_bool(res.works_now).is_true()


func test_sidewall_patch_bad_practice_note_key() -> void:
	var tire := TireState.new()
	tire.damage_type = TireState.DamageType.SIDEWALL_CUT
	tire.leak_size_mm = 4.0
	tire.leak_found = true

	var res: RepairResult = RepairSim.evaluate(tire, RepairSim.Method.PATCH, _balance)

	assert_bool(res.works_now).is_true()
	assert_float(res.quality).is_less(0.3)
	assert_bool(res.note_keys.has("NOTE_SIDEWALL_BAD_PRACTICE")).is_true()


func test_blind_vs_found_repair() -> void:
	var tire_found := TireState.new()
	tire_found.damage_type = TireState.DamageType.NAIL_TREAD
	tire_found.leak_size_mm = 3.0
	tire_found.leak_found = true
	var res_found: RepairResult = RepairSim.evaluate(tire_found, RepairSim.Method.PATCH, _balance)

	var tire_blind := TireState.new()
	tire_blind.damage_type = TireState.DamageType.NAIL_TREAD
	tire_blind.leak_size_mm = 3.0
	tire_blind.leak_found = false
	var res_blind: RepairResult = RepairSim.evaluate(tire_blind, RepairSim.Method.PATCH, _balance)

	assert_float(res_found.quality).is_equal_approx(0.8, 0.001)
	assert_float(res_blind.quality).is_equal_approx(0.4, 0.001)
	assert_bool(res_blind.note_keys.has("NOTE_BLIND_REPAIR")).is_true()


func test_method_quality_ordering() -> void:
	var tire := TireState.new()
	tire.damage_type = TireState.DamageType.NAIL_TREAD
	tire.leak_size_mm = 3.0
	tire.leak_found = true

	var r_plug: RepairResult = RepairSim.evaluate(tire, RepairSim.Method.PLUG, _balance)
	var r_patch: RepairResult = RepairSim.evaluate(tire, RepairSim.Method.PATCH, _balance)
	var r_pp: RepairResult = RepairSim.evaluate(tire, RepairSim.Method.PATCH_PLUG, _balance)

	assert_float(r_pp.quality).is_greater(r_patch.quality)
	assert_float(r_patch.quality).is_greater(r_plug.quality)


func test_balance_resource_overrides_calculation() -> void:
	var custom_balance := RepairBalance.new()
	custom_balance.nail_tread_quality = [0.25, 0.5, 0.75, 1.0]
	custom_balance.method_material_cost = [10, 20, 30, 100]

	var tire := TireState.new()
	tire.damage_type = TireState.DamageType.NAIL_TREAD
	tire.leak_size_mm = 2.0
	tire.leak_found = true

	var res: RepairResult = RepairSim.evaluate(tire, RepairSim.Method.PLUG, custom_balance)

	assert_float(res.quality).is_equal_approx(0.25, 0.001)
	assert_int(res.material_cost).is_equal(10)
