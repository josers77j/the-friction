extends Node3D

var _rng := RandomNumberGenerator.new()
var _hud: Hud


func _enter_tree() -> void:
	InputSetup.ensure()


func _ready() -> void:
	_rng.randomize()

	var player_tuning: PlayerTuning = load("res://config/player_tuning.tres") as PlayerTuning
	var stool_tuning: StoolTuning = load("res://config/stool_tuning.tres") as StoolTuning

	_build_environment()
	_build_workshop()

	_hud = Hud.new()
	add_child(_hud)

	var workbench := Workbench.new()
	workbench.position = Vector3(-4.0, 0.0, -3.0)
	add_child(workbench)

	var stool := Stool.new()
	stool.position = Vector3(0.0, 0.05, 0.0)
	add_child(stool)

	var player := Player.new()
	player.position = Vector3(0.0, 0.0, 3.0)
	player.tuning = player_tuning
	player.stool_tuning = stool_tuning
	player.hud = _hud
	player.workbench = workbench
	add_child(player)

	# Pila inicial de 3 neumáticos ponchados cerca de (4, 0, -3)
	_spawn_tire(Vector3(4.0, 0.36, -3.0))
	_spawn_tire(Vector3(4.65, 0.36, -2.7))
	_spawn_tire(Vector3(3.45, 0.36, -2.7))


func _unhandled_input(event: InputEvent) -> void:
	InputSetup.track_input(event)

	if event.is_action_pressed("spawn_tire"):
		_spawn_tire(Vector3(0.0, 0.5, 6.0))
		if _hud != null:
			_hud.show_message("Nuevo neumático en la entrada")
	elif event.is_action_pressed("toggle_help"):
		if _hud != null:
			_hud.toggle_help()


func _spawn_tire(pos: Vector3) -> TireBody:
	var tire := TireBody.new()
	tire.state = TireState.random(_rng)
	tire.requested_method = CustomerRequest.random_method(_rng)
	tire.position = pos
	add_child(tire)
	return tire


func _build_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	add_child(sun)

	var light_a := OmniLight3D.new()
	light_a.position = Vector3(-3.0, 3.1, -1.5)
	light_a.light_energy = 1.6
	light_a.omni_range = 10.0
	light_a.light_color = Color(1.0, 0.95, 0.85)
	add_child(light_a)

	var light_b := OmniLight3D.new()
	light_b.position = Vector3(3.0, 3.1, 1.5)
	light_b.light_energy = 1.6
	light_b.omni_range = 10.0
	light_b.light_color = Color(1.0, 0.95, 0.85)
	add_child(light_b)


func _build_workshop() -> void:
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.42, 0.43, 0.45)
	floor_mat.roughness = 0.9

	var street_mat := StandardMaterial3D.new()
	street_mat.albedo_color = Color(0.20, 0.21, 0.23)
	street_mat.roughness = 0.95

	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.74, 0.72, 0.66)
	wall_mat.roughness = 0.9

	var crate_mat := StandardMaterial3D.new()
	crate_mat.albedo_color = Color(0.55, 0.39, 0.22)
	crate_mat.roughness = 0.85

	# Suelo taller 14x10 (x: -7..7, z: -5..5)
	_add_static_box(Vector3(0.0, -0.25, 0.0), Vector3(14.0, 0.5, 10.0), floor_mat)
	# Franja de calle de asfalto de 6 m afuera (z: 5..11)
	_add_static_box(Vector3(0.0, -0.25, 8.0), Vector3(14.0, 0.5, 6.0), street_mat)

	# Paredes de 3.5 m de alto
	# Trasera (z = -5)
	_add_static_box(Vector3(0.0, 1.75, -5.15), Vector3(14.0, 3.5, 0.3), wall_mat)
	# Izquierda (x = -7)
	_add_static_box(Vector3(-7.15, 1.75, 0.0), Vector3(0.3, 3.5, 10.6), wall_mat)
	# Derecha (x = +7)
	_add_static_box(Vector3(7.15, 1.75, 0.0), Vector3(0.3, 3.5, 10.6), wall_mat)
	# Frontal (z = +5) con abertura de garaje de 4 m al centro (x: -2..2)
	_add_static_box(Vector3(-4.5, 1.75, 5.15), Vector3(5.0, 3.5, 0.3), wall_mat)
	_add_static_box(Vector3(4.5, 1.75, 5.15), Vector3(5.0, 3.5, 0.3), wall_mat)

	# Obstáculos (cajas / estantes) para chocar con el taburete
	_add_static_box(Vector3(-5.8, 0.5, 2.2), Vector3(1.0, 1.0, 1.2), crate_mat)
	_add_static_box(Vector3(5.6, 0.75, 1.5), Vector3(1.2, 1.5, 1.0), crate_mat)
	_add_static_box(Vector3(1.5, 0.45, -3.8), Vector3(1.2, 0.9, 0.9), crate_mat)


func _add_static_box(pos: Vector3, box_size: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.position = pos

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	body.add_child(col)

	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = box_size
	mesh_inst.mesh = box
	mesh_inst.material_override = mat
	body.add_child(mesh_inst)

	add_child(body)
