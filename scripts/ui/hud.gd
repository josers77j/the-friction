class_name Hud
extends CanvasLayer

var _prompt_label: Label
var _message_label: Label
var _result_panel: PanelContainer
var _result_label: Label
var _help_panel: PanelContainer

var _message_timer: float = 0.0
var _help_auto_hide_timer: float = 8.0


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Mira central 4x4
	var crosshair := ColorRect.new()
	crosshair.color = Color(1.0, 1.0, 1.0, 0.9)
	crosshair.size = Vector2(4.0, 4.0)
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -2.0
	crosshair.offset_top = -2.0
	crosshair.offset_right = 2.0
	crosshair.offset_bottom = 2.0
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)

	# Prompt contextual abajo al centro
	_prompt_label = Label.new()
	_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_prompt_label.offset_top = -56.0
	_prompt_label.offset_bottom = -18.0
	_prompt_label.add_theme_font_size_override("font_size", 18)
	_prompt_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	_prompt_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0))
	_prompt_label.add_theme_constant_override("outline_size", 4)
	_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_prompt_label)

	# Mensaje temporal arriba al centro
	_message_label = Label.new()
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_message_label.offset_top = 24.0
	_message_label.offset_bottom = 60.0
	_message_label.add_theme_font_size_override("font_size", 22)
	_message_label.add_theme_color_override("font_color", Color(0.95, 0.96, 0.62))
	_message_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0))
	_message_label.add_theme_constant_override("outline_size", 4)
	_message_label.visible = false
	_message_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_message_label)

	# Panel de resultado arriba a la derecha
	_result_panel = PanelContainer.new()
	_result_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_result_panel.offset_left = -460.0
	_result_panel.offset_top = 16.0
	_result_panel.offset_right = -16.0
	_result_panel.offset_bottom = 220.0
	_result_panel.visible = false
	_result_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_result_panel)

	var res_margin := MarginContainer.new()
	res_margin.add_theme_constant_override("margin_left", 12)
	res_margin.add_theme_constant_override("margin_right", 12)
	res_margin.add_theme_constant_override("margin_top", 10)
	res_margin.add_theme_constant_override("margin_bottom", 10)
	_result_panel.add_child(res_margin)

	_result_label = Label.new()
	_result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_label.add_theme_font_size_override("font_size", 15)
	res_margin.add_child(_result_label)

	# Panel de ayuda arriba a la izquierda (F1)
	_help_panel = PanelContainer.new()
	_help_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_help_panel.offset_left = 16.0
	_help_panel.offset_top = 16.0
	_help_panel.offset_right = 400.0
	_help_panel.offset_bottom = 270.0
	_help_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_help_panel)

	var help_margin := MarginContainer.new()
	help_margin.add_theme_constant_override("margin_left", 12)
	help_margin.add_theme_constant_override("margin_right", 12)
	help_margin.add_theme_constant_override("margin_top", 10)
	help_margin.add_theme_constant_override("margin_bottom", 10)
	_help_panel.add_child(help_margin)

	var help_label := Label.new()
	help_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_label.add_theme_font_size_override("font_size", 14)
	help_label.text = (
		"Controles (F1 / Y para ocultar/mostrar)\n"
		+ "• Mover: WASD / Stick izq.\n"
		+ "• Mirar: Mouse / Stick der.\n"
		+ "• Sujetar neumático: Mantener Clic izq. / LT\n"
		+ "• Lanzar rodando / Rociar en banco: Clic der. / RT\n"
		+ "• Sentarse / Montar en banco / Salir: E / A\n"
		+ "• Reparar en banco: 1-4 / Cruceta\n"
		+ "• Nuevo neumático en la entrada: R / Back\n"
		+ "• Liberar/capturar mouse: Esc"
	)
	help_margin.add_child(help_label)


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


func set_prompt(text: String) -> void:
	_prompt_label.text = text


func show_message(text: String) -> void:
	_message_label.text = text
	_message_label.modulate.a = 1.0
	_message_label.visible = true
	_message_timer = 2.5


func toggle_help() -> void:
	_help_auto_hide_timer = 0.0
	_help_panel.visible = not _help_panel.visible


func show_repair_result(requested_method: int, res: RepairResult) -> void:
	var req_name: String = Repair.method_name(requested_method)
	var done_name: String = Repair.method_name(res.method)
	var mismatch: String = "  (no es lo que pidió)" if requested_method != res.method else ""
	var works_txt: String = "Sí" if res.works_now else "No"
	var quality_pct: int = int(round(res.quality * 100.0))
	var notes_txt: String = "Ninguna" if res.notes.is_empty() else ", ".join(res.notes)

	_result_label.text = (
		"Pidió: %s | Hiciste: %s%s\n" % [req_name, done_name, mismatch]
		+ "Funciona ahora: %s\n" % works_txt
		+ "[debug] Calidad: %d%%  · Durará aprox.: %d días\n" % [quality_pct, res.durability_days]
		+ "Material: $%d · Tiempo: %d s\n" % [res.material_cost, res.time_sec]
		+ "Notas: %s" % notes_txt
	)
	_result_panel.visible = true
