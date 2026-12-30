class_name Hud
extends CanvasLayer

const TOAST_STYLE: StyleBox = preload("res://data/ui/toast_panel_style.tres")
const MAX_ACTIVE_ALERTS: int = 4
const ALERT_FADE_SEC: float = 0.45

@onready var _crosshair: ColorRect = $Root/Crosshair
@onready var _prompt_label: Label = $Root/PromptLabel
@onready var _alert_stack: VBoxContainer = $Root/AlertStack
@onready var _help_panel: PanelContainer = $Root/HelpPanel
@onready var _help_label: Label = $Root/HelpPanel/HelpMargin/HelpLabel
@onready var _tool_status_label: Label = $Root/ToolStatusLabel
@onready var _intro_overlay: PanelContainer = $Root/IntroOverlay
@onready var _intro_title: Label = $Root/IntroOverlay/IntroMargin/IntroVBox/IntroTitle
@onready var _intro_subtitle: Label = $Root/IntroOverlay/IntroMargin/IntroVBox/IntroSubtitle
@onready var _start_button: Button = $Root/IntroOverlay/IntroMargin/IntroVBox/StartButton
@onready var _inspect_overlay: Control = $Root/InspectOverlay
@onready var _inspect_hint_label: Label = $Root/InspectOverlay/InspectHintLabel
@onready var _inspect_action_label: Label = $Root/InspectOverlay/InspectActionBox/InspectActionLabel
@onready var _inspect_progress_bar: ProgressBar = $Root/InspectOverlay/InspectActionBox/InspectProgressBar
@onready var _inspect_tool_dock: HBoxContainer = $Root/InspectOverlay/InspectToolDock

var _primary_prompt_key: String = ""
var _primary_action_name: StringName = &"interact"
var _secondary_prompt_key: String = ""
var _secondary_action_name: StringName = &""
var _tool_name_key: String = "TOOL_NONE"
var _belt_slot_keys: Array[String] = []
var _belt_max_slots: int = BeltInventoryState.MAX_TOOL_SLOTS
var _lug_nuts_count: int = 0
var _active_alerts: Array[Dictionary] = []
var _intro_visible: bool = false
var _inspect_visible: bool = false


func _ready() -> void:
	UiEvents.prompt_changed.connect(_on_prompt_changed)
	UiEvents.dual_prompt_changed.connect(_on_dual_prompt_changed)
	UiEvents.message_requested.connect(_on_message_requested)
	UiEvents.message_formatted_requested.connect(_on_message_formatted_requested)
	UiEvents.help_toggled.connect(_on_help_toggled)
	UiEvents.tool_changed.connect(_on_tool_changed)
	UiEvents.belt_changed.connect(_on_belt_changed)
	UiEvents.lug_nuts_changed.connect(_on_lug_nuts_changed)
	UiEvents.intro_menu_changed.connect(_on_intro_menu_changed)
	UiEvents.inspect_mode_changed.connect(_on_inspect_mode_changed)
	UiEvents.inspect_progress_changed.connect(_on_inspect_progress_changed)
	InputDeviceTracker.device_changed.connect(_on_device_changed)

	_start_button.pressed.connect(_on_start_button_pressed)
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
	var i: int = _active_alerts.size() - 1
	while i >= 0:
		var entry: Dictionary = _active_alerts[i]
		var node: Control = entry["node"] as Control
		var rem: float = float(entry["remaining"]) - delta
		entry["remaining"] = rem
		if not is_instance_valid(node) or rem <= 0.0:
			if is_instance_valid(node):
				node.queue_free()
			_active_alerts.remove_at(i)
		elif rem < ALERT_FADE_SEC:
			node.modulate.a = clampf(rem / ALERT_FADE_SEC, 0.0, 1.0)
		i -= 1


func get_active_alert_count() -> int:
	return _active_alerts.size()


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
	_push_alert(tr(message_key), maxf(2.2, duration_sec))


func _on_message_formatted_requested(message_key: String, args: Array, duration_sec: float) -> void:
	_push_alert(tr(message_key) % args, maxf(2.2, duration_sec))


func _push_alert(text: String, duration_sec: float) -> void:
	if text.is_empty() or _alert_stack == null:
		return
	while _active_alerts.size() >= MAX_ACTIVE_ALERTS:
		var oldest: Dictionary = _active_alerts.pop_front()
		var old_node: Control = oldest["node"] as Control
		if is_instance_valid(old_node):
			old_node.queue_free()

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", TOAST_STYLE)

	var lbl := Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(360.0, 0.0)
	lbl.add_theme_font_size_override("font_size", 26)
	lbl.add_theme_color_override("font_color", Color(0.98, 0.97, 0.9, 1.0))
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	lbl.add_theme_constant_override("outline_size", 3)
	panel.add_child(lbl)

	_alert_stack.add_child(panel)
	_active_alerts.append({
		"node": panel,
		"remaining": duration_sec,
	})


func _on_help_toggled() -> void:
	_help_panel.visible = not _help_panel.visible


func _on_tool_changed(tool_name_key: String) -> void:
	_tool_name_key = tool_name_key
	_refresh_tool_status()


