extends SceneTree

const TireStateS = preload("res://scripts/sim/tire_state.gd")
const RepairS = preload("res://scripts/sim/repair.gd")
const RepairResultS = preload("res://scripts/sim/repair_result.gd")
const CustomerRequestS = preload("res://scripts/sim/customer_request.gd")

var _failures: int = 0


func _check(condition: bool, name: String, detail: String = "") -> void:
	if condition:
		print("PASS: %s" % name)
	else:
		_failures += 1
		printerr("FAIL: %s %s" % [name, detail])


func _initialize() -> void:
	_test_angle_and_spray()
	_test_new_tire()
	_test_sidewall_bad_practice()
	_test_blind_vs_found_repair()
	_test_method_ordering()
	_test_random_generation()

	if _failures == 0:
		print("ALL TESTS PASSED")
		quit(0)
	else:
		printerr("%d TEST(S) FAILED" % _failures)
		quit(1)


func _test_angle_and_spray() -> void:
	var diff: float = TireStateS.angle_diff(355.0, 5.0)
	_check(absf(diff - 10.0) < 0.001, "angle_diff wraparound", "got %s" % diff)

	var tire = TireStateS.new()
	tire.damage_type = TireStateS.DamageType.NAIL_TREAD
	tire.leak_angle_deg = 355.0

	_check(tire.is_spray_hit_leak(5.0, true), "spray hits leak across 0 deg on tread")
	_check(not tire.is_spray_hit_leak(30.0, true), "spray misses leak at 30 deg")
	_check(not tire.is_spray_hit_leak(5.0, false), "spray misses tread leak when spraying sidewall")


func _test_new_tire() -> void:
	var tire = TireStateS.new()
	tire.damage_type = TireStateS.DamageType.SIDEWALL_CUT
	tire.leak_size_mm = 9.0
	tire.leak_found = false

	var res = RepairS.evaluate(tire, RepairS.Method.NEW_TIRE)
	_check(absf(res.quality - 1.0) < 0.001, "NEW_TIRE quality is 1.0", "got %s" % res.quality)
	_check(res.durability_days == 365, "NEW_TIRE durability is 365", "got %s" % res.durability_days)
	_check(res.works_now, "NEW_TIRE works_now is true")


func _test_sidewall_bad_practice() -> void:
	var tire = TireStateS.new()
	tire.damage_type = TireStateS.DamageType.SIDEWALL_CUT
	tire.leak_size_mm = 4.0
	tire.leak_found = true

	var res = RepairS.evaluate(tire, RepairS.Method.PATCH)
	_check(res.works_now, "SIDEWALL + PATCH works_now is true")
	_check(res.quality < 0.3, "SIDEWALL + PATCH quality < 0.3", "got %s" % res.quality)

	var has_bad_practice := false
	for note in res.notes:
		if "Mala práctica" in note:
			has_bad_practice = true
			break
	_check(has_bad_practice, "SIDEWALL + PATCH notes contain 'Mala práctica'", str(res.notes))


func _test_blind_vs_found_repair() -> void:
	var tire_found = TireStateS.new()
	tire_found.damage_type = TireStateS.DamageType.NAIL_TREAD
	tire_found.leak_size_mm = 3.0
	tire_found.leak_found = true
	var res_found = RepairS.evaluate(tire_found, RepairS.Method.PATCH)
	_check(absf(res_found.quality - 0.8) < 0.001, "NAIL size 3 PATCH found quality == 0.8", "got %s" % res_found.quality)

	var tire_blind = TireStateS.new()
	tire_blind.damage_type = TireStateS.DamageType.NAIL_TREAD
	tire_blind.leak_size_mm = 3.0
	tire_blind.leak_found = false
	var res_blind = RepairS.evaluate(tire_blind, RepairS.Method.PATCH)
	_check(absf(res_blind.quality - 0.4) < 0.001, "NAIL size 3 PATCH blind quality == 0.4", "got %s" % res_blind.quality)


func _test_method_ordering() -> void:
	var t1 = TireStateS.new()
	t1.damage_type = TireStateS.DamageType.NAIL_TREAD
	t1.leak_size_mm = 3.0
	t1.leak_found = true
	var r_plug = RepairS.evaluate(t1, RepairS.Method.PLUG)

	var t2 = TireStateS.new()
	t2.damage_type = TireStateS.DamageType.NAIL_TREAD
	t2.leak_size_mm = 3.0
	t2.leak_found = true
	var r_patch = RepairS.evaluate(t2, RepairS.Method.PATCH)

	var t3 = TireStateS.new()
	t3.damage_type = TireStateS.DamageType.NAIL_TREAD
	t3.leak_size_mm = 3.0
	t3.leak_found = true
	var r_pp = RepairS.evaluate(t3, RepairS.Method.PATCH_PLUG)

	_check(
		r_pp.quality > r_patch.quality and r_patch.quality > r_plug.quality,
		"NAIL found ordering PATCH_PLUG > PATCH > PLUG",
		"got %s, %s, %s" % [r_pp.quality, r_patch.quality, r_plug.quality]
	)


func _test_random_generation() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var all_ok := true
	var err_detail := ""

	for i in range(100):
		var tire = TireStateS.random(rng)
		if tire.leak_angle_deg < 0.0 or tire.leak_angle_deg >= 360.0:
			all_ok = false
			err_detail = "angle out of range: %s" % tire.leak_angle_deg
			break
		if tire.is_on_sidewall():
			if tire.leak_size_mm < 3.0 or tire.leak_size_mm > 10.0:
				all_ok = false
				err_detail = "sidewall size out of range: %s" % tire.leak_size_mm
				break
		else:
			if tire.leak_size_mm < 1.0 or tire.leak_size_mm > 8.0:
				all_ok = false
				err_detail = "tread size out of range: %s" % tire.leak_size_mm
				break

	_check(all_ok, "100 random TireState with seed 42 within valid ranges", err_detail)
