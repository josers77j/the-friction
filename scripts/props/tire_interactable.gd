class_name TireInteractable
extends Interactable

var tire_body: TireBody = null
var _one_shot_done: bool = false


func _init() -> void:
	action_name = &"hand_left"
	supports_hold = true
	max_distance = 2.4


func can_interact(actor: Node) -> bool:
	if not enabled or tire_body == null or not (actor is Player):
		return false
	var tool_type: int = (actor as Player).hands.equipped_tool
	return (
		tool_type == ToolTypes.Type.AIR_HOSE
		or tool_type == ToolTypes.Type.AIR_CHUCK
		or tool_type == ToolTypes.Type.PSI_GAUGE
	)


func get_prompt_key(actor: Node) -> String:
	if not (actor is Player):
		return ""
	match (actor as Player).hands.equipped_tool:
		ToolTypes.Type.AIR_HOSE:
			return "PROMPT_INFLATE_TIRE"
		ToolTypes.Type.AIR_CHUCK:
			return "PROMPT_DEFLATE_TIRE"
		ToolTypes.Type.PSI_GAUGE:
			return "PROMPT_MEASURE_PSI"
		_:
			return ""


func interact_hold(actor: Node, _hit_pos: Vector3, delta: float) -> void:
	if not can_interact(actor):
		return
	var player: Player = actor as Player
	var tool_type: int = player.hands.equipped_tool
	if tool_type == ToolTypes.Type.PSI_GAUGE:
		if not _one_shot_done:
			_one_shot_done = true
			tire_body.measure_psi(player)
	elif tool_type == ToolTypes.Type.AIR_HOSE:
		if player.hands.get_hose_attachment() == ToolTypes.HoseAttachment.AIR_CHUCK:
			tire_body.inflate(delta, player)
		elif not _one_shot_done:
			_one_shot_done = true
			UiEvents.emit_message_requested("MSG_HOSE_NO_ATTACHMENT", 2.0)
	elif tool_type == ToolTypes.Type.AIR_CHUCK:
		tire_body.deflate(delta)


func interact_hold_end(_actor: Node) -> void:
	_one_shot_done = false
