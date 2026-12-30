class_name TireInspectStand
extends Node3D

const TIRE_SCENE: PackedScene = preload("res://scenes/props/tire.tscn")
const MAT_TIRE_DEFORM: ShaderMaterial = preload("res://data/materials/mat_tire_deform.tres")
const MIN_ZOOM_DIST: float = 0.50
const MAX_ZOOM_DIST: float = 1.25
const DEFAULT_ZOOM_DIST: float = 1.02

@onready var inspect_camera: Camera3D = $InspectCamera
@onready var _tire_anchor: Node3D = $TireAnchor
@onready var _tire_pivot: Node3D = $TireAnchor/TirePivot
@onready var _tire_model: Node3D = $TireAnchor/TirePivot/TireModel
@onready var _rim_model: Node3D = $TireAnchor/TirePivot/RimModel
@onready var _puncture_spot: Node3D = $TireAnchor/TirePivot/PunctureSpot
@onready var _nail_mesh: MeshInstance3D = $TireAnchor/TirePivot/PunctureSpot/NailMesh
@onready var _hole_mesh: MeshInstance3D = $TireAnchor/TirePivot/PunctureSpot/HoleMesh
@onready var _plug_mesh: MeshInstance3D = $TireAnchor/TirePivot/PunctureSpot/PlugMesh
@onready var _active_tool_rig: Node3D = $TireAnchor/TirePivot/PunctureSpot/ActiveToolRig
@onready var _pliers_anim: Node3D = $TireAnchor/TirePivot/PunctureSpot/ActiveToolRig/PliersAnim
@onready var _pliers_left: Node3D = $TireAnchor/TirePivot/PunctureSpot/ActiveToolRig/PliersAnim/LeftBranch
@onready var _pliers_right: Node3D = $TireAnchor/TirePivot/PunctureSpot/ActiveToolRig/PliersAnim/RightBranch
@onready var _reamer_anim: Node3D = $TireAnchor/TirePivot/PunctureSpot/ActiveToolRig/ReamerAnim
@onready var _plug_tool_anim: Node3D = $TireAnchor/TirePivot/PunctureSpot/ActiveToolRig/PlugToolAnim
@onready var _plug_tool_strip: MeshInstance3D = $TireAnchor/TirePivot/PunctureSpot/ActiveToolRig/PlugToolAnim/Strip
@onready var _psi_gauge_anim: Node3D = $TireAnchor/TirePivot/PunctureSpot/ActiveToolRig/PsiGaugeAnim
@onready var _puncture_hotspot: Area3D = $TireAnchor/TirePivot/PunctureSpot/PunctureHotspot
@onready var _interactable: TireInspectStandInteractable = $StandInteractable
@onready var _burst_particles: CPUParticles3D = $BurstParticles

var tire_state: TireState = null
var zoom_distance: float = DEFAULT_ZOOM_DIST
var tray_pickups: Array[ToolPickup] = []

var _deform_mat: ShaderMaterial = null
var _blown_msg_cooldown: float = 0.0
var _nail_pull_ratio: float = 0.0
var _tremor_offset := Vector3.ZERO


func _ready() -> void:
	_deform_mat = MAT_TIRE_DEFORM.duplicate() as ShaderMaterial
	_apply_deform_material(_tire_model)
	_interactable.stand = self
	_tire_pivot.visible = false
	_puncture_hotspot.monitorable = false
	_update_camera_offset()


func _physics_process(delta: float) -> void:
	if tire_state == null:
		return
	if _blown_msg_cooldown > 0.0:
		_blown_msg_cooldown -= delta
	var next_psi: float = TirePressureSim.evaluate_leak(tire_state, delta)
	if not is_equal_approx(next_psi, tire_state.psi):
		tire_state.psi = next_psi
	_sync_pressure_visuals()


func has_tire() -> bool:
	return tire_state != null


func place_tire_from_player(player: Player) -> bool:
	if tire_state != null or player == null or not player.hands.has_tire():
		return false
	var placed: TireState = player.hands.consume_held_tire()
	if placed == null:
		return false
	tire_state = placed
	_nail_pull_ratio = 0.0
	_tire_pivot.visible = true
	reset_tire_orientation()
	_sync_tire_visuals()
	_sync_pressure_visuals()
	player.hands.play_right_action()
	UiEvents.emit_message_requested("MSG_TIRE_PLACED_ON_STAND", 2.0)
	return true


