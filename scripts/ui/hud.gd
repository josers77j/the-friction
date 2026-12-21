class_name Hud
extends CanvasLayer

@onready var _crosshair: ColorRect = $Root/Crosshair
@onready var _prompt_label: Label = $Root/PromptLabel
@onready var _message_label: Label = $Root/MessageLabel
@onready var _help_panel: PanelContainer = $Root/HelpPanel
@onready var _help_label: Label = $Root/HelpPanel/HelpMargin/HelpLabel
@onready var _tool_status_label: Label = $Root/ToolStatusLabel
@onready var _intro_overlay: PanelContainer = $Root/IntroOverlay
@onready var _intro_title: Label = $Root/IntroOverlay/IntroMargin/IntroVBox/IntroTitle
@onready var _intro_subtitle: Label = $Root/IntroOverlay/IntroMargin/IntroVBox/IntroSubtitle
@onready var _start_button: Button = $Root/IntroOverlay/IntroMargin/IntroVBox/StartButton

var _primary_prompt_key: String = ""
var _primary_action_name: StringName = &"interact"
var _secondary_prompt_key: String = ""
var _secondary_action_name: StringName = &""
var _tool_name_key: String = "TOOL_NONE"
var _lug_nuts_count: int = 0
var _message_timer: float = 0.0
var _help_auto_hide_timer: float = 8.0
var _intro_visible: bool = false


func _ready() -> void:
	UiEvents.prompt_changed.connect(_on_prompt_changed)
	UiEvents.dual_prompt_changed.connect(_on_dual_prompt_changed)
	UiEvents.message_requested.connect(_on_message_requested)
	UiEvents.help_toggled.connect(_on_help_toggled)
	UiEvents.tool_changed.connect(_on_tool_changed)
	UiEvents.lug_nuts_changed.connect(_on_lug_nuts_changed)
	UiEvents.intro_menu_changed.connect(_on_intro_menu_changed)
	InputDeviceTracker.device_changed.connect(_on_device_changed)

	_start_button.pressed.connect(_on_start_button_pressed)
	_message_label.visible = false
	_on_intro_menu_changed(UiEvents.intro_menu_visible)
	_refresh_intro_text()
	_refresh_prompt()
	_refresh_help_text()
	_refresh_tool_status()


func _unhandled_input(event: InputEvent) -> void:
	if _intro_visible:
		return
	if event.is_action_pressed("toggle_help"):
		UiEvents.emit_help_toggled()


func _process(delta: float) -> void:
	if _message_timer > 0.0:
		_message_timer -= delta
		if _message_timer <= 0.0:
			_message_label.visible = false
		elif _message_timer < 0.6:
			_message_label.modulate.a = _message_timer / 0.6

	if not _intro_visible and _help_auto_hide_timer > 0.0:
		_help_auto_hide_timer -= delta
		if _help_auto_hide_timer <= 0.0:
			_help_panel.visible = false


func _on_prompt_changed(prompt_key: String, action_name: StringName) -> void:
	_primary_prompt_key = prompt_key
	_primary_action_name = action_name
	_secondary_prompt_key = ""
	_secondary_action_name = &""
	_refresh_prompt()


func _on_dual_prompt_changed(
	primary_key: String,
	primary_action: StringName,
	secondary_key: String,
	secondary_action: StringName
) -> void:
	_primary_prompt_key = primary_key
	_primary_action_name = primary_action
	_secondary_prompt_key = secondary_key
	_secondary_action_name = secondary_action
	_refresh_prompt()


func _on_message_requested(message_key: String, duration_sec: float) -> void:
	_message_label.text = tr(message_key)
	_message_label.modulate.a = 1.0
	_message_label.visible = true
	_message_timer = duration_sec


func _on_help_toggled() -> void:
	_help_auto_hide_timer = 0.0
	_help_panel.visible = not _help_panel.visible


func _on_tool_changed(tool_name_key: String) -> void:
	_tool_name_key = tool_name_key
	_refresh_tool_status()


func _on_lug_nuts_changed(count: int) -> void:
	_lug_nuts_count = count
	_refresh_tool_status()


func _on_intro_menu_changed(is_visible: bool) -> void:
	_intro_visible = is_visible
	_intro_overlay.visible = is_visible
	_crosshair.visible = not is_visible
	_prompt_label.visible = not is_visible
	_tool_status_label.visible = not is_visible
	if is_visible:
		_help_panel.visible = false
	else:
		_help_panel.visible = true
		_help_auto_hide_timer = 8.0


func _on_start_button_pressed() -> void:
	UiEvents.emit_game_started()


func _on_device_changed(_device: int) -> void:
	_refresh_prompt()
	_refresh_help_text()


func _refresh_intro_text() -> void:
	_intro_title.text = tr("INTRO_TITLE")
	_intro_subtitle.text = tr("INTRO_SUBTITLE")
	_start_button.text = tr("INTRO_START_BUTTON")


func _refresh_prompt() -> void:
	_prompt_label.text = InputPromptFormatter.format_dual_prompt(
		_primary_prompt_key,
		_primary_action_name,
		_secondary_prompt_key,
		_secondary_action_name,
		InputDeviceTracker.current_device
	)


func _refresh_tool_status() -> void:
	var tool_line: String = tr("HUD_TOOL_FORMAT") % tr(_tool_name_key)
	var lugs_line: String = tr("HUD_LUG_NUTS_FORMAT") % _lug_nuts_count
	_tool_status_label.text = "%s\n%s" % [tool_line, lugs_line]


func _refresh_help_text() -> void:
	var dev: int = InputDeviceTracker.current_device
	var interact_lbl: String = InputPromptFormatter.get_action_label(&"interact", dev)
	var hand_l_lbl: String = InputPromptFormatter.get_action_label(&"hand_left", dev)
	var hand_r_lbl: String = InputPromptFormatter.get_action_label(&"hand_right", dev)
	var drop_lbl: String = InputPromptFormatter.get_action_label(&"drop_tool", dev)
	var help_lbl: String = InputPromptFormatter.get_action_label(&"toggle_help", dev)
	_help_label.text = "\n".join([
		tr("UI_HELP_TITLE") % help_lbl,
		tr("UI_HELP_MOVE"),
		tr("UI_HELP_LOOK"),
		tr("UI_HELP_INTERACT") % interact_lbl,
		tr("UI_HELP_HAND_LEFT") % hand_l_lbl,
		tr("UI_HELP_HAND_RIGHT") % hand_r_lbl,
		tr("UI_HELP_DROP_TOOL") % drop_lbl,
		tr("UI_HELP_HELP") % help_lbl,
		tr("UI_HELP_MOUSE"),
	])
