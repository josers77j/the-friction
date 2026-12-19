class_name Hands
extends Node3D

const LEFT_BASE_POS := Vector3(-0.25, -0.25, -0.45)
const RIGHT_BASE_POS := Vector3(0.25, -0.25, -0.45)
const GRAB_LOCAL_OFFSET := Vector3(-0.15, -0.45, -0.75)
const ROLL_LAUNCH_SPEED: float = 4.5

var held_tire: TireBody = null

var _left_hand: Node3D
var _right_hand: Node3D
var _spray_bottle: Node3D
var _sway_offset := Vector2.ZERO
var _idle_time: float = 0.0
var _right_push_z: float = 0.0
var _push_tween: Tween


func _ready() -> void:
	_left_hand = _build_hand(LEFT_BASE_POS)
	add_child(_left_hand)

	_right_hand = _build_hand(RIGHT_BASE_POS)
	add_child(_right_hand)

	_spray_bottle = _build_spray_bottle()
	_spray_bottle.visible = false
	_right_hand.add_child(_spray_bottle)


func _build_hand(base_pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = base_pos

	var glove := MeshInstance3D.new()
	var glove_box := BoxMesh.new()
	glove_box.size = Vector3(0.09, 0.05, 0.16)
	glove.mesh = glove_box
	var glove_mat := StandardMaterial3D.new()
	glove_mat.albedo_color = Color(0.76, 0.42, 0.18)
	glove_mat.roughness = 0.8
	glove.material_override = glove_mat
	root.add_child(glove)

	var arm := MeshInstance3D.new()
	var arm_cyl := CylinderMesh.new()
	arm_cyl.top_radius = 0.038
	arm_cyl.bottom_radius = 0.044
	arm_cyl.height = 0.28
	arm.mesh = arm_cyl
	arm.rotation.x = PI * 0.5
	arm.position = Vector3(0.0, -0.01, 0.21)
	var arm_mat := StandardMaterial3D.new()
	arm_mat.albedo_color = Color(0.20, 0.30, 0.46)
	arm_mat.roughness = 0.85
	arm.material_override = arm_mat
	root.add_child(arm)

	return root


func _build_spray_bottle() -> Node3D:
	var bottle := Node3D.new()
	bottle.position = Vector3(0.0, 0.06, -0.06)

	var body := MeshInstance3D.new()
	var body_cyl := CylinderMesh.new()
	body_cyl.top_radius = 0.028
	body_cyl.bottom_radius = 0.034
	body_cyl.height = 0.14
	body.mesh = body_cyl
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.18, 0.52, 0.88)
	body_mat.roughness = 0.35
	body.material_override = body_mat
	bottle.add_child(body)

	var nozzle := MeshInstance3D.new()
	var nozzle_box := BoxMesh.new()
	nozzle_box.size = Vector3(0.025, 0.035, 0.06)
	nozzle.mesh = nozzle_box
	nozzle.position = Vector3(0.0, 0.085, -0.015)
	var nozzle_mat := StandardMaterial3D.new()
	nozzle_mat.albedo_color = Color(0.92, 0.92, 0.92)
	nozzle.material_override = nozzle_mat
	bottle.add_child(nozzle)

	return bottle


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


func set_spray_visible(is_visible: bool) -> void:
	if _spray_bottle != null:
		_spray_bottle.visible = is_visible


func has_tire() -> bool:
	return held_tire != null


func grab_tire(tire: TireBody) -> void:
	held_tire = tire
	held_tire.set_held(true)


func update_held_tire(camera: Camera3D, player_basis: Basis) -> void:
	if held_tire == null:
		return
	var grab_pos: Vector3 = camera.to_global(GRAB_LOCAL_OFFSET)
	var right: Vector3 = player_basis.x
	right.y = 0.0
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	right = right.normalized()
	var up := Vector3.UP
	var z_axis: Vector3 = right.cross(up).normalized()
	held_tire.global_transform = Transform3D(Basis(right, up, z_axis), grab_pos)


func release_tire(player_velocity: Vector3) -> void:
	if held_tire == null:
		return
	var tire: TireBody = held_tire
	held_tire = null
	tire.set_held(false)
	tire.linear_velocity = player_velocity
	tire.angular_velocity = Vector3.ZERO


func take_held_tire() -> TireBody:
	var tire: TireBody = held_tire
	held_tire = null
	return tire


func play_right_push() -> void:
	if _push_tween != null and _push_tween.is_valid():
		_push_tween.kill()
	_push_tween = create_tween()
	_push_tween.tween_property(self, "_right_push_z", -0.14, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_push_tween.tween_property(self, "_right_push_z", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func launch_tire_rolling(player_pos: Vector3, forward_flat: Vector3, right_flat: Vector3, player_velocity: Vector3) -> void:
	if held_tire == null:
		return
	var tire: TireBody = held_tire
	held_tire = null

	var fwd: Vector3 = forward_flat.normalized()
	var right: Vector3 = right_flat.normalized()
	var up := Vector3.UP
	var z_axis: Vector3 = right.cross(up).normalized()

	var launch_pos: Vector3 = player_pos + fwd * 0.8 + up * 0.35
	tire.global_transform = Transform3D(Basis(right, up, z_axis), launch_pos)
	tire.set_held(false)
	tire.linear_velocity = fwd * ROLL_LAUNCH_SPEED + player_velocity
	tire.angular_velocity = Vector3.UP.cross(fwd) * (ROLL_LAUNCH_SPEED / TireBody.RADIUS)
