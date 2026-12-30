class_name HoseNozzleInteractable
extends Interactable

var compressor: Node = null


func _init() -> void:
	action_name = &"hand_right"
	secondary_action_name = &"interact"
	max_distance = 2.6


func can_interact(actor: Node) -> bool:
	if not enabled or compressor == null:
		return false
	return bool(compressor.call("can_primary_nozzle", actor))


func get_prompt_key(actor: Node) -> String:
	if compressor == null:
		return ""
	return String(compressor.call("get_primary_nozzle_prompt", actor))


func interact(actor: Node) -> void:
	if not can_interact(actor):
		return
	compressor.call("interact_primary_nozzle", actor)
	interacted.emit(actor)


func can_secondary_interact(actor: Node) -> bool:
	if not enabled or compressor == null:
		return false
	return bool(compressor.call("can_secondary_nozzle", actor))


func get_secondary_prompt_key(actor: Node) -> String:
	if compressor == null:
		return ""
	return String(compressor.call("get_secondary_nozzle_prompt", actor))


func secondary_interact(actor: Node) -> void:
	if not can_secondary_interact(actor):
		return
	compressor.call("interact_secondary_nozzle", actor)
	secondary_interacted.emit(actor)


func get_highlight_targets() -> Array[Node]:
	if compressor == null:
		return []
	return compressor.call("get_nozzle_highlight_targets")
