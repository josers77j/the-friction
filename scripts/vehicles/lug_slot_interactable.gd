class_name LugSlotInteractable
extends Interactable

@export var slot_index: int = 0

var mounted_wheel: Node = null
var wheel_interactable: MountedWheelInteractable = null

var _one_shot_done: bool = false
var _last_actor_is_lug_tool: bool = false


func _init() -> void:
	action_name = &"hand_left"
	supports_hold = true
	max_distance = 2.2


func _is_lug_tool(actor: Node) -> bool:
	if mounted_wheel == null or not (actor is Player):
		return false
	var hub: WheelHubState = mounted_wheel.get("hub_state") as WheelHubState
	if hub == null or hub.detached:
		return false
	var tool_type: int = (actor as Player).hands.equipped_tool
	return tool_type == ToolTypes.Type.LUG_WRENCH or tool_type == ToolTypes.Type.LUG_NUTS


func can_interact(actor: Node) -> bool:
	if not enabled or mounted_wheel == null:
		return false
	_last_actor_is_lug_tool = _is_lug_tool(actor)
	if _last_actor_is_lug_tool:
		var hub: WheelHubState = mounted_wheel.get("hub_state") as WheelHubState
		if slot_index < 0 or slot_index >= hub.lug_states.size():
			return false
		var tool_type: int = (actor as Player).hands.equipped_tool
		if tool_type == ToolTypes.Type.LUG_NUTS:
			return hub.lug_states[slot_index] == WheelHubState.LugState.MISSING
		return hub.lug_states[slot_index] != WheelHubState.LugState.MISSING
	if wheel_interactable != null:
		return wheel_interactable.can_interact(actor)
	return false


func get_prompt_key(actor: Node) -> String:
	if _is_lug_tool(actor):
		var hub: WheelHubState = mounted_wheel.get("hub_state") as WheelHubState
		var tool_type: int = (actor as Player).hands.equipped_tool
		if tool_type == ToolTypes.Type.LUG_NUTS:
			return "PROMPT_PLACE_LUG_HAND"
		if slot_index >= 0 and slot_index < hub.lug_states.size():
			if hub.lug_states[slot_index] == WheelHubState.LugState.LOOSE:
				return "PROMPT_TIGHTEN_LUG"
		return "PROMPT_REMOVE_LUG"
	if wheel_interactable != null:
		return wheel_interactable.get_prompt_key(actor)
	return ""


func get_highlight_targets() -> Array[Node]:
	if _last_actor_is_lug_tool and mounted_wheel != null and mounted_wheel.has_method("get_lug_highlight_node"):
		var n: Node = mounted_wheel.call("get_lug_highlight_node", slot_index) as Node
		var res: Array[Node] = []
		if n != null:
			res.append(n)
		return res
	if wheel_interactable != null:
		return wheel_interactable.get_highlight_targets()
	return []


func use_thin_outline() -> bool:
	return _last_actor_is_lug_tool


func on_focus_hover(actor: Node, hit_pos: Vector3) -> void:
	_last_actor_is_lug_tool = _is_lug_tool(actor)
	if _last_actor_is_lug_tool:
		var hub: WheelHubState = mounted_wheel.get("hub_state") as WheelHubState
		var show_guide: bool = (
			actor is Player
			and (actor as Player).hands.equipped_tool == ToolTypes.Type.LUG_NUTS
			and hub != null
			and slot_index >= 0
			and slot_index < hub.lug_states.size()
			and hub.lug_states[slot_index] == WheelHubState.LugState.MISSING
		)
		if mounted_wheel.has_method("set_lug_slot_guide_active"):
			mounted_wheel.call("set_lug_slot_guide_active", slot_index, show_guide)
	else:
		if mounted_wheel != null and mounted_wheel.has_method("set_lug_slot_guide_active"):
			mounted_wheel.call("set_lug_slot_guide_active", slot_index, false)
		if wheel_interactable != null:
			wheel_interactable.on_focus_hover(actor, hit_pos)


func on_focus_exit() -> void:
	if mounted_wheel != null and mounted_wheel.has_method("set_lug_slot_guide_active"):
		mounted_wheel.call("set_lug_slot_guide_active", slot_index, false)
	if wheel_interactable != null:
		wheel_interactable.on_focus_exit()


func interact_hold(actor: Node, hit_pos: Vector3, delta: float) -> void:
	if not can_interact(actor):
		return
	if _is_lug_tool(actor):
		if not _one_shot_done:
			_one_shot_done = true
			mounted_wheel.call("interact_lug_slot", actor, slot_index)
	elif wheel_interactable != null:
		wheel_interactable.interact_hold(actor, hit_pos, delta)


func interact_hold_end(actor: Node) -> void:
	_one_shot_done = false
	if wheel_interactable != null:
		wheel_interactable.interact_hold_end(actor)
