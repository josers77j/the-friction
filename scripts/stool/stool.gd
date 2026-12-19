class_name Stool
extends RigidBody3D

var _default_layer: int = 1
var _default_mask: int = 1


func _ready() -> void:
	mass = 4.0
	linear_damp = 0.35
	angular_damp = 2.0
	axis_lock_angular_x = true
	axis_lock_angular_z = true

	var phys_mat := PhysicsMaterial.new()
	phys_mat.friction = 0.08
	phys_mat.bounce = 0.3
	physics_material_override = phys_mat

	_default_layer = collision_layer
	_default_mask = collision_mask

	var col := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.24
	shape.height = 0.48
	col.shape = shape
	col.position = Vector3(0.0, 0.24, 0.0)
	add_child(col)

	var seat := MeshInstance3D.new()
	var seat_cyl := CylinderMesh.new()
	seat_cyl.top_radius = 0.20
	seat_cyl.bottom_radius = 0.20
	seat_cyl.height = 0.07
	seat_cyl.radial_segments = 20
	seat.mesh = seat_cyl
	seat.position = Vector3(0.0, 0.45, 0.0)
	var seat_mat := StandardMaterial3D.new()
	seat_mat.albedo_color = Color(0.68, 0.16, 0.14)
	seat_mat.roughness = 0.55
	seat.material_override = seat_mat
	add_child(seat)

	var post := MeshInstance3D.new()
	var post_cyl := CylinderMesh.new()
	post_cyl.top_radius = 0.03
	post_cyl.bottom_radius = 0.035
	post_cyl.height = 0.36
	post.mesh = post_cyl
	post.position = Vector3(0.0, 0.24, 0.0)
	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.25, 0.27, 0.30)
	metal_mat.metallic = 0.6
	metal_mat.roughness = 0.4
	post.material_override = metal_mat
	add_child(post)

	var base := MeshInstance3D.new()
	var base_cyl := CylinderMesh.new()
	base_cyl.top_radius = 0.22
	base_cyl.bottom_radius = 0.24
	base_cyl.height = 0.06
	base_cyl.radial_segments = 12
	base.mesh = base_cyl
	base.position = Vector3(0.0, 0.04, 0.0)
	base.material_override = metal_mat
	add_child(base)


func attach_to_player(pos: Vector3, yaw: float) -> void:
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	collision_layer = 0
	collision_mask = 0
	global_position = pos
	rotation = Vector3(0.0, yaw, 0.0)


func follow_player(pos: Vector3, yaw: float) -> void:
	global_position = pos
	rotation = Vector3(0.0, yaw, 0.0)


func detach_from_player(inherited_vel: Vector3) -> void:
	collision_layer = _default_layer
	collision_mask = _default_mask
	freeze = false
	linear_velocity = Vector3(inherited_vel.x, 0.0, inherited_vel.z)
	angular_velocity = Vector3.ZERO
