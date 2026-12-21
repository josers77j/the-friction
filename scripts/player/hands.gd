class_name Hands
extends Node3D

const LEFT_BASE_POS := Vector3(-0.25, -0.25, -0.45)
const RIGHT_BASE_POS := Vector3(0.25, -0.25, -0.45)
const GRAB_LOCAL_OFFSET := Vector3(-0.14, -0.28, -1.05)
const GRAB_TIRE_DIST: float = 2.2
const MIN_TIRE_FLOOR_CLEARANCE: float = 0.08

@onready var _left_hand: Node3D = $LeftHand
@onready var _right_hand: Node3D = $RightHand
@onready var _lug_wrench_visual: Node3D = $RightHand/LugWrenchVisual
@onready var _hammer_visual: Node3D = $RightHand/HammerVisual
@onready var _oil_can_visual: Node3D = $RightHand/OilCanVisual
@onready var _jack_visual: Node3D = $RightHand/JackVisual

var equipped_tool: int = ToolTypes.Type.NONE
var lug_nuts_carried: int = 0
var held_tire: TireBody = null

var _holder_rid: RID = RID()
var _wait_left_release: bool = false
var _equipped_source: Node = null
var _sway_offset := Vector2.ZERO
var _idle_time: float = 0.0
var _right_push_z: float = 0.0
var _push_tween: Tween


func _ready() -> void:
	_update_tool_visuals()


func _exit_tree() -> void:
	if has_tire():
		_clear_collision_exception(held_tire)


func _process(delta: float) -> void:
	_idle_time += delta
	_sway_offset = _sway_offset.lerp(Vector2.ZERO, minf(1.0, delta * 10.0))

	var idle_y: float = sin(_idle_time * 2.2) * 0.008
	var idle_x: float = cos(_idle_time * 1.1) * 0.004
	var sway_vec := Vector3(_sway_offset.x, _sway_offset.y, 0.0)

	var left_target: Vector3 = LEFT_BASE_POS + Vector3(idle_x, idle_y, 0.0) + sway_vec
	if held_tire != null:
		left_target += Vector3(0.04, -0.04, -0.08)
	_left_hand.position = left_target

	var right_target: Vector3 = RIGHT_BASE_POS + Vector3(-idle_x, -idle_y, _right_push_z) + sway_vec
	_right_hand.position = right_target


func add_look_sway(delta_yaw: float, delta_pitch: float) -> void:
	_sway_offset.x = clampf(_sway_offset.x - delta_yaw * 0.12, -0.045, 0.045)
	_sway_offset.y = clampf(_sway_offset.y + delta_pitch * 0.12, -0.045, 0.045)


