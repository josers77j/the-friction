class_name TireInspectState
extends PlayerState

const CAMERA_BLEND_SPEED: float = 12.0
const KEY_ROT_SPEED: float = 165.0
const ZOOM_STEP: float = 0.08

var stand: TireInspectStand = null
var _highlighter := SelectionHighlighter.new()
var _rng := RandomNumberGenerator.new()
var _hold_progress: float = 0.0
var _active_hold_kind: String = ""
var _one_shot_done: bool = false
var _available_tools: Array[Dictionary] = []
var _hovering_puncture: bool = false
var _prev_lmb_down: bool = false
var _last_label_key: String = ""
var _last_bar_visible: bool = false


func enter(payload: Dictionary = {}) -> void:
	_rng.randomize()
	stand = payload.get("stand") as TireInspectStand
	if stand == null or not is_instance_valid(stand) or not stand.has_tire():
		transition_requested.emit(&"WalkingState", {})
		return

	_hold_progress = 0.0
	_active_hold_kind = ""
	_one_shot_done = false
	_hovering_puncture = false
	_prev_lmb_down = false
	_last_label_key = ""
	_last_bar_visible = false

	player.velocity = Vector3.ZERO
	player.interaction_detector.detection_enabled = false
	player.hands.visible = false
	player.body_rig.visible = false

	stand.set_zoom_distance(TireInspectStand.DEFAULT_ZOOM_DIST)
	stand.inspect_camera.global_transform = player.camera.global_transform
	stand.inspect_camera.current = true

	if not UiEvents.inspect_tool_selected.is_connected(_on_tool_selected):
		UiEvents.inspect_tool_selected.connect(_on_tool_selected)
	if not UiEvents.inspect_exit_requested.is_connected(_on_exit_requested):
		UiEvents.inspect_exit_requested.connect(_on_exit_requested)

	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	_rebuild_tool_dock()


func exit() -> void:
	_highlighter.clear()
	if stand != null and is_instance_valid(stand):
		stand.set_nail_pull_offset(0.0, 0.0)
		stand.update_active_tool_visual(ToolTypes.Type.NONE, false, 0.0, "", false)
	if UiEvents.inspect_tool_selected.is_connected(_on_tool_selected):
		UiEvents.inspect_tool_selected.disconnect(_on_tool_selected)
	if UiEvents.inspect_exit_requested.is_connected(_on_exit_requested):
		UiEvents.inspect_exit_requested.disconnect(_on_exit_requested)

	player.camera.current = true
	player.hands.visible = true
	player.body_rig.visible = true
	player.interaction_detector.detection_enabled = true

	UiEvents.emit_inspect_progress_changed(0.0, "", false)
	UiEvents.emit_inspect_mode_changed(false, [], ToolTypes.Type.NONE)
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	stand = null


