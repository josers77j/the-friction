extends Node

signal prompt_changed(prompt_key: String, action_name: StringName)
signal dual_prompt_changed(
	primary_key: String,
	primary_action: StringName,
	secondary_key: String,
	secondary_action: StringName
)
signal message_requested(message_key: String, duration_sec: float)
signal help_toggled()
signal tool_changed(tool_name_key: String)
signal lug_nuts_changed(count: int)
signal intro_menu_changed(is_visible: bool)
signal game_started()

var intro_menu_visible: bool = false


func emit_prompt_changed(prompt_key: String, action_name: StringName = &"interact") -> void:
	prompt_changed.emit(prompt_key, action_name)


func emit_dual_prompt_changed(
	primary_key: String,
	primary_action: StringName,
	secondary_key: String,
	secondary_action: StringName
) -> void:
	dual_prompt_changed.emit(primary_key, primary_action, secondary_key, secondary_action)


func emit_message_requested(message_key: String, duration_sec: float = 2.5) -> void:
	message_requested.emit(message_key, duration_sec)


func emit_help_toggled() -> void:
	help_toggled.emit()


func emit_tool_changed(tool_name_key: String) -> void:
	tool_changed.emit(tool_name_key)


func emit_lug_nuts_changed(count: int) -> void:
	lug_nuts_changed.emit(count)


func emit_intro_menu_changed(is_visible: bool) -> void:
	intro_menu_visible = is_visible
	intro_menu_changed.emit(is_visible)


func emit_game_started() -> void:
	game_started.emit()
