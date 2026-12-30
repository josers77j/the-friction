class_name JackPointInteractable
extends Interactable

signal hover_updated(hit_pos: Vector3)
signal hover_ended()

var jack_already_placed: bool = false


func can_interact(actor: Node) -> bool:
	if not enabled or jack_already_placed:
		return false
	if actor is Player:
		return (actor as Player).hands.equipped_tool == ToolTypes.Type.HYDRAULIC_JACK
	return false


func on_focus_hover(actor: Node, hit_pos: Vector3) -> void:
	if can_interact(actor):
		hover_updated.emit(hit_pos)


func on_focus_exit() -> void:
	hover_ended.emit()


func get_highlight_targets() -> Array[Node]:
	return []
