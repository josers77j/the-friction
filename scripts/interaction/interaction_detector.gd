class_name InteractionDetector
extends RayCast3D

signal focus_changed(interactable: Interactable)

var actor: Node = null
var focused: Interactable = null
var detection_enabled: bool = true

var _holding_target: Interactable = null
var _highlighter := SelectionHighlighter.new()
var _last_highlight_owner: Object = null
var _last_highlight_targets: Array[Node] = []
var _last_highlight_thin: bool = false
var _last_primary_key: String = ""
var _last_primary_action: StringName = &""
var _last_secondary_key: String = ""
var _last_secondary_action: StringName = &""


func _exit_tree() -> void:
	_highlighter.clear()
	_last_highlight_owner = null
	_last_highlight_targets.clear()


func _physics_process(delta: float) -> void:
	if not detection_enabled:
		_end_active_hold()
		_highlighter.clear()
		_last_highlight_owner = null
		_last_highlight_targets.clear()
		if focused != null or not _last_primary_key.is_empty():
			if focused != null and is_instance_valid(focused):
				focused.on_focus_exit()
			focused = null
			_last_primary_key = ""
			_last_secondary_key = ""
			focus_changed.emit(null)
			UiEvents.emit_prompt_changed("", &"interact")
		return

	scan()
	if focused != null:
		if focused.supports_hold and Input.is_action_pressed(focused.action_name) and is_colliding():
			if _holding_target != null and _holding_target != focused:
				_holding_target.interact_hold_end(actor)
			_holding_target = focused
			focused.interact_hold(actor, get_collision_point(), delta)
		else:
			_end_active_hold()
			if not focused.supports_hold and Input.is_action_just_pressed(focused.action_name):
				trigger_focused()
			elif focused.can_secondary_interact(actor) and Input.is_action_just_pressed(focused.secondary_action_name):
				trigger_secondary_focused()
	else:
		_end_active_hold()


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
		if focused != null and is_instance_valid(focused):
			focused.on_focus_exit()
		focused = candidate
		focus_changed.emit(focused)

	if focused != null and is_colliding():
		focused.on_focus_hover(actor, get_collision_point())

	_update_highlight()

	var p_key: String = focused.get_prompt_key(actor) if focused != null else ""
	var p_act: StringName = focused.action_name if focused != null else &"interact"
	if focused == null and actor is Player:
		var magnet_key: String = (actor as Player).hands.get_magnet_prompt_key()
		if not magnet_key.is_empty():
			p_key = magnet_key
			p_act = &""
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


func _end_active_hold() -> void:
	if _holding_target != null and is_instance_valid(_holding_target):
		_holding_target.interact_hold_end(actor)
	_holding_target = null


func _update_highlight() -> void:
	var target_owner: Object = focused
	if focused != null:
		var targets: Array[Node] = focused.get_highlight_targets()
		var thin: bool = focused.use_thin_outline()
		if _last_highlight_owner != target_owner or _last_highlight_thin != thin or not _same_target_list(targets, _last_highlight_targets):
			_last_highlight_owner = target_owner
			_last_highlight_thin = thin
			_last_highlight_targets = targets.duplicate()
			_highlighter.set_targets(targets, thin)
		return

	# Si no hay Interactable enfocado, resaltar neumáticos sueltos listos para agarrar con Clic der.
	var loose_tire: TireBody = _find_aimed_loose_tire()
	if loose_tire != null:
		if _last_highlight_owner != loose_tire:
			_last_highlight_owner = loose_tire
			_last_highlight_thin = false
			_last_highlight_targets = [loose_tire]
			_highlighter.set_targets([loose_tire], false)
		return

	if _last_highlight_owner != null:
		_last_highlight_owner = null
		_last_highlight_thin = false
		_last_highlight_targets.clear()
		_highlighter.clear()


static func _same_target_list(a: Array[Node], b: Array[Node]) -> bool:
	if a.size() != b.size():
		return false
	for i in range(a.size()):
		if a[i] != b[i]:
			return false
	return true


func _find_aimed_loose_tire() -> TireBody:
	if not (actor is Player):
		return null
	var p: Player = actor as Player
	if p.hands.has_tire() or not is_inside_tree():
		return null
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var origin: Vector3 = global_position
	var end: Vector3 = origin - global_transform.basis.z * Hands.GRAB_TIRE_DIST
	var query := PhysicsRayQueryParameters3D.create(origin, end, 5) # world (1) | tires (4)
	query.exclude = [p.get_rid()]
	var hit: Dictionary = space_state.intersect_ray(query)
	if not hit.is_empty() and hit.get("collider") is TireBody:
		return hit.get("collider") as TireBody
	return null


func _resolve_interactable(collider: Object) -> Interactable:
	if collider is Interactable:
		return collider as Interactable
	if collider is Node:
		for child in (collider as Node).get_children():
			if child is Interactable:
				return child as Interactable
	return null
