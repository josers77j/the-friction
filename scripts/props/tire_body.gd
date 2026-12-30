class_name TireBody
extends RigidBody3D

signal exploded()

const RADIUS: float = 0.33
const WIDTH: float = 0.22
const LAYER_FREE: int = 12 # tires (4) | interactables (8)
const MASK_FREE: int = 55 # world (1) | player (2) | tires (4) | vehicles (16) | props (32)
const LAYER_HELD: int = 4 # tires (4)
const MASK_HELD: int = 49 # world (1) | vehicles (16) | props (32) - excluye player (2)
const MAT_TIRE_DEFORM: ShaderMaterial = preload("res://data/materials/mat_tire_deform.tres")

@export var initial_psi: float = 32.0
@export var starts_repaired: bool = true
@export var initial_assembly_state: int = TireState.AssemblyState.FULL_WHEEL
@export var initial_rim_material: int = TireState.RimMaterial.ALLOY
@export var initial_ply_rating: int = 4
@export var initial_wheel_scale: float = 1.0

@onready var _collision_shape: CollisionShape3D = $CollisionShape3D
@onready var _tire_model: Node3D = $TireModel
@onready var _rim_model: Node3D = $RimModel
@onready var _damage_anchor: Node3D = $DamageAnchor
@onready var _nail_mesh: Node3D = $DamageAnchor/NailMesh
@onready var _hole_mesh: Node3D = $DamageAnchor/HoleMesh
@onready var _plug_mesh: Node3D = $DamageAnchor/PlugMesh
@onready var _interactable: TireInteractable = $TireInteractable
@onready var _burst_particles: CPUParticles3D = $BurstParticles

var state: TireState
var current_flatness: float = 0.0

var _is_held: bool = false
var _phys_mat: PhysicsMaterial
var _cyl_shape: CylinderShape3D
var _deform_mat: ShaderMaterial
var _blown_msg_cooldown: float = 0.0


func _ready() -> void:
	if physics_material_override != null:
		_phys_mat = physics_material_override.duplicate() as PhysicsMaterial
		physics_material_override = _phys_mat
	if _collision_shape != null and _collision_shape.shape is CylinderShape3D:
		_cyl_shape = _collision_shape.shape.duplicate() as CylinderShape3D
		_collision_shape.shape = _cyl_shape
	if _interactable != null:
		_interactable.tire_body = self

	_deform_mat = MAT_TIRE_DEFORM.duplicate() as ShaderMaterial
	_apply_deform_material(_tire_model)

	if state == null:
		state = TireState.new()
		state.psi = initial_psi
		state.repaired = starts_repaired
		state.assembly_state = initial_assembly_state
		state.rim_material = initial_rim_material
		state.ply_rating = initial_ply_rating
		state.wheel_scale = initial_wheel_scale
		if not starts_repaired and state.damage_type == TireState.DamageType.NAIL_TREAD:
			state.puncture_stage = TireState.PunctureStage.OBJECT_EMBEDDED

	_sync_damage_visuals()
	_sync_pressure_state()


func _physics_process(delta: float) -> void:
	if state == null:
		return
	if _blown_msg_cooldown > 0.0:
		_blown_msg_cooldown -= delta
	var next_psi: float = TirePressureSim.evaluate_leak(state, delta)
	if not is_equal_approx(next_psi, state.psi):
		state.psi = next_psi
	_sync_pressure_state(delta)
	if not _is_held and global_position.y < 0.45:
		if linear_velocity.length() < 0.06 and angular_velocity.length() < 0.12:
			linear_velocity *= 0.8
			angular_velocity *= 0.8


func set_tire_state(new_state: TireState) -> void:
	state = new_state
	if is_node_ready():
		_sync_damage_visuals()
		_sync_pressure_state()


func get_wheel_scale() -> float:
	if state != null:
		return maxf(0.5, state.wheel_scale)
	return maxf(0.5, initial_wheel_scale)


func get_handling_profile() -> Dictionary:
	return WheelMassSim.compute_handling_profile(state)


func set_held_physics(held: bool) -> void:
	_is_held = held
	if _interactable != null:
		_interactable.enabled = not held
		_interactable.monitorable = not held
	if held:
		collision_layer = LAYER_HELD
		collision_mask = MASK_HELD
		gravity_scale = 0.0
		linear_damp = 10.0
		angular_damp = 4.0
		if _phys_mat != null:
			_phys_mat.bounce = 0.0
	else:
		collision_layer = LAYER_FREE
		collision_mask = MASK_FREE
		gravity_scale = 1.0
		_sync_pressure_state()


func set_magnet_mode(active: bool) -> void:
	if not _is_held:
		return
	collision_mask = 1 if active else MASK_HELD


func inflate(delta: float, actor: Node) -> void:
	if state == null:
		return
	var res: Dictionary = TirePressureSim.evaluate_inflate(state, delta)
	if bool(res.get("blocked_blown", false)):
		if _blown_msg_cooldown <= 0.0:
			_blown_msg_cooldown = 1.6
			UiEvents.emit_message_requested("MSG_TIRE_BLOWN_UNUSABLE", 2.0)
		return
	TirePressureSim.apply_inflate(state, res)
	if bool(res.get("burst", false)):
		explode(actor)
		return
	_sync_pressure_state()


func deflate(delta: float) -> void:
	if state == null:
		return
	state.psi = TirePressureSim.evaluate_deflate(state, delta)
	_sync_pressure_state()