func take_tire_to_world(player: Player) -> TireBody:
	if tire_state == null:
		return null
	var saved: TireState = tire_state
	tire_state = null
	_tire_pivot.visible = false
	_puncture_hotspot.monitorable = false

	var tire: TireBody = TIRE_SCENE.instantiate() as TireBody
	tire.set_tire_state(saved)
	var parent_world: Node = get_tree().current_scene
	if parent_world == null:
		parent_world = get_parent()
	parent_world.add_child(tire)
	tire.global_position = to_global(Vector3(0.0, 0.72, 0.78))
	tire.linear_velocity = Vector3.ZERO
	if player != null:
		player.hands.play_right_action()
	UiEvents.emit_message_requested("MSG_TIRE_TAKEN_FROM_STAND", 1.8)
	return tire


func enter_inspect_mode(player: Player) -> void:
	if tire_state == null or player == null:
		return
	player.state_machine.transition_to(&"TireInspectState", {"stand": self})


func inflate(delta: float, actor: Node) -> void:
	if tire_state == null:
		return
	var res: Dictionary = TirePressureSim.evaluate_inflate(tire_state, delta)
	if bool(res.get("blocked_blown", false)):
		if _blown_msg_cooldown <= 0.0:
			_blown_msg_cooldown = 1.6
			UiEvents.emit_message_requested("MSG_TIRE_BLOWN_UNUSABLE", 2.0)
		return
	TirePressureSim.apply_inflate(tire_state, res)
	if bool(res.get("burst", false)):
		_explode_on_stand(actor)
		return
	_sync_pressure_visuals()


func deflate(delta: float) -> void:
	if tire_state == null:
		return
	tire_state.psi = TirePressureSim.evaluate_deflate(tire_state, delta)
	_sync_pressure_visuals()


func measure_psi(actor: Node) -> int:
	if tire_state == null:
		return 0
	var shown_psi: int = 0 if tire_state.damage_type == TireState.DamageType.BLOWN_OUT else roundi(tire_state.psi)
	if actor is Player:
		var p: Player = actor as Player
		p.hands.play_right_action()
		p.hands.set_psi_gauge_reading(float(shown_psi))
	if tire_state.damage_type == TireState.DamageType.BLOWN_OUT:
		UiEvents.emit_message_requested("MSG_PSI_READING_BLOWN", 2.2)
	else:
		UiEvents.emit_message_formatted_requested("MSG_PSI_READING", [shown_psi], 2.2)
	return shown_psi


func rotate_tire_trackball(delta_xy: Vector2, cam_basis: Basis) -> void:
	if tire_state == null:
		return
	var cam_up: Vector3 = cam_basis.y.normalized()
	var cam_right: Vector3 = cam_basis.x.normalized()
	var rot_y := Basis(cam_up, delta_xy.x * 0.011)
	var rot_x := Basis(cam_right, delta_xy.y * 0.011)
	_tire_pivot.global_basis = (rot_y * rot_x * _tire_pivot.global_basis).orthonormalized()


func reset_tire_orientation() -> void:
	_tire_pivot.basis = Basis.IDENTITY
	if tire_state != null:
		# Mostrar inicialmente el lado de la banda donde está el daño mirando hacia la cámara (+Z local)
		var a: float = deg_to_rad(tire_state.leak_angle_deg)
		_tire_pivot.rotation = Vector3(-a, 0.0, 0.0)


func set_zoom_distance(dist: float) -> void:
	zoom_distance = clampf(dist, MIN_ZOOM_DIST, MAX_ZOOM_DIST)
	_update_camera_offset()


func get_inspect_camera_target_transform() -> Transform3D:
	var zoom_t: float = clampf((zoom_distance - MIN_ZOOM_DIST) / maxf(0.01, DEFAULT_ZOOM_DIST - MIN_ZOOM_DIST), 0.0, 1.0)
	var cam_x: float = lerpf(-0.16, 0.04, zoom_t)
	var cam_y: float = lerpf(1.02, 1.12, zoom_t)
	var look_local := Vector3(lerpf(-0.16, 0.02, zoom_t), lerpf(0.98, 0.88, zoom_t), 0.0)
	var world_pos: Vector3 = to_global(Vector3(cam_x, cam_y, zoom_distance))
	var look_at_pos: Vector3 = to_global(look_local)
	var xform := Transform3D(Basis.IDENTITY, world_pos)
	return xform.looking_at(look_at_pos, Vector3.UP)


