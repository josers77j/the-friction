class_name TestWheelHubSim
extends GdUnitTestSuite

var _balance: WheelRemovalBalance


func before_test() -> void:
	_balance = load("res://data/balance/wheel_removal_balance.tres") as WheelRemovalBalance


func test_evaluate_is_pure_and_does_not_mutate_hub() -> void:
	var hub := WheelHubState.new()
	hub.lug_nuts_remaining = 5
	hub.seized_resistance = 100.0

	var res: WheelHubStepResult = WheelHubSim.evaluate(hub, WheelHubSim.ActionKind.REMOVE_LUG, true, _balance)

	assert_int(hub.lug_nuts_remaining).is_equal(5)
	assert_int(res.next_lug_nuts).is_equal(4)
	assert_int(res.outcome).is_equal(WheelHubSim.Outcome.LUG_REMOVED)

	WheelHubSim.apply(hub, res)
	assert_int(hub.lug_nuts_remaining).is_equal(4)


func test_removing_all_lugs_without_lifting_is_allowed_but_held_by_weight() -> void:
	var hub := WheelHubState.new()
	hub.lug_nuts_remaining = 1
	hub.seized_resistance = 0.0

	var res: WheelHubStepResult = WheelHubSim.evaluate(hub, WheelHubSim.ActionKind.REMOVE_LUG, false, _balance)
	WheelHubSim.apply(hub, res)

	assert_int(hub.lug_nuts_remaining).is_equal(0)
	assert_bool(hub.detached).is_false()
	assert_int(res.outcome).is_equal(WheelHubSim.Outcome.HELD_BY_CAR_WEIGHT)
	assert_str(res.note_key).is_equal("MSG_CAR_WEIGHT_HOLDING_WHEEL")


func test_unseized_wheel_detaches_on_last_lug_when_raised() -> void:
	var hub := WheelHubState.new()
	hub.lug_nuts_remaining = 1
	hub.seized_resistance = 0.0

	var res: WheelHubStepResult = WheelHubSim.evaluate(hub, WheelHubSim.ActionKind.REMOVE_LUG, true, _balance)
	WheelHubSim.apply(hub, res)

	assert_bool(hub.detached).is_true()
	assert_int(res.outcome).is_equal(WheelHubSim.Outcome.DETACHED)


func test_seized_wheel_kicks_vs_hammer_vs_oil_plus_hammer() -> void:
	# 1. Solo patadas
	var hub_kick := WheelHubState.new()
	hub_kick.lug_nuts_remaining = 0
	hub_kick.seized_resistance = 100.0
	var kicks: int = 0
	while not hub_kick.detached and kicks < 20:
		var r: WheelHubStepResult = WheelHubSim.evaluate(hub_kick, WheelHubSim.ActionKind.KICK, true, _balance)
		WheelHubSim.apply(hub_kick, r)
		kicks += 1
	assert_bool(hub_kick.detached).is_true()

	# 2. Solo martillo
	var hub_hammer := WheelHubState.new()
	hub_hammer.lug_nuts_remaining = 0
	hub_hammer.seized_resistance = 100.0
	var hammer_hits: int = 0
	while not hub_hammer.detached and hammer_hits < 20:
		var r2: WheelHubStepResult = WheelHubSim.evaluate(hub_hammer, WheelHubSim.ActionKind.HAMMER, true, _balance)
		WheelHubSim.apply(hub_hammer, r2)
		hammer_hits += 1
	assert_bool(hub_hammer.detached).is_true()
	assert_int(hammer_hits).is_less(kicks)

	# 3. Aceite + martillo (aún menos golpes)
	var hub_oiled := WheelHubState.new()
	hub_oiled.lug_nuts_remaining = 0
	hub_oiled.seized_resistance = 100.0
	var r_oil: WheelHubStepResult = WheelHubSim.evaluate(hub_oiled, WheelHubSim.ActionKind.APPLY_OIL, true, _balance)
	WheelHubSim.apply(hub_oiled, r_oil)
	assert_bool(hub_oiled.lubricated).is_true()
	assert_float(hub_oiled.seized_resistance).is_less(100.0)

	var oiled_hits: int = 0
	while not hub_oiled.detached and oiled_hits < 20:
		var r3: WheelHubStepResult = WheelHubSim.evaluate(hub_oiled, WheelHubSim.ActionKind.HAMMER, true, _balance)
		WheelHubSim.apply(hub_oiled, r3)
		oiled_hits += 1
	assert_bool(hub_oiled.detached).is_true()
	assert_int(oiled_hits).is_less(hammer_hits)
