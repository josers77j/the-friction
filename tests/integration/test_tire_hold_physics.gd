class_name TestTireHoldPhysics
extends GdUnitTestSuite

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const TIRE_SCENE: PackedScene = preload("res://scenes/props/tire.tscn")


func _wait_physics(frames: int = 2) -> void:
	for i in range(frames):
		await get_tree().physics_frame


func test_holding_tire_does_not_push_player_back_and_prevents_regrab_on_launch() -> void:
	var root: Node3D = auto_free(Node3D.new())
	add_child(root)

	# Suelo en capa world (1)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	floor_body.position = Vector3(0.0, -0.25, 0.0)
	var floor_col := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(12.0, 0.5, 12.0)
	floor_col.shape = floor_shape
	floor_body.add_child(floor_col)
	root.add_child(floor_body)

	var player: Player = PLAYER_SCENE.instantiate() as Player
	player.start_seated = false
	player.position = Vector3(0.0, 0.0, 2.0)
	root.add_child(player)

	var tire: TireBody = TIRE_SCENE.instantiate() as TireBody
	tire.position = Vector3(0.0, 0.36, 0.9)
	root.add_child(tire)

	await _wait_physics(2)

	# Agarrar el neumático con excepción física bidireccional
	player.hands.grab_tire(tire, player.get_rid())
	assert_bool(player.hands.has_tire()).is_true()

	# 1. Quieto: el neumático NO debe empujar al jugador hacia atrás (+Z)
	for i in range(10):
		player.hands.update_held_tire(
			player.camera,
			player.global_position,
			player.global_transform.basis,
			Vector3.ZERO,
			player.wheel_balance
		)
		player.velocity = Vector3.ZERO
		player.move_and_slide()
		await get_tree().physics_frame

	assert_float(absf(player.global_position.z - 2.0)).is_less(0.08)

	# 2. Caminando hacia adelante (-Z): el jugador avanza normalmente sin ser empujado atrás
	var z_before_walk: float = player.global_position.z
	for i in range(10):
		player.velocity = Vector3(0.0, 0.0, -2.5)
		player.move_and_slide()
		player.hands.update_held_tire(
			player.camera,
			player.global_position,
			player.global_transform.basis,
			player.velocity,
			player.wheel_balance
		)
		await get_tree().physics_frame

	assert_float(player.global_position.z).is_less(z_before_walk - 0.15)

	# 3. Al lanzar rodando, no permite re-agarrar en el aire hasta soltar hand_left
	player.hands.launch_tire_rolling(Vector3(0.0, 0.0, -1.0), Vector3.ZERO, player.wheel_balance)
	assert_bool(player.hands.has_tire()).is_false()
	assert_bool(player.hands.try_grab_tire(player.camera, player.get_rid())).is_false()
