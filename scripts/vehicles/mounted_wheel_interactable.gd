class_name MountedWheelInteractable
extends Interactable

signal wheel_action_triggered(actor: Node)
signal air_inflate_held(actor: Node, delta: float)
signal air_deflate_held(actor: Node, delta: float)
signal psi_measure_triggered(actor: Node)

var mounted_wheel: Node = null
var _one_shot_done: bool = false


func _init() -> void:
	action_name = &"hand_left"
	supports_hold = true


func can_interact(actor: Node) -> bool:
	if not enabled or mounted_wheel == null:
		return false
	var hub: WheelHubState = mounted_wheel.get("hub_state") as WheelHubState
	if hub != null and hub.detached:
		if not (actor is Player):
			return false
		var p: Player = actor as Player
		var car_raised: bool = bool(mounted_wheel.get("is_car_raised"))
		if not car_raised or not p.hands.has_tire():
			return false
		var held: TireBody = p.hands.held_tire
		return held != null and held.state != null and held.state.assembly_state == TireState.AssemblyState.FULL_WHEEL
	if actor is Player:
		var tool_type: int = (actor as Player).hands.equipped_tool
		if tool_type == ToolTypes.Type.LUG_NUTS or tool_type == ToolTypes.Type.LUG_WRENCH:
			return false
	return true


func get_prompt_key(actor: Node) -> String:
	if mounted_wheel == null or not (actor is Player):
		return "PROMPT_KICK_WHEEL"
	var p: Player = actor as Player
	var hub: WheelHubState = mounted_wheel.get("hub_state") as WheelHubState
	if hub != null and hub.detached:
		var status: int = int(mounted_wheel.call("get_mount_align_status", p))
		match status:
			WheelHubSim.MountAlignStatus.READY:
				return "PROMPT_MOUNT_WHEEL"
			WheelHubSim.MountAlignStatus.WRONG_FACE_BACKWARDS:
				return "PROMPT_MOUNT_WHEEL_BACKWARDS"
			WheelHubSim.MountAlignStatus.WRONG_FACE_SIDEWAYS:
				return "PROMPT_MOUNT_WHEEL_FACE"
			_:
				return "PROMPT_MOUNT_WHEEL_ALIGN"

	var tool_type: int = p.hands.equipped_tool
	match tool_type:
		ToolTypes.Type.LUG_NUTS:
			return "PROMPT_PLACE_LUG_HAND"
		ToolTypes.Type.LUG_WRENCH:
			if hub != null and hub.lug_nuts_tightened < hub.lug_nuts_remaining:
				return "PROMPT_TIGHTEN_LUG"
			return "PROMPT_REMOVE_LUG"
		ToolTypes.Type.OIL_CAN:
			return "PROMPT_APPLY_OIL"
		ToolTypes.Type.HAMMER:
			return "PROMPT_HAMMER_WHEEL"
		ToolTypes.Type.AIR_HOSE:
			return "PROMPT_INFLATE_TIRE"
		ToolTypes.Type.AIR_CHUCK:
			return "PROMPT_DEFLATE_TIRE"
		ToolTypes.Type.PSI_GAUGE:
			return "PROMPT_MEASURE_PSI"
		_:
			return "PROMPT_KICK_WHEEL"


func on_focus_hover(actor: Node, _hit_pos: Vector3) -> void:
	if mounted_wheel != null and mounted_wheel.has_method("update_align_ring"):
		mounted_wheel.call("update_align_ring", actor, true)


func on_focus_exit() -> void:
	if mounted_wheel != null and mounted_wheel.has_method("update_align_ring"):
		mounted_wheel.call("update_align_ring", null, false)


func get_highlight_targets() -> Array[Node]:
	if mounted_wheel != null and mounted_wheel.has_method("get_wheel_highlight_targets"):
		return mounted_wheel.call("get_wheel_highlight_targets")
	return []


func interact_hold(actor: Node, _hit_pos: Vector3, delta: float) -> void:
	if not can_interact(actor):
		return
	var hub: WheelHubState = mounted_wheel.get("hub_state") as WheelHubState
	if hub != null and hub.detached:
		if not _one_shot_done:
			_one_shot_done = true
			wheel_action_triggered.emit(actor)
		return

	var tool_type: int = ToolTypes.Type.NONE
	if actor is Player:
		tool_type = (actor as Player).hands.equipped_tool

	if tool_type == ToolTypes.Type.AIR_HOSE:
		var player: Player = actor as Player
		if player.hands.get_hose_attachment() == ToolTypes.HoseAttachment.AIR_CHUCK:
			air_inflate_held.emit(actor, delta)
		elif not _one_shot_done:
			_one_shot_done = true
			UiEvents.emit_message_requested("MSG_HOSE_NO_ATTACHMENT", 2.0)
	elif tool_type == ToolTypes.Type.AIR_CHUCK:
		air_deflate_held.emit(actor, delta)
	elif tool_type == ToolTypes.Type.PSI_GAUGE:
		if not _one_shot_done:
			_one_shot_done = true
			psi_measure_triggered.emit(actor)
	else:
		if not _one_shot_done:
			_one_shot_done = true
			wheel_action_triggered.emit(actor)


func interact_hold_end(_actor: Node) -> void:
	_one_shot_done = false