func update_active_tool_visual(
	tool_type: int,
	active: bool,
	progress: float,
	kind: String,
	is_hard: bool
) -> void:
	if _active_tool_rig == null:
		return
	if not active:
		_active_tool_rig.visible = false
		return

	var p: float = clampf(progress, 0.0, 1.0)
	_active_tool_rig.visible = true
	_pliers_anim.visible = tool_type == ToolTypes.Type.PLIERS
	_reamer_anim.visible = tool_type == ToolTypes.Type.REAMER
	_plug_tool_anim.visible = tool_type == ToolTypes.Type.PLUG_TOOL
	_psi_gauge_anim.visible = tool_type == ToolTypes.Type.PSI_GAUGE

	if tool_type == ToolTypes.Type.PLIERS:
		var grip: float = lerpf(0.24, 0.05, minf(1.0, p * 4.0)) if p > 0.0 else 0.24
		_pliers_left.rotation.z = grip
		_pliers_right.rotation.z = -grip
		var base_y: float = 0.036 + p * 0.060 if p > 0.0 else 0.058
		_pliers_anim.position = Vector3(0.0, base_y, 0.0)
		if kind == "pull_plug" and _plug_mesh != null:
			_plug_mesh.position = Vector3(0.0, p * 0.036, 0.0)
	elif tool_type == ToolTypes.Type.REAMER:
		var plunge: float = absf(sin(p * PI * 4.0)) * 0.048 if p > 0.0 else 0.0
		_reamer_anim.position = Vector3(0.0, 0.072 - plunge, 0.0)
		_reamer_anim.rotation.y = sin(p * PI * 4.0) * 0.75 if p > 0.0 else 0.0
	elif tool_type == ToolTypes.Type.PLUG_TOOL:
		var y_pos: float = 0.098
		var jitter := Vector3.ZERO
		if p > 0.0:
			if p <= 0.75:
				var push_t: float = p / 0.75
				y_pos = lerpf(0.098, 0.036, push_t)
				if is_hard:
					var struggle: float = sin(p * PI * 14.0) * 0.008
					y_pos += struggle
					jitter = Vector3(cos(p * 40.0) * 0.004, 0.0, sin(p * 37.0) * 0.004)
			else:
				var pull_t: float = (p - 0.75) / 0.25
				y_pos = lerpf(0.036, 0.105, pull_t)
		_plug_tool_anim.position = Vector3(0.0, y_pos, 0.0) + jitter
		if _plug_tool_strip != null:
			_plug_tool_strip.visible = p < 0.78
	elif tool_type == ToolTypes.Type.PSI_GAUGE:
		_psi_gauge_anim.position = Vector3(0.0, 0.070, 0.0)


func raycast_tray_pickup(cam: Camera3D, screen_pos: Vector2) -> ToolPickup:
	if cam == null or not is_inside_tree():
		return null
	var origin: Vector3 = cam.project_ray_origin(screen_pos)
	var dir: Vector3 = cam.project_ray_normal(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 3.5, 8)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	var col: Object = hit.get("collider")
	if col is Node:
		var parent_node: Node = (col as Node).get_parent()
		if parent_node is ToolPickup:
			var tp: ToolPickup = parent_node as ToolPickup
			if tp.is_visible_in_tree() and tp.global_position.distance_to(global_position) <= 1.6:
				return tp
	return null


func set_nail_pull_offset(ratio: float, tremor: float = 0.0) -> void:
	_nail_pull_ratio = clampf(ratio, 0.0, 1.0)
	if tremor > 0.001:
		_tremor_offset = Vector3(
			randf_range(-tremor, tremor),
			randf_range(-tremor, tremor),
			randf_range(-tremor, tremor)
		)
	else:
		_tremor_offset = Vector3.ZERO
	_tire_pivot.position = _tremor_offset
	if _nail_mesh != null:
		_nail_mesh.position = Vector3(0.0, _nail_pull_ratio * 0.042, 0.0)


func refresh_after_repair() -> void:
	_nail_pull_ratio = 0.0
	_tire_pivot.position = Vector3.ZERO
	_sync_tire_visuals()
	_sync_pressure_visuals()


