class_name InteractionDetector
extends RayCast3D

signal focus_changed(interactable: Interactable)

var actor: Node = null
var focused: Interactable = null
var detection_enabled: bool = true

var _last_primary_key: String = ""
var _last_primary_action: StringName = &""
var _last_secondary_key: String = ""
var _last_secondary_action: StringName = &""


func _physics_process(_delta: float) -> void:
	if not detection_enabled:
		if focused != null or not _last_primary_key.is_empty():
			focused = null
			_last_primary_key = ""
			_last_secondary_key = ""
			focus_changed.emit(null)
			UiEvents.emit_prompt_changed("", &"interact")
		return

	scan()
	if focused != null:
		if Input.is_action_just_pressed(focused.action_name):
			trigger_focused()
		elif focused.can_secondary_interact(actor) and Input.is_action_just_pressed(focused.secondary_action_name):
			trigger_secondary_focused()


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

	var p_key: String = focused.get_prompt_key(actor) if focused != null else ""
	var p_act: StringName = focused.action_name if focused != null else &"interact"
	var s_key: String = ""
	var s_act: StringName = &""
	if focused != null and focused.can_secondary_interact(actor):
		s_key = focused.get_secondary_prompt_key(actor)
		s_act = focused.secondary_action_name

	if p_key != _last_primary_key or p_act != _last_primary_action or s_key != _last_secondary_key or s_act != _last_secondary_action:
		_last_primary_key = p_key
		_last_primary_action = p_act
		_last_secondary_key = s_key
		_last_secondary_action = s_act
		if s_key.is_empty():
			UiEvents.emit_prompt_changed(p_key, p_act)
		else:
			UiEvents.emit_dual_prompt_changed(p_key, p_act, s_key, s_act)

	return focused


func trigger_focused() -> bool:
	if focused == null or not focused.can_interact(actor):
		return false
	focused.interact(actor)
	return true


func trigger_secondary_focused() -> bool:
	if focused == null or not focused.can_secondary_interact(actor):
		return false
	focused.secondary_interact(actor)
	return true


func _resolve_interactable(collider: Object) -> Interactable:
	if collider is Interactable:
		return collider as Interactable
	if collider is Node:
		for child in (collider as Node).get_children():
			if child is Interactable:
				return child as Interactable
	return null
