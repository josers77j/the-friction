class_name TestInputFormatter
extends GdUnitTestSuite


func before_test() -> void:
	TranslationServer.set_locale("es")


func test_project_input_map_has_expected_actions() -> void:
	for action_name in [
		&"move_forward", &"move_back", &"move_left", &"move_right",
		&"look_left", &"look_right", &"look_up", &"look_down",
		&"interact", &"hand_left", &"hand_right", &"toggle_help",
	]:
		assert_bool(InputMap.has_action(action_name)).is_true()


func test_format_interact_label_for_keyboard_and_gamepad() -> void:
	var kb_label: String = InputPromptFormatter.get_action_label(
		&"interact", InputPromptFormatter.DEVICE_KEYBOARD_MOUSE
	)
	var gp_label: String = InputPromptFormatter.get_action_label(
		&"interact", InputPromptFormatter.DEVICE_GAMEPAD
	)

	assert_str(kb_label).is_equal("E")
	assert_str(gp_label).is_equal("A")


func test_format_prompt_combines_label_and_translation() -> void:
	var formatted: String = InputPromptFormatter.format_prompt(
		"PROMPT_TEST_INTERACT", &"interact", InputPromptFormatter.DEVICE_KEYBOARD_MOUSE
	)
	assert_str(formatted).is_equal("[E] Inspeccionar objeto de prueba")
