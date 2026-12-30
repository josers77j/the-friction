class_name InputPromptFormatter
extends RefCounted

const DEVICE_KEYBOARD_MOUSE: int = 0
const DEVICE_GAMEPAD: int = 1


static func get_action_label(action: StringName, device: int) -> String:
	if not InputMap.has_action(action):
		return TranslationServer.translate("INPUT_UNBOUND")

	var events: Array[InputEvent] = InputMap.action_get_events(action)
	for ev in events:
		if device == DEVICE_KEYBOARD_MOUSE:
			if ev is InputEventKey:
				var key_ev: InputEventKey = ev as InputEventKey
				var code: Key = key_ev.physical_keycode if key_ev.physical_keycode != KEY_NONE else key_ev.keycode
				return OS.get_keycode_string(code)
			if ev is InputEventMouseButton:
				return _format_mouse_button((ev as InputEventMouseButton).button_index)
		else:
			if ev is InputEventJoypadButton:
				return _format_joy_button((ev as InputEventJoypadButton).button_index)
			if ev is InputEventJoypadMotion:
				return _format_joy_axis((ev as InputEventJoypadMotion).axis)

	return TranslationServer.translate("INPUT_UNBOUND")


static func format_prompt(prompt_key: String, action: StringName, device: int) -> String:
	if prompt_key.is_empty():
		return ""
	if action == &"":
		return TranslationServer.translate(prompt_key)
	var label: String = get_action_label(action, device)
	var text: String = TranslationServer.translate(prompt_key)
	var pattern: String = TranslationServer.translate("PROMPT_FORMAT")
	return pattern % [label, text]


static func format_dual_prompt(
	primary_key: String,
	primary_action: StringName,
	secondary_key: String,
	secondary_action: StringName,
	device: int
) -> String:
	if secondary_key.is_empty():
		return format_prompt(primary_key, primary_action, device)
	if primary_key.is_empty():
		return format_prompt(secondary_key, secondary_action, device)
	var p_label: String = get_action_label(primary_action, device)
	var p_text: String = TranslationServer.translate(primary_key)
	var s_label: String = get_action_label(secondary_action, device)
	var s_text: String = TranslationServer.translate(secondary_key)
	var pattern: String = TranslationServer.translate("PROMPT_DUAL_FORMAT")
	return pattern % [p_label, p_text, s_label, s_text]


static func _format_mouse_button(button: MouseButton) -> String:
	match button:
		MOUSE_BUTTON_LEFT:
			return TranslationServer.translate("INPUT_MOUSE_LEFT")
		MOUSE_BUTTON_RIGHT:
			return TranslationServer.translate("INPUT_MOUSE_RIGHT")
		_:
			return TranslationServer.translate("INPUT_UNBOUND")


static func _format_joy_button(button: JoyButton) -> String:
	match button:
		JOY_BUTTON_A:
			return TranslationServer.translate("INPUT_JOY_A")
		JOY_BUTTON_B:
			return TranslationServer.translate("INPUT_JOY_B")
		JOY_BUTTON_X:
			return TranslationServer.translate("INPUT_JOY_X")
		JOY_BUTTON_Y:
			return TranslationServer.translate("INPUT_JOY_Y")
		JOY_BUTTON_LEFT_SHOULDER:
			return TranslationServer.translate("INPUT_JOY_LB")
		JOY_BUTTON_RIGHT_SHOULDER:
			return TranslationServer.translate("INPUT_JOY_RB")
		JOY_BUTTON_DPAD_LEFT:
			return TranslationServer.translate("INPUT_JOY_DPAD_LEFT")
		JOY_BUTTON_DPAD_UP:
			return TranslationServer.translate("INPUT_JOY_DPAD_UP")
		JOY_BUTTON_DPAD_RIGHT:
			return TranslationServer.translate("INPUT_JOY_DPAD_RIGHT")
		JOY_BUTTON_DPAD_DOWN:
			return TranslationServer.translate("INPUT_JOY_DPAD_DOWN")
		JOY_BUTTON_BACK:
			return TranslationServer.translate("INPUT_JOY_BACK")
		_:
			return TranslationServer.translate("INPUT_UNBOUND")


static func _format_joy_axis(axis: JoyAxis) -> String:
	match axis:
		JOY_AXIS_TRIGGER_LEFT:
			return TranslationServer.translate("INPUT_JOY_LT")
		JOY_AXIS_TRIGGER_RIGHT:
			return TranslationServer.translate("INPUT_JOY_RT")
		JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y:
			return TranslationServer.translate("INPUT_JOY_STICK_LEFT")
		JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y:
			return TranslationServer.translate("INPUT_JOY_STICK_RIGHT")
		_:
			return TranslationServer.translate("INPUT_UNBOUND")
