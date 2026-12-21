class_name MountedWheelInteractable
extends Interactable


func get_prompt_key(actor: Node) -> String:
	if actor is Player:
		var tool_type: int = (actor as Player).hands.equipped_tool
		match tool_type:
			ToolTypes.Type.LUG_WRENCH:
				return "PROMPT_REMOVE_LUG"
			ToolTypes.Type.OIL_CAN:
				return "PROMPT_APPLY_OIL"
			ToolTypes.Type.HAMMER:
				return "PROMPT_HAMMER_WHEEL"
			_:
				return "PROMPT_KICK_WHEEL"
	return "PROMPT_KICK_WHEEL"