func get_puncture_highlight_node() -> Node:
	if tire_state == null:
		return null
	match tire_state.puncture_stage:
		TireState.PunctureStage.OBJECT_EMBEDDED:
			return _nail_mesh
		TireState.PunctureStage.HOLE_OPEN, TireState.PunctureStage.HOLE_REAMED:
			return _hole_mesh
		TireState.PunctureStage.PLUGGED_SEALED, TireState.PunctureStage.PLUGGED_SLOW_LEAK:
			return _plug_mesh
		_:
			return null


func raycast_puncture(cam: Camera3D, screen_pos: Vector2) -> bool:
	if tire_state == null or cam == null or not is_inside_tree():
		return false
	if tire_state.puncture_stage == TireState.PunctureStage.NONE:
		return false
	var origin: Vector3 = cam.project_ray_origin(screen_pos)
	var dir: Vector3 = cam.project_ray_normal(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 4.0, 128)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.get("collider") == _puncture_hotspot


func get_highlight_targets() -> Array[Node]:
	var res: Array[Node] = []
	if tire_state != null:
		res.append(_tire_pivot)
	else:
		res.append($Visual)
	return res


func _update_camera_offset() -> void:
	if inspect_camera != null and _tire_anchor != null:
		inspect_camera.global_transform = get_inspect_camera_target_transform()


func _explode_on_stand(actor: Node) -> void:
	tire_state.damage_type = TireState.DamageType.BLOWN_OUT
	tire_state.repaired = false
	tire_state.psi = 0.0
	_sync_tire_visuals()
	_sync_pressure_visuals()
	if _burst_particles != null:
		_burst_particles.restart()
	if actor is Player and (actor as Player).camera_rig != null:
		(actor as Player).camera_rig.impulse_kick(1.4)
	UiEvents.emit_message_requested("MSG_TIRE_EXPLODED", 2.8)


func _sync_tire_visuals() -> void:
	if tire_state == null:
		return
	var ws: float = maxf(0.5, tire_state.wheel_scale)
	_tire_pivot.scale = Vector3.ONE * ws
	_tire_model.visible = tire_state.assembly_state != TireState.AssemblyState.RIM_ONLY
	_rim_model.visible = tire_state.assembly_state != TireState.AssemblyState.TIRE_ONLY

	var a: float = deg_to_rad(tire_state.leak_angle_deg)
	_puncture_spot.position = Vector3(0.0, sin(a) * TireBody.RADIUS, cos(a) * TireBody.RADIUS)
	_puncture_spot.rotation = Vector3(atan2(cos(a), sin(a)), 0.0, 0.0)

	var st: int = tire_state.puncture_stage
	_nail_mesh.visible = st == TireState.PunctureStage.OBJECT_EMBEDDED
	_nail_mesh.position = Vector3(0.0, _nail_pull_ratio * 0.042, 0.0)

	_hole_mesh.visible = st == TireState.PunctureStage.HOLE_OPEN or st == TireState.PunctureStage.HOLE_REAMED
	var h_scale: float = 1.45 if st == TireState.PunctureStage.HOLE_REAMED else 1.0
	_hole_mesh.scale = Vector3(h_scale, 1.0, h_scale)

	_plug_mesh.visible = st == TireState.PunctureStage.PLUGGED_SEALED or st == TireState.PunctureStage.PLUGGED_SLOW_LEAK
	_plug_mesh.position = Vector3.ZERO
	_puncture_hotspot.monitorable = (st != TireState.PunctureStage.NONE)


func _sync_pressure_visuals() -> void:
	if tire_state == null or _deform_mat == null:
		return
	var props: Dictionary = TirePressureSim.compute_physics_props(tire_state)
	var flat: float = TirePressureSim.compute_flatness(tire_state, false, false)
	_deform_mat.set_shader_parameter("flatness", flat)
	_deform_mat.set_shader_parameter("overpressure", float(props["overpressure"]))
	_deform_mat.set_shader_parameter(
		"blown_out",
		1.0 if tire_state.damage_type == TireState.DamageType.BLOWN_OUT else 0.0
	)


func _apply_deform_material(node: Node) -> void:
	if node == null or _deform_mat == null:
		return
	if node is MeshInstance3D:
		(node as MeshInstance3D).set_surface_override_material(0, _deform_mat)
	for child in node.get_children():
		_apply_deform_material(child)
