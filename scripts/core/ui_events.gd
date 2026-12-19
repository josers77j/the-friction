extends Node

signal prompt_changed(prompt_key: String, action_name: StringName)
signal message_requested(message_key: String, duration_sec: float)
signal help_toggled()


func emit_prompt_changed(prompt_key: String, action_name: StringName = &"interact") -> void:
	prompt_changed.emit(prompt_key, action_name)


func emit_message_requested(message_key: String, duration_sec: float = 2.5) -> void:
	message_requested.emit(message_key, duration_sec)


func emit_help_toggled() -> void:
	help_toggled.emit()
