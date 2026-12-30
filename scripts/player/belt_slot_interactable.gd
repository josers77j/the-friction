class_name BeltSlotInteractable
extends Interactable

@export var slot_index: int = 0
@export var is_lug_pouch: bool = false

var belt_rig: Node = null


func _init() -> void:
	action_name = &"hand_right"
	max_distance = 1.25


func can_interact(actor: Node) -> bool:
	if not enabled or belt_rig == null:
		return false
	return bool(belt_rig.call("can_interact_slot", actor, slot_index, is_lug_pouch))


func get_prompt_key(actor: Node) -> String:
	if belt_rig == null:
		return ""
	return String(belt_rig.call("get_slot_prompt_key", actor, slot_index, is_lug_pouch))


func interact(actor: Node) -> void:
	if not can_interact(actor):
		return
	belt_rig.call("interact_slot", actor, slot_index, is_lug_pouch)
	interacted.emit(actor)


func get_highlight_targets() -> Array[Node]:
	if belt_rig == null:
		return []
	return belt_rig.call("get_slot_highlight_targets", slot_index, is_lug_pouch)


func use_thin_outline() -> bool:
	return true
