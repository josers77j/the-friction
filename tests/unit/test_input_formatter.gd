class_name TestInputFormatter
extends GdUnitTestSuite


func before_test() -> void:
	TranslationServer.set_locale("es")


func test_project_input_map_has_expected_actions() -> void:
	for action_name in [
		&"move_forward", &"move_back", &"move_left", &"move_right",
		&"look_left", &"look_right", &"look_up", &"look_down",
		&"jump", &"crouch", &"interact", &"hand_left", &"hand_right",
		&"drop_tool", &"toggle_help",
	]:
		assert_bool(InputMap.has_action(action_name)).is_true()


func test_format_fps_labels_for_keyboard_and_gamepad() -> void:
	var kb := InputPromptFormatter.DEVICE_KEYBOARD_MOUSE
	var gp := InputPromptFormatter.DEVICE_GAMEPAD

	assert_str(InputPromptFormatter.get_action_label(&"interact", kb)).is_equal("E")
	assert_str(InputPromptFormatter.get_action_label(&"interact", gp)).is_equal("X")
	assert_str(InputPromptFormatter.get_action_label(&"jump", kb)).is_equal("Space")
	assert_str(InputPromptFormatter.get_action_label(&"jump", gp)).is_equal("A")
	assert_str(InputPromptFormatter.get_action_label(&"crouch", kb)).is_equal("C")
	assert_str(InputPromptFormatter.get_action_label(&"crouch", gp)).is_equal("B")
	assert_str(InputPromptFormatter.get_action_label(&"drop_tool", kb)).is_equal("G")
	assert_str(InputPromptFormatter.get_action_label(&"drop_tool", gp)).is_equal("LB")
	assert_str(InputPromptFormatter.get_action_label(&"hand_left", kb)).is_equal("Clic izq.")
	assert_str(InputPromptFormatter.get_action_label(&"hand_left", gp)).is_equal("RT")
	assert_str(InputPromptFormatter.get_action_label(&"hand_right", kb)).is_equal("Clic der.")
	assert_str(InputPromptFormatter.get_action_label(&"hand_right", gp)).is_equal("LT")


func test_format_prompt_combines_label_and_translation() -> void:
	var formatted: String = InputPromptFormatter.format_prompt(
		"PROMPT_TEST_INTERACT", &"interact", InputPromptFormatter.DEVICE_KEYBOARD_MOUSE
	)
	assert_str(formatted).is_equal("[E] Inspeccionar objeto de prueba")
