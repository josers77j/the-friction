class_name BoardInteractable
extends Interactable

signal stroke_held(actor: Node, world_hit: Vector3, delta: float)
signal stroke_ended()


func can_interact(actor: Node) -> bool:
	if not enabled:
		return false
	if actor is Player:
		var tool_type: int = (actor as Player).hands.equipped_tool
		return tool_type == ToolTypes.Type.MARKER or tool_type == ToolTypes.Type.ERASER
	return false


func get_prompt_key(actor: Node) -> String:
	if actor is Player:
		var tool_type: int = (actor as Player).hands.equipped_tool
		if tool_type == ToolTypes.Type.MARKER:
			return "PROMPT_DRAW_BOARD"
		if tool_type == ToolTypes.Type.ERASER:
			return "PROMPT_ERASE_BOARD"
	return ""


func interact_hold(actor: Node, hit_pos: Vector3, delta: float) -> void:
	if not can_interact(actor):
		return
	stroke_held.emit(actor, hit_pos, delta)


func interact_hold_end(_actor: Node) -> void:
	stroke_ended.emit()


func get_highlight_targets() -> Array[Node]:
	return []
