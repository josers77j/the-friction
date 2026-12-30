class_name TestJackSim
extends GdUnitTestSuite

var _balance: WheelRemovalBalance


func before_test() -> void:
	_balance = load("res://data/balance/wheel_removal_balance.tres") as WheelRemovalBalance


func test_pump_with_open_valve_does_not_raise_and_warns() -> void:
	var jack := JackState.new()
	jack.placed = true
	jack.valve_locked = false
	jack.lift_progress = 0.0

	var res: Dictionary = JackSim.evaluate_pump(jack, _balance)

	assert_int(int(res["outcome"])).is_equal(JackSim.PumpOutcome.VALVE_OPEN)
	assert_str(String(res["note_key"])).is_equal("MSG_JACK_VALVE_OPEN")
	assert_float(float(res["next_lift_progress"])).is_equal_approx(0.0, 0.001)
	assert_float(jack.lift_progress).is_equal_approx(0.0, 0.001)


func test_lock_valve_pump_to_max_then_open_and_lower() -> void:
	var jack := JackState.new()
	jack.placed = true

	var locked: bool = JackSim.toggle_valve(jack)
	assert_bool(locked).is_true()

	for i in range(5):
		var res: Dictionary = JackSim.evaluate_pump(jack, _balance)
		assert_int(int(res["outcome"])).is_equal(JackSim.PumpOutcome.RAISED)
		JackSim.apply_pump(jack, res)

	assert_float(jack.lift_progress).is_equal_approx(1.0, 0.001)

	var res_max: Dictionary = JackSim.evaluate_pump(jack, _balance)
	assert_int(int(res_max["outcome"])).is_equal(JackSim.PumpOutcome.ALREADY_MAX)

	# Abrir válvula y bajar progresivamente
	var now_locked: bool = JackSim.toggle_valve(jack)
	assert_bool(now_locked).is_false()
	var lowered: float = JackSim.evaluate_lower(jack, 0.5, _balance)
	assert_float(lowered).is_less(1.0)
	assert_float(lowered).is_greater(0.0)

	var lowered_zero: float = JackSim.evaluate_lower(jack, 5.0, _balance)
	assert_float(lowered_zero).is_equal_approx(0.0, 0.001)


func test_release_step_lowers_partially_and_smooth_display_converges() -> void:
	var jack := JackState.new()
	jack.placed = true
	jack.valve_locked = true
	jack.lift_progress = 1.0

	var partial: float = JackSim.evaluate_release_step(jack, 0.5, _balance)
	assert_float(partial).is_less(1.0)
	assert_float(partial).is_greater(0.0)
	assert_float(partial).is_equal_approx(1.0 - _balance.jack_lower_speed * 0.5, 0.001)

	var display: float = 0.0
	for i in range(20):
		display = JackSim.evaluate_smooth_display(display, 0.6, 0.05, _balance.jack_rise_smooth)
	assert_float(display).is_equal_approx(0.6, 0.01)
	assert_float(_balance.jack_lower_speed).is_greater_equal(0.8)
