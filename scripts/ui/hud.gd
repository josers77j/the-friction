class_name Hud
extends CanvasLayer

@onready var _prompt_label: Label = $Root/PromptLabel
@onready var _message_label: Label = $Root/MessageLabel
@onready var _help_panel: PanelContainer = $Root/HelpPanel
@onready var _help_label: Label = $Root/HelpPanel/HelpMargin/HelpLabel

var _current_prompt_key: String = ""
var _current_action_name: StringName = &"interact"
var _message_timer: float = 0.0
var _help_auto_hide_timer: float = 8.0


func _ready() -> void:
	UiEvents.prompt_changed.connect(_on_prompt_changed)
	UiEvents.message_requested.connect(_on_message_requested)
	UiEvents.help_toggled.connect(_on_help_toggled)
	InputDeviceTracker.device_changed.connect(_on_device_changed)

	_message_label.visible = false
	_refresh_prompt()
	_refresh_help_text()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_help"):
		UiEvents.emit_help_toggled()


func _process(delta: float) -> void:
	if _message_timer > 0.0:
		_message_timer -= delta
		if _message_timer <= 0.0:
			_message_label.visible = false
		elif _message_timer < 0.6:
			_message_label.modulate.a = _message_timer / 0.6

	if _help_auto_hide_timer > 0.0:
		_help_auto_hide_timer -= delta
		if _help_auto_hide_timer <= 0.0:
			_help_panel.visible = false


func _on_prompt_changed(prompt_key: String, action_name: StringName) -> void:
	_current_prompt_key = prompt_key
	_current_action_name = action_name
	_refresh_prompt()


func _on_message_requested(message_key: String, duration_sec: float) -> void:
	_message_label.text = tr(message_key)
	_message_label.modulate.a = 1.0
	_message_label.visible = true
	_message_timer = duration_sec


func _on_help_toggled() -> void:
	_help_auto_hide_timer = 0.0
	_help_panel.visible = not _help_panel.visible


func _on_device_changed(_device: int) -> void:
	_refresh_prompt()
	_refresh_help_text()


func _refresh_prompt() -> void:
	_prompt_label.text = InputPromptFormatter.format_prompt(
		_current_prompt_key,
		_current_action_name,
		InputDeviceTracker.current_device
	)


func _refresh_help_text() -> void:
	var dev: int = InputDeviceTracker.current_device
	var interact_lbl: String = InputPromptFormatter.get_action_label(&"interact", dev)
	var help_lbl: String = InputPromptFormatter.get_action_label(&"toggle_help", dev)
	_help_label.text = "\n".join([
		tr("UI_HELP_TITLE") % help_lbl,
		tr("UI_HELP_MOVE"),
		tr("UI_HELP_LOOK"),
		tr("UI_HELP_INTERACT") % interact_lbl,
		tr("UI_HELP_HELP") % help_lbl,
		tr("UI_HELP_MOUSE"),
	])
