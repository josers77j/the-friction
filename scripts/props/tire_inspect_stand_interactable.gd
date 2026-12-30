class_name TireInspectStandInteractable
extends Interactable

var stand: TireInspectStand = null
var _one_shot_done: bool = false


func _init() -> void:
	action_name = &"hand_left"
	secondary_action_name = &"hand_right"
	supports_hold = true
	max_distance = 2.8


func can_interact(actor: Node) -> bool:
	if not enabled or stand == null or not (actor is Player):
		return false
	var p: Player = actor as Player
	if not stand.has_tire():
		return p.hands.has_tire()
	return not p.hands.has_tire()


func can_secondary_interact(actor: Node) -> bool:
	if not enabled or stand == null or not (actor is Player):
		return false
	var p: Player = actor as Player
	return stand.has_tire() and not p.hands.has_tire()


func get_prompt_key(actor: Node) -> String:
	if stand == null or not (actor is Player):
		return ""
	var p: Player = actor as Player
	if not stand.has_tire():
		return "PROMPT_PLACE_TIRE_STAND" if p.hands.has_tire() else ""
	match p.hands.equipped_tool:
		ToolTypes.Type.AIR_HOSE:
			return "PROMPT_INFLATE_TIRE"
		ToolTypes.Type.AIR_CHUCK:
			return "PROMPT_DEFLATE_TIRE"
		ToolTypes.Type.PSI_GAUGE:
			return "PROMPT_MEASURE_PSI"
		_:
			return "PROMPT_INSPECT_TIRE_STAND"


func get_secondary_prompt_key(_actor: Node) -> String:
	return "PROMPT_TAKE_TIRE_STAND"


func get_highlight_targets() -> Array[Node]:
	if stand != null:
		return stand.get_highlight_targets()
	return []


func interact_hold(actor: Node, _hit_pos: Vector3, delta: float) -> void:
	if not can_interact(actor):
		return
	var p: Player = actor as Player
	if not stand.has_tire():
		if not _one_shot_done:
			_one_shot_done = true
			stand.place_tire_from_player(p)
		return

	var tool_type: int = p.hands.equipped_tool
	if tool_type == ToolTypes.Type.AIR_HOSE:
		if p.hands.get_hose_attachment() == ToolTypes.HoseAttachment.AIR_CHUCK:
			stand.inflate(delta, p)
		elif not _one_shot_done:
			_one_shot_done = true
			UiEvents.emit_message_requested("MSG_HOSE_NO_ATTACHMENT", 2.0)
	elif tool_type == ToolTypes.Type.AIR_CHUCK:
		stand.deflate(delta)
	elif tool_type == ToolTypes.Type.PSI_GAUGE:
		if not _one_shot_done:
			_one_shot_done = true
			stand.measure_psi(p)
	else:
		if not _one_shot_done:
			_one_shot_done = true
			stand.enter_inspect_mode(p)


func interact_hold_end(_actor: Node) -> void:
	_one_shot_done = false


func secondary_interact(actor: Node) -> void:
	if not can_secondary_interact(actor):
		return
	stand.take_tire_to_world(actor as Player)
