class_name ToolReturnInteractable
extends Interactable


func _init() -> void:
	action_name = &"hand_right"
	prompt_key = "PROMPT_RETURN_TOOL"


func can_interact(actor: Node) -> bool:
	if not enabled or not (actor is Player):
		return false
	var player: Player = actor as Player
	return player.hands.equipped_tool != ToolTypes.Type.NONE


func interact(actor: Node) -> void:
	if not can_interact(actor):
		return
	var player: Player = actor as Player
	player.hands.drop_tool()
	interacted.emit(actor)


func get_highlight_targets() -> Array[Node]:
	return []
