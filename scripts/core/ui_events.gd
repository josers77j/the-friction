extends Node

signal prompt_changed(prompt_key: String, action_name: StringName)
signal dual_prompt_changed(
	primary_key: String,
	primary_action: StringName,
	secondary_key: String,
	secondary_action: StringName
)
signal message_requested(message_key: String, duration_sec: float)
signal message_formatted_requested(message_key: String, args: Array, duration_sec: float)
signal help_toggled()
signal tool_changed(tool_name_key: String)
signal belt_changed(slot_name_keys: Array[String], max_slots: int)
signal lug_nuts_changed(count: int)
signal intro_menu_changed(is_visible: bool)
signal game_started()
signal inspect_mode_changed(active: bool, tools: Array[Dictionary], active_tool: int)
signal inspect_progress_changed(ratio: float, label_key: String, visible_bar: bool)
signal inspect_tool_selected(tool_type: int)
signal inspect_exit_requested()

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


func emit_message_formatted_requested(
	message_key: String,
	args: Array,
	duration_sec: float = 2.5
) -> void:
	message_formatted_requested.emit(message_key, args, duration_sec)


func emit_help_toggled() -> void:
	help_toggled.emit()


func emit_tool_changed(tool_name_key: String) -> void:
	tool_changed.emit(tool_name_key)


func emit_belt_changed(slot_name_keys: Array[String], max_slots: int) -> void:
	belt_changed.emit(slot_name_keys, max_slots)


func emit_lug_nuts_changed(count: int) -> void:
	lug_nuts_changed.emit(count)


func emit_intro_menu_changed(is_visible: bool) -> void:
	intro_menu_visible = is_visible
	intro_menu_changed.emit(is_visible)


func emit_game_started() -> void:
	game_started.emit()


func emit_inspect_mode_changed(active: bool, tools: Array[Dictionary], active_tool: int) -> void:
	inspect_mode_changed.emit(active, tools, active_tool)


func emit_inspect_progress_changed(ratio: float, label_key: String, visible_bar: bool) -> void:
	inspect_progress_changed.emit(ratio, label_key, visible_bar)


func emit_inspect_tool_selected(tool_type: int) -> void:
	inspect_tool_selected.emit(tool_type)


func emit_inspect_exit_requested() -> void:
	inspect_exit_requested.emit()
