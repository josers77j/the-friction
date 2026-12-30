class_name TestPlayerCrouchJump
extends GdUnitTestSuite

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")


func _wait_physics(frames: int = 3) -> void:
	for i in range(frames):
		await get_tree().physics_frame


func test_crouch_ceiling_clearance_jump_and_motion_intensity_zero() -> void:
	var root: Node3D = auto_free(Node3D.new())
	add_child(root)

	# Suelo en capa world (1)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	floor_body.position = Vector3(0.0, -0.25, 0.0)
	var floor_col := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(10.0, 0.5, 10.0)
	floor_col.shape = floor_shape
	floor_body.add_child(floor_col)
	root.add_child(floor_body)

	var player: Player = PLAYER_SCENE.instantiate() as Player
	player.start_seated = false
	player.position = Vector3(0.0, 0.05, 0.0)
	root.add_child(player)

	await _wait_physics(6)
	var walk_state: WalkingState = player.state_machine.current_state as WalkingState
	assert_object(walk_state).is_not_null()

	# 1. Alternar agacharse -> baja cápsula y cuello
	walk_state.request_crouch_toggle()
	await _wait_physics(30)
	assert_bool(walk_state.is_crouching).is_true()
	assert_float(player.get_capsule_height()).is_less(1.20)

	# 2. Colocar techo bajo (y = 1.40) -> no puede pararse
	var ceiling := StaticBody3D.new()
	ceiling.collision_layer = 1
	ceiling.collision_mask = 0
	ceiling.position = Vector3(0.0, 1.40, 0.0)
	var ceil_col := CollisionShape3D.new()
	var ceil_shape := BoxShape3D.new()
	ceil_shape.size = Vector3(4.0, 0.2, 4.0)
	ceil_col.shape = ceil_shape
	ceiling.add_child(ceil_col)
	root.add_child(ceiling)

	await _wait_physics(3)
	walk_state.request_crouch_toggle() # pide pararse
	await _wait_physics(10)
	assert_bool(player.can_stand_up()).is_false()
	assert_bool(walk_state.is_crouching).is_true()

	# 3. Retirar techo -> se levanta automáticamente al quedar libre
	ceiling.queue_free()
	await _wait_physics(30)
	assert_bool(player.can_stand_up()).is_true()
	assert_bool(walk_state.is_crouching).is_false()
	assert_float(player.get_capsule_height()).is_greater(1.60)

	# 4. Saltar desde el suelo
	var y_before_jump: float = player.global_position.y
	var jumped: bool = walk_state.perform_jump()
	assert_bool(jumped).is_true()
	await _wait_physics(6)
	assert_float(player.global_position.y).is_greater(y_before_jump + 0.1)

	# 5. Accesibilidad: camera_motion_intensity = 0.0 anula desplazamiento de capas
	var zero_cfg: PlayerMovementConfig = player.movement_config.duplicate() as PlayerMovementConfig
	zero_cfg.camera_motion_intensity = 0.0
	player.movement_config = zero_cfg
	player.camera_rig.setup(zero_cfg)
	player.camera_rig.impulse_kick(1.0)
	player.camera_rig.update_motion(0.016, Vector3(0.0, 0.0, -3.0), true, false, false, 1.0, true)
	assert_vector(player.camera_rig.motion_layer.position).is_equal(Vector3.ZERO)
	assert_vector(player.camera_rig.impulse_layer.position).is_equal(Vector3.ZERO)
