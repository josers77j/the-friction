class_name TestBeltAndHands
extends GdUnitTestSuite

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")


func _step_hands(hands: Hands, steps: int = 24, dt: float = 0.05) -> void:
	for i in range(steps):
		hands._process(dt)


func test_outlast2_hand_poses_and_look_down_belt_behavior() -> void:
	var root: Node3D = auto_free(Node3D.new())
	add_child(root)

	var player: Player = PLAYER_SCENE.instantiate() as Player
	player.start_seated = false
	root.add_child(player)
	await get_tree().process_frame

	var left_hand: Node3D = player.hands.get_node("LeftHand") as Node3D
	var right_hand: Node3D = player.hands.get_node("RightHand") as Node3D

	# 1. Manos libres: ambas reposan bajas estilo Outlast 2
	_step_hands(player.hands)
	assert_float(left_hand.position.y).is_less(-0.35)
	assert_float(right_hand.position.y).is_less(-0.35)

	# 2. Herramienta pequeña: sube mano derecha, izquierda sigue baja
	player.hands.equip_tool(ToolTypes.Type.LUG_WRENCH)
	_step_hands(player.hands)
	assert_float(right_hand.position.y).is_greater(-0.30)
	assert_float(left_hand.position.y).is_less(-0.35)

	# 3. Mirar ligeramente abajo (-55°, como al ver una llanta en el suelo) NO activa el cinturón
	player.pitch_rad = deg_to_rad(-55.0)
	player.camera_rig.set_look_pitch(player.pitch_rad)
	player.tool_belt.sync_with_player(1.60, player.pitch_rad, false)
	assert_bool(player.hands.is_offering_to_belt()).is_false()
	assert_bool(player.hands.is_looking_at_belt()).is_false()
	var slot_ints: Array[BeltSlotInteractable] = player.tool_belt.get_slot_interactables()
	assert_bool(slot_ints[0].monitorable).is_false()

	# Mirar bien hacia abajo (-76°) con herramienta pequeña: activa oferta y slots del cinturón
	player.pitch_rad = deg_to_rad(-76.0)
	player.camera_rig.set_look_pitch(player.pitch_rad)
	player.tool_belt.sync_with_player(1.60, player.pitch_rad, false)
	assert_bool(player.hands.is_offering_to_belt()).is_true()
	assert_bool(player.hands.is_looking_at_belt()).is_true()
	assert_bool(slot_ints[0].monitorable).is_true()

	# Guardar en cinturón y volver a sacar
	assert_bool(player.hands.stow_tool_in_belt(0)).is_true()
	assert_int(player.hands.equipped_tool).is_equal(ToolTypes.Type.NONE)
	assert_int(player.hands.belt_inventory.slots[0]).is_equal(ToolTypes.Type.LUG_WRENCH)
	assert_bool(player.hands.take_tool_from_belt(0)).is_true()
	assert_int(player.hands.equipped_tool).is_equal(ToolTypes.Type.LUG_WRENCH)
	assert_int(player.hands.belt_inventory.slots[0]).is_equal(ToolTypes.Type.NONE)

	# 4. Objeto grande (gato hidráulico): ambas manos suben, NO muestra oferta al cinturón y bloquea slots
	player.hands.equip_tool(ToolTypes.Type.HYDRAULIC_JACK)
	player.tool_belt.sync_with_player(1.60, player.pitch_rad, false)
	_step_hands(player.hands)
	assert_float(left_hand.position.y).is_greater(-0.32)
	assert_float(right_hand.position.y).is_greater(-0.32)
	assert_bool(player.hands.is_offering_to_belt()).is_false()
	assert_bool(player.hands.is_looking_at_belt()).is_false()
	for s_int in player.tool_belt.get_slot_interactables():
		assert_bool(s_int.monitorable).is_false()

	# 5. Birlos al bolsillo actualizan estado y Label3D diegético
	player.hands.add_lug_nut(3, true)
	assert_int(player.hands.belt_inventory.lug_nuts).is_equal(3)
	assert_int(player.hands.lug_nuts_carried).is_equal(3)
	assert_str(player.tool_belt.get_pouch_label_text()).is_equal("3")

	# 6. Cuello libre (±55°): girar la cabeza 30° quieto deja el cuerpo/cinturón quieto; 75° lo arrastra
	player.rotation.y = 0.0
	player.body_rig.reset_yaw(0.0)
	player.rotation.y = deg_to_rad(30.0)
	player.body_rig.update_body(0.016, player.rotation.y, Vector3.ZERO, PlayerBodyRig.Posture.STANDING)
	assert_float(player.body_rig.body_world_yaw).is_equal_approx(0.0, 0.001)

	player.rotation.y = deg_to_rad(75.0)
	player.body_rig.update_body(0.016, player.rotation.y, Vector3.ZERO, PlayerBodyRig.Posture.STANDING)
	assert_float(player.body_rig.body_world_yaw).is_equal_approx(deg_to_rad(20.0), 0.01)

	# 7. IK de brazos actualiza segmentos con transforms finitos
	player.body_rig.update_arm_ik(player.hands.get_left_wrist_global(), player.hands.get_right_wrist_global())
	var r_forearm: Node3D = player.body_rig.get_node("ArmsIK/RightForearm") as Node3D
	assert_bool(r_forearm.position.is_finite()).is_true()

	# 8. Cabeza real presente en modo SHADOWS_ONLY para no bloquear cámara FPS
	var head_mesh: MeshInstance3D = player.body_rig.get_node("Pelvis/Torso/HeadPivot/HeadMesh") as MeshInstance3D
	assert_object(head_mesh).is_not_null()
	assert_int(head_mesh.cast_shadow).is_equal(GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)

	# 9. HoverLabel3D se muestra con texto localizado al enfocar un slot ocupado del cinturón
	TranslationServer.set_locale("es")
	player.hands.equip_tool(ToolTypes.Type.HAMMER)
	player.hands.stow_tool_in_belt(1)
	player.pitch_rad = deg_to_rad(-76.0)
	player.tool_belt.sync_with_player(1.60, player.pitch_rad, false)
	var belt_slots: Array[BeltSlotInteractable] = player.tool_belt.get_slot_interactables()
	player.interaction_detector.focused = belt_slots[1]
	player.tool_belt.sync_with_player(1.60, player.pitch_rad, false)
	assert_bool(player.tool_belt.is_hover_label_visible()).is_true()
	assert_str(player.tool_belt.get_hover_label_text()).is_not_empty()
	player.interaction_detector.focused = null

	# 10. Retracción anti-clipping al acercar una pared frente a las manos
	player.rotation.y = 0.0
	player.pitch_rad = 0.0
	player.camera_rig.set_look_pitch(0.0)
	player.tool_belt.sync_with_player(1.60, 0.0, false)
	player.hands.equip_tool(ToolTypes.Type.LUG_WRENCH)
	_step_hands(player.hands)
	var open_z: float = right_hand.position.z

	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	wall.collision_mask = 0
	wall.position = player.camera.global_position - player.camera.global_transform.basis.z * 0.32
	var wall_col := CollisionShape3D.new()
	var wall_shape := BoxShape3D.new()
	wall_shape.size = Vector3(3.0, 3.0, 0.2)
	wall_col.shape = wall_shape
	wall.add_child(wall_col)
	root.add_child(wall)
	await get_tree().physics_frame
	await get_tree().physics_frame

	_step_hands(player.hands)
	assert_float(player.hands.wall_retract_amount).is_greater(0.4)
	assert_float(right_hand.position.z).is_greater(open_z + 0.12)