func handle_input(event: InputEvent) -> void:
	if stand == null or not is_instance_valid(stand) or not stand.has_tire():
		return

	if event.is_action_pressed("ui_cancel"):
		transition_requested.emit(&"WalkingState", {})
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var ke: InputEventKey = event as InputEventKey
		if ke.physical_keycode == KEY_R:
			stand.reset_tire_orientation()
			return
		var digit: int = ke.physical_keycode - KEY_1
		if digit >= 0 and digit < _available_tools.size():
			_on_tool_selected(int(_available_tools[digit]["tool_type"]))
			return

	if event is InputEventMouseButton and event.pressed:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			stand.set_zoom_distance(stand.zoom_distance - ZOOM_STEP)
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			stand.set_zoom_distance(stand.zoom_distance + ZOOM_STEP)
			return

	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if (mm.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0:
			stand.rotate_tire_trackball(mm.relative, stand.inspect_camera.global_transform.basis)


func physics_update(delta: float) -> void:
	if stand == null or not is_instance_valid(stand) or not stand.has_tire():
		transition_requested.emit(&"WalkingState", {})
		return

	var target_cam: Transform3D = stand.get_inspect_camera_target_transform()
	var t: float = 1.0 - exp(-CAMERA_BLEND_SPEED * delta)
	stand.inspect_camera.global_transform = stand.inspect_camera.global_transform.interpolate_with(target_cam, t)

	var rot_x: float = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	rot_x += Input.get_action_strength("tire_rotate_right") - Input.get_action_strength("tire_rotate_left")
	rot_x += Input.get_action_strength("look_right") - Input.get_action_strength("look_left")
	var rot_y: float = Input.get_action_strength("move_back") - Input.get_action_strength("move_forward")
	rot_y += Input.get_action_strength("look_down") - Input.get_action_strength("look_up")
	if absf(rot_x) > 0.05 or absf(rot_y) > 0.05:
		stand.rotate_tire_trackball(
			Vector2(rot_x * KEY_ROT_SPEED * delta, rot_y * KEY_ROT_SPEED * delta),
			stand.inspect_camera.global_transform.basis
		)

	var mouse_pos: Vector2 = stand.get_viewport().get_mouse_position() if stand.get_viewport() != null else Vector2.ZERO
	var lmb_down: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var lmb_just_pressed: bool = lmb_down and not _prev_lmb_down
	_prev_lmb_down = lmb_down
	if not lmb_down:
		_one_shot_done = false

	# 1. Permitir seleccionar directamente las herramientas 3D colocadas en la bandeja del banco
	var hovered_pickup: ToolPickup = stand.raycast_tray_pickup(stand.inspect_camera, mouse_pos)
	if hovered_pickup != null and _hold_progress <= 0.0:
		_highlighter.set_targets([hovered_pickup], true)
		stand.update_active_tool_visual(ToolTypes.Type.NONE, false, 0.0, "", false)
		_emit_progress(0.0, "", false)
		if lmb_just_pressed:
			_on_tool_selected(hovered_pickup.tool_type)
		return

	# 2. Interacción sobre el clavo / hoyo / mecha: solo reacciona si la herramienta elegida aplica
	_hovering_puncture = stand.raycast_puncture(stand.inspect_camera, mouse_pos)
	var current_tool: int = player.hands.equipped_tool
	var act: Dictionary = PunctureRepairSim.evaluate_action(stand.tire_state, current_tool)
	var act_allowed: bool = bool(act["allowed"])
	var act_kind: String = String(act["kind"])
	var act_duration: float = float(act["duration"])
	var act_is_hard: bool = bool(act["is_hard"])

	if not _hovering_puncture or not act_allowed:
		_highlighter.clear()
		stand.update_active_tool_visual(ToolTypes.Type.NONE, false, 0.0, "", false)
		if _hold_progress > 0.0:
			_reset_hold()
		_emit_progress(0.0, "", false)
		return

	var hl_node: Node = stand.get_puncture_highlight_node()
	if hl_node != null:
		_highlighter.set_targets([hl_node], true)
	else:
		_highlighter.clear()

	if lmb_down:
		if act_kind == "measure_psi":
			stand.update_active_tool_visual(current_tool, true, 1.0, act_kind, false)
			if not _one_shot_done:
				_one_shot_done = true
				stand.measure_psi(player)
			_reset_hold()
		else:
			if _active_hold_kind != act_kind:
				_active_hold_kind = act_kind
				_hold_progress = 0.0
			_hold_progress += delta / maxf(0.1, act_duration)
			var tremor: float = 0.008 if act_is_hard else (0.003 if act_kind == "ream" else 0.0015)
			var nail_pull: float = _hold_progress if act_kind == "pull_nail" else 0.0
			stand.set_nail_pull_offset(nail_pull, tremor)
			stand.update_active_tool_visual(current_tool, true, _hold_progress, act_kind, act_is_hard)
			if _hold_progress >= 1.0:
				complete_repair_step(current_tool, _rng.randf())
				_reset_hold()
			else:
				_emit_progress(_hold_progress, "", true)
	else:
		if _hold_progress > 0.0:
			_reset_hold()
		stand.update_active_tool_visual(current_tool, true, 0.0, act_kind, act_is_hard)
		_emit_progress(0.0, "", false)


func complete_repair_step(tool_type: int, rng_roll: float) -> Dictionary:
	if stand == null or not stand.has_tire():
		return {"applied": false}
	var res: Dictionary = PunctureRepairSim.evaluate_completion(stand.tire_state, tool_type, rng_roll)
	if bool(res.get("applied", false)):
		PunctureRepairSim.apply_completion(stand.tire_state, res)
		stand.refresh_after_repair()
		var note_key: String = String(res.get("note_key", ""))
		if not note_key.is_empty():
			UiEvents.emit_message_requested(note_key, 2.4)
	return res


func _reset_hold() -> void:
	_hold_progress = 0.0
	_active_hold_kind = ""
	if stand != null and is_instance_valid(stand):
		stand.set_nail_pull_offset(0.0, 0.0)


func _emit_progress(ratio: float, label_key: String, bar_visible: bool) -> void:
	if bar_visible or label_key != _last_label_key or bar_visible != _last_bar_visible:
		_last_label_key = label_key
		_last_bar_visible = bar_visible
		UiEvents.emit_inspect_progress_changed(ratio, label_key, bar_visible)


func _rebuild_tool_dock() -> void:
	_available_tools.clear()
	var seen: Dictionary = {}
	var add_tool := func(t_type: int, pickup: ToolPickup = null) -> void:
		if seen.has(t_type):
			return
		seen[t_type] = true
		_available_tools.append({"tool_type": t_type, "pickup": pickup})

	add_tool.call(ToolTypes.Type.NONE, null)
	if player.hands.equipped_tool != ToolTypes.Type.NONE:
		add_tool.call(player.hands.equipped_tool, null)
	for slot_tool in player.hands.belt_inventory.slots:
		if slot_tool != ToolTypes.Type.NONE:
			add_tool.call(slot_tool, null)

	# También permitir tomar directo las herramientas colocadas en la bandeja del banco
	if stand != null and stand.get_parent() != null:
		for sibling in stand.get_parent().get_children():
			if sibling is ToolPickup:
				var tp: ToolPickup = sibling as ToolPickup
				if tp.global_position.distance_to(stand.global_position) <= 1.5:
					add_tool.call(tp.tool_type, tp)

	UiEvents.emit_inspect_mode_changed(true, _available_tools, player.hands.equipped_tool)


func _on_tool_selected(tool_type: int) -> void:
	_reset_hold()
	if tool_type == player.hands.equipped_tool:
		return
	if tool_type == ToolTypes.Type.NONE:
		if ToolTypes.fits_on_belt(player.hands.equipped_tool):
			player.hands.stow_tool_in_belt()
		else:
			player.hands.drop_tool()
		_rebuild_tool_dock()
		return

	# Si está en el cinturón, sacarlo de ahí
	for i in range(player.hands.belt_inventory.slots.size()):
		if player.hands.belt_inventory.slots[i] == tool_type:
			player.hands.take_tool_from_belt(i)
			_rebuild_tool_dock()
			return

	# Si está en la bandeja del banco, recogerlo directo
	for entry in _available_tools:
		if int(entry["tool_type"]) == tool_type and entry["pickup"] is ToolPickup:
			var tp: ToolPickup = entry["pickup"] as ToolPickup
			if is_instance_valid(tp):
				tp._on_interacted(player)
				_rebuild_tool_dock()
				return


func _on_exit_requested() -> void:
	transition_requested.emit(&"WalkingState", {})
