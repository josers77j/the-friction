class_name Workbench
extends Node3D

const ROTATE_SPEED_DEG: float = 90.0

var mounted_tire: TireBody = null

var _mount: Node3D
var _mount_spinner: Node3D
var _dock_marker: Marker3D
var _note_label: Label3D
var _bubble_particles: CPUParticles3D = null


func _ready() -> void:
	add_to_group("workbench")

	var body := StaticBody3D.new()
	body.add_to_group("workbench")
	add_child(body)

	var col := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(1.6, 0.9, 0.8)
	col.shape = box_shape
	col.position = Vector3(0.0, 0.45, 0.0)
	body.add_child(col)

	var table_mesh := MeshInstance3D.new()
	var table_box := BoxMesh.new()
	table_box.size = Vector3(1.6, 0.9, 0.8)
	table_mesh.mesh = table_box
	table_mesh.position = Vector3(0.0, 0.45, 0.0)
	var table_mat := StandardMaterial3D.new()
	table_mat.albedo_color = Color(0.45, 0.34, 0.24)
	table_mat.roughness = 0.85
	table_mesh.material_override = table_mat
	body.add_child(table_mesh)

	var clamp_post := MeshInstance3D.new()
	var post_box := BoxMesh.new()
	post_box.size = Vector3(0.16, 0.45, 0.16)
	clamp_post.mesh = post_box
	clamp_post.position = Vector3(0.0, 1.1, 0.0)
	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.28, 0.30, 0.34)
	metal_mat.metallic = 0.5
	clamp_post.material_override = metal_mat
	add_child(clamp_post)

	_mount = Node3D.new()
	_mount.name = "Mount"
	_mount.position = Vector3(0.0, 1.3, 0.0)
	_mount.rotation.y = deg_to_rad(-35.0)
	add_child(_mount)

	_mount_spinner = Node3D.new()
	_mount_spinner.name = "MountSpinner"
	_mount.add_child(_mount_spinner)

	_dock_marker = Marker3D.new()
	_dock_marker.name = "Dock"
	_dock_marker.position = Vector3(0.0, 0.0, 0.9)
	add_child(_dock_marker)

	_note_label = Label3D.new()
	_note_label.position = Vector3(0.0, 1.85, -0.35)
	_note_label.pixel_size = 0.004
	_note_label.font_size = 36
	_note_label.modulate = Color(0.98, 0.94, 0.72)
	_note_label.outline_size = 6
	_note_label.text = "(sin trabajo)"
	add_child(_note_label)


func has_tire() -> bool:
	return mounted_tire != null


func get_dock_position() -> Vector3:
	return _dock_marker.global_position


func get_mount_world_position() -> Vector3:
	return _mount.global_position


func mount_tire(tire: TireBody) -> void:
	if mounted_tire != null and mounted_tire != tire:
		var prev: TireBody = mounted_tire
		unmount_tire()
		prev.global_position = to_global(Vector3(1.1, 0.4, 0.2))

	mounted_tire = tire
	_mount_spinner.rotation = Vector3.ZERO
	mounted_tire.set_mounted(true)
	mounted_tire.global_transform = _mount_spinner.global_transform
	_update_note()


func unmount_tire() -> void:
	_clear_bubbles()
	if mounted_tire != null:
		mounted_tire.set_mounted(false)
		mounted_tire = null
	_update_note()


func rotate_mount(delta_input: float) -> void:
	if mounted_tire == null:
		return
	_mount_spinner.rotate_x(delta_input * deg_to_rad(ROTATE_SPEED_DEG))
	mounted_tire.global_transform = _mount_spinner.global_transform


func try_spray(camera: Camera3D, hud: Hud) -> void:
	if mounted_tire == null:
		return

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var origin: Vector3 = camera.global_position
	var end: Vector3 = origin - camera.global_transform.basis.z * 2.5
	var query := PhysicsRayQueryParameters3D.create(origin, end)
	var hit: Dictionary = space_state.intersect_ray(query)
	if hit.is_empty():
		return
	if hit.get("collider") != mounted_tire:
		return

	var hit_pos: Vector3 = hit["position"]
	var hit_normal: Vector3 = hit["normal"]
	_spawn_spray_mist(hit_pos, hit_normal)

	var info: Array = mounted_tire.local_angle_and_surface(hit_pos)
	var angle: float = float(info[0])
	var on_tread: bool = bool(info[1])
	var on_sidewall_pos_x: bool = bool(info[2])

	if not on_tread and not on_sidewall_pos_x:
		return

	if mounted_tire.state.is_spray_hit_leak(angle, on_tread):
		var first_time: bool = not mounted_tire.state.leak_found
		mounted_tire.state.leak_found = true
		_spawn_leak_bubbles()
		if first_time and hud != null:
			hud.show_message("¡Fuga encontrada!")


func apply_repair(method: int, hud: Hud) -> void:
	if mounted_tire == null:
		return
	if mounted_tire.state.repaired:
		if hud != null:
			hud.show_message("Ya está reparado")
		return

	var result: RepairResult = Repair.evaluate(mounted_tire.state, method)
	if method == Repair.Method.NEW_TIRE:
		mounted_tire.set_new_look()
	_clear_bubbles()

	if hud != null:
		hud.show_repair_result(mounted_tire.requested_method, result)


func _update_note() -> void:
	if mounted_tire == null:
		_note_label.text = "(sin trabajo)"
		return
	var req_str: String = CustomerRequest.request_text(mounted_tire.requested_method)
	_note_label.text = "Cliente: \"%s\"" % req_str


func _spawn_spray_mist(world_pos: Vector3, normal: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = 10
	p.lifetime = 0.35
	p.direction = normal
	p.spread = 35.0
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 0.6
	p.gravity = Vector3(0.0, -0.4, 0.0)

	var mesh := SphereMesh.new()
	mesh.radius = 0.012
	mesh.height = 0.024
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.92, 1.0, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	p.mesh = mesh

	get_tree().current_scene.add_child(p)
	p.global_position = world_pos
	p.emitting = true

	var timer := get_tree().create_timer(0.6)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free()
	)


func _spawn_leak_bubbles() -> void:
	if mounted_tire == null:
		return
	_clear_bubbles()

	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 24
	p.lifetime = 1.2
	p.preprocess = 0.1
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 45.0
	p.initial_velocity_min = 0.08
	p.initial_velocity_max = 0.22
	p.gravity = Vector3(0.0, 0.3, 0.0)

	var mesh := SphereMesh.new()
	mesh.radius = 0.014
	mesh.height = 0.028
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.98, 1.0, 0.9)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.75, 0.88, 1.0)
	mat.emission_energy_multiplier = 0.4
	mesh.material = mat
	p.mesh = mesh

	mounted_tire.add_child(p)
	p.global_position = mounted_tire.get_leak_world_pos()
	p.emitting = true
	_bubble_particles = p

	var timer := get_tree().create_timer(3.2)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.queue_free()
		if _bubble_particles == p:
			_bubble_particles = null
	)


func _clear_bubbles() -> void:
	if _bubble_particles != null and is_instance_valid(_bubble_particles):
		_bubble_particles.queue_free()
	_bubble_particles = null
