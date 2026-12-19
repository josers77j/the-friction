class_name InputSetup
extends RefCounted

static var using_gamepad: bool = false


static func track_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		using_gamepad = true
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.25:
		using_gamepad = true
	elif event is InputEventKey and event.pressed:
		using_gamepad = false
	elif event is InputEventMouseButton and event.pressed:
		using_gamepad = false
	elif event is InputEventMouseMotion and event.relative.length_squared() > 4.0:
		using_gamepad = false


static func ensure() -> void:
	_add_action("move_forward", [_key(KEY_W), _axis(JOY_AXIS_LEFT_Y, -1.0)])
	_add_action("move_back", [_key(KEY_S), _axis(JOY_AXIS_LEFT_Y, 1.0)])
	_add_action("move_left", [_key(KEY_A), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_add_action("move_right", [_key(KEY_D), _axis(JOY_AXIS_LEFT_X, 1.0)])

	_add_action("look_left", [_axis(JOY_AXIS_RIGHT_X, -1.0)])
	_add_action("look_right", [_axis(JOY_AXIS_RIGHT_X, 1.0)])
	_add_action("look_up", [_axis(JOY_AXIS_RIGHT_Y, -1.0)])
	_add_action("look_down", [_axis(JOY_AXIS_RIGHT_Y, 1.0)])

	_add_action("interact", [_key(KEY_E), _joy_btn(JOY_BUTTON_A)])
	_add_action("hand_left", [_mouse_btn(MOUSE_BUTTON_LEFT), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)])
	_add_action("hand_right", [_mouse_btn(MOUSE_BUTTON_RIGHT), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)])

	_add_action("repair_1", [_key(KEY_1), _joy_btn(JOY_BUTTON_DPAD_LEFT)])
	_add_action("repair_2", [_key(KEY_2), _joy_btn(JOY_BUTTON_DPAD_UP)])
	_add_action("repair_3", [_key(KEY_3), _joy_btn(JOY_BUTTON_DPAD_RIGHT)])
	_add_action("repair_4", [_key(KEY_4), _joy_btn(JOY_BUTTON_DPAD_DOWN)])

	_add_action("spawn_tire", [_key(KEY_R), _joy_btn(JOY_BUTTON_BACK)])
	_add_action("toggle_help", [_key(KEY_F1), _joy_btn(JOY_BUTTON_Y)])


static func _add_action(action_name: String, events: Array[InputEvent]) -> void:
	if InputMap.has_action(action_name):
		return
	InputMap.add_action(action_name, 0.2)
	for ev in events:
		InputMap.action_add_event(action_name, ev)


static func _key(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	return ev


static func _mouse_btn(button: MouseButton) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	return ev


static func _joy_btn(button: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	return ev


static func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	return ev