func measure_psi(actor: Node) -> int:
	if state == null:
		return 0
	var shown_psi: int = 0 if state.damage_type == TireState.DamageType.BLOWN_OUT else roundi(state.psi)
	if actor is Player:
		var player: Player = actor as Player
		player.hands.play_right_action()
		player.hands.set_psi_gauge_reading(float(shown_psi))
	if state.damage_type == TireState.DamageType.BLOWN_OUT:
		UiEvents.emit_message_requested("MSG_PSI_READING_BLOWN", 2.2)
	else:
		UiEvents.emit_message_formatted_requested("MSG_PSI_READING", [shown_psi], 2.2)
	return shown_psi


func explode(actor: Node) -> void:
	if state != null:
		state.damage_type = TireState.DamageType.BLOWN_OUT
		state.repaired = false
		state.psi = 0.0
	_sync_damage_visuals()
	_sync_pressure_state()

	if _burst_particles != null:
		_burst_particles.restart()
	if not _is_held:
		var kick_vec := Vector3(randf_range(-1.4, 1.4), 3.1, randf_range(-1.4, 1.4))
		apply_central_impulse(kick_vec * mass)
		apply_torque_impulse(Vector3(randf_range(-4.0, 4.0), randf_range(-3.0, 3.0), randf_range(-4.0, 4.0)))

	if actor is Player:
		(actor as Player).camera_rig.impulse_kick(1.5)
	UiEvents.emit_message_requested("MSG_TIRE_EXPLODED", 2.8)
	exploded.emit()


func _sync_pressure_state(delta: float = 0.0) -> void:
	if state == null:
		return
	var props: Dictionary = TirePressureSim.compute_physics_props(state)
	var on_ground: bool = not _is_held and global_position.y < 0.65
	current_flatness = TirePressureSim.compute_flatness(state, on_ground, false)

	var ws: float = get_wheel_scale()
	var target_mass: float = WheelMassSim.compute_mass_kg(state)
	if absf(mass - target_mass) > 0.05:
		mass = target_mass
	if _tire_model != null:
		_tire_model.visible = state.assembly_state != TireState.AssemblyState.RIM_ONLY
		_tire_model.scale = Vector3.ONE * ws
	if _rim_model != null:
		_rim_model.visible = state.assembly_state != TireState.AssemblyState.TIRE_ONLY
		_rim_model.scale = Vector3.ONE * ws
	if _damage_anchor != null:
		_damage_anchor.scale = Vector3.ONE * ws

	if _phys_mat != null:
		_phys_mat.bounce = 0.0 if _is_held else float(props["bounce"])
	if not _is_held:
		linear_damp = float(props["linear_damp"])
		angular_damp = float(props["angular_damp"])
	if _cyl_shape != null:
		_cyl_shape.height = WIDTH * ws
		var target_r: float = float(props["collision_radius"])
		if absf(_cyl_shape.radius - target_r) > 0.012:
			if delta > 0.0:
				_cyl_shape.radius = move_toward(_cyl_shape.radius, target_r, 0.35 * delta)
			else:
				_cyl_shape.radius = target_r

	if _deform_mat != null:
		_deform_mat.set_shader_parameter("flatness", current_flatness)
		_deform_mat.set_shader_parameter("overpressure", float(props["overpressure"]))
		_deform_mat.set_shader_parameter(
			"blown_out",
			1.0 if state.damage_type == TireState.DamageType.BLOWN_OUT else 0.0
		)


func _apply_deform_material(node: Node) -> void:
	if node == null or _deform_mat == null:
		return
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		mi.set_surface_override_material(0, _deform_mat)
	for child in node.get_children():
		_apply_deform_material(child)


func _sync_damage_visuals() -> void:
	if state == null:
		return
	var a: float = deg_to_rad(state.leak_angle_deg)
	var spot_pos := Vector3(0.0, sin(a) * RADIUS, cos(a) * RADIUS)
	var spot_rot_x: float = atan2(cos(a), sin(a))
	var st: int = state.puncture_stage

	if _nail_mesh != null:
		var show_nail: bool = (st == TireState.PunctureStage.OBJECT_EMBEDDED) or (st == TireState.PunctureStage.NONE and state.damage_type == TireState.DamageType.NAIL_TREAD and not state.repaired)
		_nail_mesh.visible = show_nail
		if show_nail:
			_nail_mesh.position = spot_pos
			_nail_mesh.rotation.x = spot_rot_x

	if _hole_mesh != null:
		var show_hole: bool = st == TireState.PunctureStage.HOLE_OPEN or st == TireState.PunctureStage.HOLE_REAMED
		_hole_mesh.visible = show_hole
		if show_hole:
			_hole_mesh.position = spot_pos
			_hole_mesh.rotation.x = spot_rot_x
			var h_scale: float = 1.35 if st == TireState.PunctureStage.HOLE_REAMED else 1.0
			_hole_mesh.scale = Vector3(h_scale, 1.0, h_scale)

	if _plug_mesh != null:
		var show_plug: bool = st == TireState.PunctureStage.PLUGGED_SEALED or st == TireState.PunctureStage.PLUGGED_SLOW_LEAK
		_plug_mesh.visible = show_plug
		if show_plug:
			_plug_mesh.position = spot_pos
			_plug_mesh.rotation.x = spot_rot_x
