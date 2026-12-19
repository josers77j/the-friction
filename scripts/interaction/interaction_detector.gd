class_name InteractionDetector
extends RayCast3D

signal focus_changed(interactable: Interactable)

var actor: Node = null
var focused: Interactable = null

var _last_prompt_key: String = ""
var _last_action_name: StringName = &""


func _physics_process(_delta: float) -> void:
	scan()
	if focused != null and Input.is_action_just_pressed(focused.action_name):
		trigger_focused()


func scan() -> Interactable:
	force_raycast_update()
	var candidate: Interactable = null

	if is_colliding():
		var collider: Object = get_collider()
		candidate = _resolve_interactable(collider)
		if candidate != null:
			var dist: float = global_position.distance_to(get_collision_point())
			if dist > candidate.max_distance or not candidate.can_interact(actor):
				candidate = null

	if candidate != focused:
		focused = candidate
		focus_changed.emit(focused)

	var new_key: String = focused.get_prompt_key(actor) if focused != null else ""
	var new_action: StringName = focused.action_name if focused != null else &"interact"
	if new_key != _last_prompt_key or new_action != _last_action_name:
		_last_prompt_key = new_key
		_last_action_name = new_action
		UiEvents.emit_prompt_changed(new_key, new_action)

	return focused


func trigger_focused() -> bool:
	if focused == null or not focused.can_interact(actor):
		return false
	focused.interact(actor)
	return true


func _resolve_interactable(collider: Object) -> Interactable:
	if collider is Interactable:
		return collider as Interactable
	if collider is Node:
		for child in (collider as Node).get_children():
			if child is Interactable:
				return child as Interactable
	return null