func play_right_action() -> void:
	if _push_tween != null and _push_tween.is_valid():
		_push_tween.kill()
	_push_tween = create_tween()
	_push_tween.tween_property(self, "_right_push_z", -0.14, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_push_tween.tween_property(self, "_right_push_z", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func equip_tool(tool_type: int, source_pickup: Node = null) -> void:
	if _equipped_source != null and is_instance_valid(_equipped_source) and _equipped_source != source_pickup:
		if _equipped_source.has_method("return_to_rack"):
			_equipped_source.call("return_to_rack")

	equipped_tool = tool_type
	_equipped_source = source_pickup
	_update_tool_visuals()
	UiEvents.emit_tool_changed(ToolTypes.name_key(equipped_tool))


func consume_equipped_tool() -> void:
	equipped_tool = ToolTypes.Type.NONE
	_equipped_source = null
	_update_tool_visuals()
	UiEvents.emit_tool_changed(ToolTypes.name_key(equipped_tool))


func drop_tool() -> bool:
	if equipped_tool == ToolTypes.Type.NONE:
		return false
	if _equipped_source != null and is_instance_valid(_equipped_source):
		if _equipped_source.has_method("return_to_rack"):
			_equipped_source.call("return_to_rack")
	equipped_tool = ToolTypes.Type.NONE
	_equipped_source = null
	_update_tool_visuals()
	UiEvents.emit_tool_changed(ToolTypes.name_key(equipped_tool))
	UiEvents.emit_message_requested("MSG_TOOL_DROPPED", 1.8)
	return true


func add_lug_nut() -> void:
	lug_nuts_carried += 1
	UiEvents.emit_lug_nuts_changed(lug_nuts_carried)
	UiEvents.emit_message_requested("MSG_LUG_PICKED_UP", 1.5)


func has_tire() -> bool:
	return held_tire != null and is_instance_valid(held_tire)


func process_free_input(player: Player) -> void:
	if Input.is_action_pressed("hand_left"):
		if not has_tire() and not _wait_left_release:
			try_grab_tire(player.camera, player.get_rid())
		if has_tire():
			update_held_tire(
				player.camera,
				player.global_position,
				player.global_transform.basis,
				player.velocity,
				player.wheel_balance
			)
	else:
		_wait_left_release = false
		if has_tire():
			release_tire(player.velocity)

	if Input.is_action_just_pressed("hand_right"):
		play_right_action()
		if has_tire():
			var basis_yaw := Basis(Vector3.UP, player.rotation.y)
			launch_tire_rolling(-basis_yaw.z, player.velocity, player.wheel_balance)


func grab_tire(tire: TireBody, holder_rid: RID) -> void:
	if has_tire():
		release_tire(Vector3.ZERO)
	held_tire = tire
	_holder_rid = holder_rid
	held_tire.set_held_physics(true)
	if _holder_rid.is_valid():
		PhysicsServer3D.body_add_collision_exception(_holder_rid, held_tire.get_rid())
		PhysicsServer3D.body_add_collision_exception(held_tire.get_rid(), _holder_rid)


func try_grab_tire(camera: Camera3D, holder_rid: RID) -> bool:
	if _wait_left_release:
		return false
	if has_tire():
		return true
	var space_state: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state
	var origin: Vector3 = camera.global_position
	var end: Vector3 = origin - camera.global_transform.basis.z * GRAB_TIRE_DIST
	var query := PhysicsRayQueryParameters3D.create(origin, end, 5) # world (1) | tires (4)
	if holder_rid.is_valid():
		query.exclude = [holder_rid]
	var hit: Dictionary = space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	var collider: Object = hit.get("collider")
	if collider is TireBody:
		grab_tire(collider as TireBody, holder_rid)
		return true
	return false


func update_held_tire(
	camera: Camera3D,
	player_pos: Vector3,
	player_basis: Basis,
	player_velocity: Vector3,
	balance: WheelRemovalBalance
) -> void:
	if not has_tire():
		held_tire = null
		return
	var target_pos: Vector3 = camera.to_global(GRAB_LOCAL_OFFSET)
	target_pos.y = maxf(target_pos.y, player_pos.y + TireBody.RADIUS + MIN_TIRE_FLOOR_CLEARANCE)

	var offset: Vector3 = target_pos - held_tire.global_position
	if offset.length() > balance.tire_hold_max_dist:
		release_tire(Vector3.ZERO)
		_wait_left_release = true
		return

	var desired_vel: Vector3 = player_velocity + offset * balance.tire_hold_spring
	if desired_vel.length() > balance.tire_hold_max_speed:
		desired_vel = desired_vel.normalized() * balance.tire_hold_max_speed
	held_tire.linear_velocity = desired_vel

	# Alinear suavemente el eje del neumático eligiendo el sentido más cercano (simetría axial)
	var right := Vector3(player_basis.x.x, 0.0, player_basis.x.z)
	if right.length_squared() > 0.001:
		right = right.normalized()
		var current_axis: Vector3 = held_tire.global_transform.basis.x.normalized()
		if current_axis.dot(right) < 0.0:
			right = -right
		held_tire.angular_velocity = current_axis.cross(right) * 8.0


func release_tire(player_velocity: Vector3) -> void:
	if not has_tire():
		held_tire = null
		_holder_rid = RID()
		return
	var tire: TireBody = held_tire
	held_tire = null
	_clear_collision_exception(tire)
	tire.set_held_physics(false)
	tire.linear_velocity = player_velocity
	tire.angular_velocity = Vector3.ZERO


func launch_tire_rolling(
	forward_flat: Vector3,
	player_velocity: Vector3,
	balance: WheelRemovalBalance
) -> void:
	if not has_tire():
		held_tire = null
		_holder_rid = RID()
		return
	_wait_left_release = true
	var tire: TireBody = held_tire
	held_tire = null
	_clear_collision_exception(tire)
	var fwd: Vector3 = forward_flat.normalized()
	tire.set_held_physics(false)
	var speed: float = balance.tire_roll_launch_speed
	tire.linear_velocity = fwd * speed + player_velocity
	tire.angular_velocity = Vector3.UP.cross(fwd) * (speed / TireBody.RADIUS)


func _clear_collision_exception(tire: TireBody) -> void:
	if _holder_rid.is_valid() and is_instance_valid(tire):
		PhysicsServer3D.body_remove_collision_exception(_holder_rid, tire.get_rid())
		PhysicsServer3D.body_remove_collision_exception(tire.get_rid(), _holder_rid)
	_holder_rid = RID()


func _update_tool_visuals() -> void:
	if _lug_wrench_visual == null:
		return
	_lug_wrench_visual.visible = equipped_tool == ToolTypes.Type.LUG_WRENCH
	_hammer_visual.visible = equipped_tool == ToolTypes.Type.HAMMER
	_oil_can_visual.visible = equipped_tool == ToolTypes.Type.OIL_CAN
	_jack_visual.visible = equipped_tool == ToolTypes.Type.HYDRAULIC_JACK