func _on_belt_changed(slot_name_keys: Array[String], max_slots: int) -> void:
	_belt_slot_keys = slot_name_keys
	_belt_max_slots = max_slots
	_refresh_tool_status()


func _on_lug_nuts_changed(count: int) -> void:
	_lug_nuts_count = count
	_refresh_tool_status()


func _on_intro_menu_changed(is_visible: bool) -> void:
	_intro_visible = is_visible
	_intro_overlay.visible = is_visible
	_crosshair.visible = not is_visible and not _inspect_visible
	_prompt_label.visible = not is_visible and not _inspect_visible
	_tool_status_label.visible = not is_visible
	if is_visible:
		_help_panel.visible = false


func _on_inspect_mode_changed(active: bool, tools: Array[Dictionary], active_tool: int) -> void:
	_inspect_visible = active
	if _inspect_overlay != null:
		_inspect_overlay.visible = active
	_crosshair.visible = not _intro_visible and not active
	_prompt_label.visible = not _intro_visible and not active
	if not active:
		if _inspect_action_label != null:
			_inspect_action_label.text = ""
		if _inspect_progress_bar != null:
			_inspect_progress_bar.visible = false
			_inspect_progress_bar.value = 0.0
		return
	if _inspect_hint_label != null:
		_inspect_hint_label.text = tr("INSPECT_CONTROLS_HINT")
	if _inspect_tool_dock != null:
		for child in _inspect_tool_dock.get_children():
			child.queue_free()
		for entry in tools:
			var t_type: int = int(entry.get("tool_type", ToolTypes.Type.NONE))
			var btn := Button.new()
			btn.text = ""
			btn.tooltip_text = tr(ToolTypes.name_key(t_type))
			var icon_tex: Texture2D = load(ToolTypes.icon_path(t_type)) as Texture2D
			if icon_tex != null:
				btn.icon = icon_tex
			btn.expand_icon = true
			btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			btn.custom_minimum_size = Vector2(54.0, 54.0)
			btn.toggle_mode = true
			btn.button_pressed = (t_type == active_tool)
			btn.pressed.connect(func() -> void: UiEvents.emit_inspect_tool_selected(t_type))
			_inspect_tool_dock.add_child(btn)
		var exit_btn := Button.new()
		exit_btn.text = "✕"
		exit_btn.tooltip_text = tr("INSPECT_EXIT_BUTTON")
		exit_btn.custom_minimum_size = Vector2(48.0, 54.0)
		exit_btn.add_theme_font_size_override("font_size", 22)
		exit_btn.pressed.connect(func() -> void: UiEvents.emit_inspect_exit_requested())
		_inspect_tool_dock.add_child(exit_btn)


func _on_inspect_progress_changed(ratio: float, label_key: String, visible_bar: bool) -> void:
	if _inspect_action_label != null:
		_inspect_action_label.text = "" if label_key.is_empty() else tr(label_key)
	if _inspect_progress_bar != null:
		_inspect_progress_bar.visible = visible_bar
		_inspect_progress_bar.value = clampf(ratio, 0.0, 1.0)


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
	var belt_items: String = tr("HUD_BELT_EMPTY")
	if not _belt_slot_keys.is_empty():
		var translated: PackedStringArray = []
		for key in _belt_slot_keys:
			translated.append(tr(key))
		belt_items = " · ".join(translated)
	var belt_line: String = tr("HUD_BELT_FORMAT") % [_belt_slot_keys.size(), _belt_max_slots, belt_items]
	var lugs_line: String = tr("HUD_LUG_NUTS_FORMAT") % _lug_nuts_count
	_tool_status_label.text = "%s\n%s\n%s" % [tool_line, belt_line, lugs_line]


func _refresh_help_text() -> void:
	var dev: int = InputDeviceTracker.current_device
	var jump_lbl: String = InputPromptFormatter.get_action_label(&"jump", dev)
	var crouch_lbl: String = InputPromptFormatter.get_action_label(&"crouch", dev)
	var interact_lbl: String = InputPromptFormatter.get_action_label(&"interact", dev)
	var hand_l_lbl: String = InputPromptFormatter.get_action_label(&"hand_left", dev)
	var hand_r_lbl: String = InputPromptFormatter.get_action_label(&"hand_right", dev)
	var drop_lbl: String = InputPromptFormatter.get_action_label(&"drop_tool", dev)
	var help_lbl: String = InputPromptFormatter.get_action_label(&"toggle_help", dev)
	_help_label.text = "\n".join([
		tr("UI_HELP_TITLE") % help_lbl,
		tr("UI_HELP_MOVE"),
		tr("UI_HELP_LOOK"),
		tr("UI_HELP_JUMP") % jump_lbl,
		tr("UI_HELP_CROUCH") % crouch_lbl,
		tr("UI_HELP_INTERACT") % interact_lbl,
		tr("UI_HELP_HAND_LEFT") % hand_l_lbl,
		tr("UI_HELP_HAND_RIGHT") % hand_r_lbl,
		tr("UI_HELP_DROP_TOOL") % drop_lbl,
		tr("UI_HELP_BELT"),
		tr("UI_HELP_HELP") % help_lbl,
		tr("UI_HELP_MOUSE"),
	])
