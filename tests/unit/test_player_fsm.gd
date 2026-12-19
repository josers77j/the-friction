class_name TestPlayerFsm
extends GdUnitTestSuite


class DummyState extends PlayerState:
	var log_ref: Array[String]
	var last_payload: Dictionary = {}

	func enter(payload: Dictionary = {}) -> void:
		last_payload = payload
		log_ref.append("%s:enter" % name)

	func exit() -> void:
		log_ref.append("%s:exit" % name)


func test_state_transitions_order_and_signal() -> void:
	var log_events: Array[String] = []
	var signal_events: Array[String] = []

	var fsm: PlayerStateMachine = auto_free(PlayerStateMachine.new())
	var state_a: DummyState = auto_free(DummyState.new())
	state_a.name = "StateA"
	state_a.log_ref = log_events
	var state_b: DummyState = auto_free(DummyState.new())
	state_b.name = "StateB"
	state_b.log_ref = log_events

	fsm.add_child(state_a)
	fsm.add_child(state_b)
	fsm.initial_state = NodePath("StateA")
	fsm.state_changed.connect(func(prev: StringName, curr: StringName) -> void:
		signal_events.append("%s->%s" % [String(prev), String(curr)])
	)

	fsm.initialize(null)
	assert_object(fsm.current_state).is_equal(state_a)

	var ok: bool = fsm.transition_to(&"StateB", {"speed": 42})
	assert_bool(ok).is_true()
	assert_object(fsm.current_state).is_equal(state_b)
	assert_dict(state_b.last_payload).contains_key_value("speed", 42)
	assert_array(log_events).contains_exactly(["StateA:enter", "StateA:exit", "StateB:enter"])
	assert_array(signal_events).contains_exactly(["->StateA", "StateA->StateB"])


func test_invalid_transition_keeps_current_state() -> void:
	var log_events: Array[String] = []
	var fsm: PlayerStateMachine = auto_free(PlayerStateMachine.new())
	var state_a: DummyState = auto_free(DummyState.new())
	state_a.name = "StateA"
	state_a.log_ref = log_events
	fsm.add_child(state_a)
	fsm.initial_state = NodePath("StateA")
	fsm.initialize(null)

	var ok: bool = fsm.transition_to(&"NonExistent")
	assert_bool(ok).is_false()
	assert_object(fsm.current_state).is_equal(state_a)
