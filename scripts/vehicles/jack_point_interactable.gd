class_name JackPointInteractable
extends Interactable

var jack_already_placed: bool = false


func can_interact(actor: Node) -> bool:
	if not enabled or jack_already_placed:
		return false
	if actor is Player:
		return (actor as Player).hands.equipped_tool == ToolTypes.Type.HYDRAULIC_JACK
	return false
