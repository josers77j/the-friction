class_name TireBody
extends RigidBody3D

const RADIUS: float = 0.33
const WIDTH: float = 0.22

var state: TireState
var requested_method: int = Repair.Method.PATCH
var mounted: bool = false

var _rubber_mesh: MeshInstance3D
var _nail_mesh: MeshInstance3D
var _default_layer: int = 1
var _default_mask: int = 1


func _ready() -> void:
	if state == null:
		state = TireState.new()

	mass = 9.0
	angular_damp = 0.15
	linear_damp = 0.05

	var phys_mat := PhysicsMaterial.new()
	phys_mat.friction = 0.9
	phys_mat.bounce = 0.1
	physics_material_override = phys_mat

	_default_layer = collision_layer
	_default_mask = collision_mask

	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = RADIUS
	shape.height = WIDTH
	col.shape = shape
	col.rotation.z = PI * 0.5
	add_child(col)

	_rubber_mesh = MeshInstance3D.new()
	var rubber_cyl := CylinderMesh.new()
	rubber_cyl.top_radius = RADIUS
	rubber_cyl.bottom_radius = RADIUS
	rubber_cyl.height = WIDTH
	rubber_cyl.radial_segments = 24
	_rubber_mesh.mesh = rubber_cyl
	_rubber_mesh.rotation.z = PI * 0.5
	var rubber_mat := StandardMaterial3D.new()
	rubber_mat.albedo_color = Color(0.12, 0.12, 0.13)
	rubber_mat.roughness = 0.85
	_rubber_mesh.material_override = rubber_mat
	add_child(_rubber_mesh)

	var rim_mesh := MeshInstance3D.new()
	var rim_cyl := CylinderMesh.new()
	rim_cyl.top_radius = 0.20
	rim_cyl.bottom_radius = 0.20
	rim_cyl.height = 0.23
	rim_cyl.radial_segments = 16
	rim_mesh.mesh = rim_cyl
	rim_mesh.rotation.z = PI * 0.5
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.62, 0.64, 0.68)
	rim_mat.metallic = 0.5
	rim_mat.roughness = 0.4
	rim_mesh.material_override = rim_mat
	add_child(rim_mesh)

	if state.damage_type == TireState.DamageType.NAIL_TREAD and not state.repaired:
		_build_nail()


func _build_nail() -> void:
	_nail_mesh = MeshInstance3D.new()
	var nail_cyl := CylinderMesh.new()
	nail_cyl.top_radius = 0.008
	nail_cyl.bottom_radius = 0.005
	nail_cyl.height = 0.05
	nail_cyl.radial_segments = 8
	_nail_mesh.mesh = nail_cyl

	var nail_mat := StandardMaterial3D.new()
	nail_mat.albedo_color = Color(0.82, 0.84, 0.88)
	nail_mat.metallic = 0.8
	nail_mat.roughness = 0.25
	_nail_mesh.material_override = nail_mat

	var a: float = deg_to_rad(state.leak_angle_deg)
	_nail_mesh.position = Vector3(0.0, sin(a) * RADIUS, cos(a) * RADIUS)
	_nail_mesh.rotation.x = atan2(cos(a), sin(a))
	add_child(_nail_mesh)


func set_held(held: bool) -> void:
	if held:
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
		collision_layer = 0
		collision_mask = 0
	else:
		collision_layer = _default_layer
		collision_mask = _default_mask
		freeze = false


func set_mounted(is_mounted: bool) -> void:
	mounted = is_mounted
	if is_mounted:
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
		collision_layer = _default_layer
		collision_mask = _default_mask
	else:
		collision_layer = _default_layer
		collision_mask = _default_mask
		freeze = false


func local_angle_and_surface(world_pos: Vector3) -> Array:
	var local: Vector3 = to_local(world_pos)
	var angle: float = fposmod(rad_to_deg(atan2(local.y, local.z)), 360.0)
	var radial: float = Vector2(local.y, local.z).length()
	var on_tread: bool = absf(local.x) < (WIDTH * 0.5 * 0.95) and radial > 0.28
	var on_sidewall_pos_x: bool = local.x >= 0.077 and radial >= 0.15 and radial <= 0.34
	return [angle, on_tread, on_sidewall_pos_x]


func get_leak_world_pos() -> Vector3:
	var a: float = deg_to_rad(state.leak_angle_deg)
	if state.is_on_sidewall():
		return to_global(Vector3(WIDTH * 0.5 + 0.005, sin(a) * 0.26, cos(a) * 0.26))
	return to_global(Vector3(0.0, sin(a) * (RADIUS + 0.005), cos(a) * (RADIUS + 0.005)))


func set_new_look() -> void:
	if _rubber_mesh != null:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.05, 0.05, 0.06)
		mat.roughness = 0.32
		_rubber_mesh.material_override = mat
	if _nail_mesh != null:
		_nail_mesh.visible = false
