class_name TestInteractionDetector
extends GdUnitTestSuite

const PROP_SCENE: PackedScene = preload("res://scenes/props/test_interactable.tscn")


func _wait_physics() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


func test_direct_detection_trigger_range_disabled_and_wall_occlusion() -> void:
	var root: Node3D = auto_free(Node3D.new())
	add_child(root)

	var detector := InteractionDetector.new()
	detector.target_position = Vector3(0.0, 0.0, -5.0)
	detector.collision_mask = 9
	detector.collide_with_areas = true
	detector.collide_with_bodies = true
	detector.position = Vector3(0.0, 0.5, 2.0)
	detector.actor = root
	root.add_child(detector)

	var prop: StaticBody3D = PROP_SCENE.instantiate() as StaticBody3D
	prop.position = Vector3(0.0, 0.5, 0.0)
	root.add_child(prop)

	var interactable: Interactable = prop.get_node("Interactable") as Interactable
	var triggered: Array[bool] = [false]
	interactable.interacted.connect(func(_actor: Node) -> void:
		triggered[0] = true
	)

	await _wait_physics()

	# 1. Línea directa dentro de max_distance (2.0 <= 2.5)
	var found: Interactable = detector.scan()
	assert_object(found).is_equal(interactable)
	assert_bool(detector.trigger_focused()).is_true()
	assert_bool(triggered[0]).is_true()

	# 2. Deshabilitado -> no detecta
	interactable.enabled = false
	assert_object(detector.scan()).is_null()
	interactable.enabled = true

	# 3. Fuera de rango (distancia > max_distance)
	prop.position = Vector3(0.0, 0.5, -2.5)
	await _wait_physics()
	assert_object(detector.scan()).is_null()

	# 4. De vuelta en rango, pero con una pared en capa world (1) en medio -> ocluido
	prop.position = Vector3(0.0, 0.5, 0.0)
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	wall.collision_mask = 0
	wall.position = Vector3(0.0, 0.5, 1.0)
	var wall_col := CollisionShape3D.new()
	var wall_shape := BoxShape3D.new()
	wall_shape.size = Vector3(2.0, 2.0, 0.2)
	wall_col.shape = wall_shape
	wall.add_child(wall_col)
	root.add_child(wall)

	await _wait_physics()
	assert_object(detector.scan()).is_null()
