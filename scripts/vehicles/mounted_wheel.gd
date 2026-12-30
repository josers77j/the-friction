class_name MountedWheel
extends Node3D

signal wobble_requested(strength: float)
signal wheel_detached(tire: TireBody)
signal flatness_changed(flatness: float)

const TIRE_SCENE: PackedScene = preload("res://scenes/props/tire.tscn")
const LUG_NUT_SCENE: PackedScene = preload("res://scenes/props/lug_nut.tscn")
const MAT_RUST_OILED: Material = preload("res://data/materials/mat_rust_oiled.tres")
const MAT_TIRE_DEFORM: ShaderMaterial = preload("res://data/materials/mat_tire_deform.tres")
const MAT_PREVIEW_GOOD: Material = preload("res://data/materials/mat_preview_good.tres")
const MAT_PREVIEW_FREE: Material = preload("res://data/materials/mat_preview_free.tres")

@export var balance: WheelRemovalBalance
@export var initial_seized_resistance: float = 100.0
@export var initial_psi: float = 4.0
@export var initial_wheel_scale: float = 1.0

@onready var _visual_root: Node3D = $WheelVisual
@onready var _tire_model: Node3D = $WheelVisual/TireModel
@onready var _hub_rust_mesh: MeshInstance3D = $HubRustMesh
@onready var _hub_studs: Node3D = $HubStuds
@onready var _align_ring: MeshInstance3D = $AlignRing
@onready var _interactable: MountedWheelInteractable = $Interactable
@onready var _burst_particles: CPUParticles3D = $BurstParticles
@onready var _lug_nodes: Array[Node3D] = [
	$WheelVisual/Lug0,
	$WheelVisual/Lug1,
	$WheelVisual/Lug2,
	$WheelVisual/Lug3,
	$WheelVisual/Lug4,
]
@onready var _stud_nodes: Array[Node3D] = [
	$HubStuds/Stud0,
	$HubStuds/Stud1,
	$HubStuds/Stud2,
	$HubStuds/Stud3,
	$HubStuds/Stud4,
]
@onready var _lug_slots: Array[LugSlotInteractable] = [
	$LugSlot0,
	$LugSlot1,
	$LugSlot2,
	$LugSlot3,
	$LugSlot4,
]
@onready var _lug_guide_nodes: Array[MeshInstance3D] = [
	$WheelVisual/LugSlotGuide0,
	$WheelVisual/LugSlotGuide1,
	$WheelVisual/LugSlotGuide2,
	$WheelVisual/LugSlotGuide3,
	$WheelVisual/LugSlotGuide4,
]

var hub_state: WheelHubState = WheelHubState.new()
var tire_state: TireState = TireState.new()
var is_car_raised: bool = false
var ground_load: float = 1.0
var current_flatness: float = 0.0

var _deform_mat: ShaderMaterial
var _last_emitted_flatness: float = -1.0
var _blown_msg_cooldown: float = 0.0
var _base_lug_slot_positions: Array[Vector3] = []
var _interactable_cyl: CylinderShape3D = null


func _ready() -> void:
	add_to_group("wheel_hubs")
	if balance == null:
		balance = WheelRemovalBalance.new()
	hub_state.lug_nuts_remaining = balance.initial_lug_nuts
	hub_state.lug_nuts_tightened = balance.initial_lug_nuts
	hub_state.seized_resistance = initial_seized_resistance
	tire_state.damage_type = TireState.DamageType.NAIL_TREAD
	tire_state.leak_angle_deg = 40.0
	tire_state.leak_size_mm = 4.0
	tire_state.psi = initial_psi
	tire_state.repaired = false
	tire_state.wheel_scale = initial_wheel_scale
	tire_state.puncture_stage = TireState.PunctureStage.OBJECT_EMBEDDED

	_deform_mat = MAT_TIRE_DEFORM.duplicate() as ShaderMaterial
	_apply_deform_material(_tire_model)

	_base_lug_slot_positions.clear()
	for slot in _lug_slots:
		if slot != null:
			_base_lug_slot_positions.append(slot.position)
	var int_col: CollisionShape3D = _interactable.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if int_col != null and int_col.shape is CylinderShape3D:
		_interactable_cyl = (int_col.shape as CylinderShape3D).duplicate() as CylinderShape3D
		int_col.shape = _interactable_cyl

	_interactable.mounted_wheel = self
	for slot in _lug_slots:
		if slot != null:
			slot.mounted_wheel = self
			slot.wheel_interactable = _interactable
	_interactable.interacted.connect(_on_interacted)
	_interactable.wheel_action_triggered.connect(_on_interacted)
	_interactable.air_inflate_held.connect(_on_air_inflate_held)
	_interactable.air_deflate_held.connect(_on_air_deflate_held)
	_interactable.psi_measure_triggered.connect(_on_psi_measure_triggered)
	_apply_wheel_scale()
	_sync_lugs()
	_sync_pressure_visuals()


func _physics_process(delta: float) -> void:
	if hub_state.detached:
		return
	if _blown_msg_cooldown > 0.0:
		_blown_msg_cooldown -= delta
	var next_psi: float = TirePressureSim.evaluate_leak(tire_state, delta)
	if not is_equal_approx(next_psi, tire_state.psi):
		tire_state.psi = next_psi
	_sync_pressure_visuals()


func set_lift_progress(progress: float) -> void:
	ground_load = clampf(1.0 - progress / 0.45, 0.0, 1.0)
	set_car_raised(progress >= 0.70)


func set_car_raised(raised: bool) -> void:
	is_car_raised = raised
	if raised:
		ground_load = 0.0
	_sync_pressure_visuals()
	if raised and not hub_state.detached and hub_state.lug_nuts_remaining == 0 and hub_state.seized_resistance <= 0.0:
		hub_state.detached = true
		_spawn_detached_tire()
	elif not raised and not hub_state.detached and hub_state.lug_nuts_remaining == 0:
		hub_state.detached = true
		_spawn_detached_tire()
		UiEvents.emit_message_requested("MSG_WHEEL_UNSECURED_FELL", 2.6)


func get_mount_align_status(player: Player) -> int:
	if player == null or not player.hands.has_tire():
		return WheelHubSim.MountAlignStatus.WRONG_FACE_SIDEWAYS
	var tire_axle: Vector3 = player.hands.get_held_tire_desired_axle(player.global_transform.basis)
	return WheelHubSim.evaluate_mount_alignment(tire_axle, global_transform.basis.x, player.hands.held_tire_roll_angle)


func get_magnet_hover_global_pos() -> Vector3:
	return to_global(WheelHubSim.MAGNET_HOVER_OFFSET * maxf(0.5, tire_state.wheel_scale))


func set_magnet_feedback(align_status: int, active: bool) -> void:
	if _align_ring == null:
		return
	if not active or not hub_state.detached or not is_car_raised:
		_align_ring.visible = false
		return
	_align_ring.visible = true
	var ready: bool = align_status == WheelHubSim.MountAlignStatus.READY
	_align_ring.set_surface_override_material(0, MAT_PREVIEW_GOOD if ready else MAT_PREVIEW_FREE)


func update_align_ring(actor: Node, show_ring: bool) -> void:
	if _align_ring == null:
		return
	if not show_ring or not hub_state.detached or not (actor is Player):
		_align_ring.visible = false
		return
	var p: Player = actor as Player
	if not p.hands.has_tire():
		_align_ring.visible = false
		return
	_align_ring.visible = true
	var aligned: bool = get_mount_align_status(p) == WheelHubSim.MountAlignStatus.READY
	_align_ring.set_surface_override_material(0, MAT_PREVIEW_GOOD if aligned else MAT_PREVIEW_FREE)


func try_mount_wheel(player: Player) -> bool:
	if not hub_state.detached or player == null or not player.hands.has_tire():
		return false
	var align_status: int = get_mount_align_status(player)
	match align_status:
		WheelHubSim.MountAlignStatus.WRONG_FACE_SIDEWAYS:
			UiEvents.emit_message_requested("MSG_WHEEL_FACE_SIDEWAYS", 2.2)
			return false
		WheelHubSim.MountAlignStatus.WRONG_FACE_BACKWARDS:
			UiEvents.emit_message_requested("MSG_WHEEL_FACE_BACKWARDS", 2.4)
			return false
		WheelHubSim.MountAlignStatus.HOLES_MISALIGNED:
			UiEvents.emit_message_requested("MSG_WHEEL_NOT_ALIGNED", 2.0)
			return false
	var mounted_state: TireState = player.hands.consume_held_tire()
	if mounted_state == null:
		return false
	tire_state = mounted_state
	hub_state.detached = false
	for i in range(hub_state.lug_states.size()):
		hub_state.lug_states[i] = WheelHubState.LugState.MISSING
	hub_state.sync_counts_from_slots()
	hub_state.seized_resistance = 0.0
	hub_state.lubricated = false
	_visual_root.visible = true
	if _align_ring != null:
		_align_ring.visible = false
	_apply_wheel_scale()
	_sync_lugs()
	_sync_pressure_visuals()
	player.hands.play_right_action()
	if player.camera_rig != null:
		player.camera_rig.impulse_hammer(0.5)
	UiEvents.emit_message_requested("MSG_WHEEL_MOUNTED", 2.6)
	return true


func _on_air_inflate_held(actor: Node, delta: float) -> void:
	if hub_state.detached:
		return
	var res: Dictionary = TirePressureSim.evaluate_inflate(tire_state, delta)
	if bool(res.get("blocked_blown", false)):
		if _blown_msg_cooldown <= 0.0:
			_blown_msg_cooldown = 1.6
			UiEvents.emit_message_requested("MSG_TIRE_BLOWN_UNUSABLE", 2.0)
		return
	TirePressureSim.apply_inflate(tire_state, res)
	if bool(res.get("burst", false)):
		_explode_mounted(actor)
		return
	_sync_pressure_visuals()


func _on_air_deflate_held(_actor: Node, delta: float) -> void:
	if hub_state.detached:
		return
	tire_state.psi = TirePressureSim.evaluate_deflate(tire_state, delta)
	_sync_pressure_visuals()


func _on_psi_measure_triggered(actor: Node) -> void:
	if hub_state.detached:
		return
	var shown_psi: int = 0 if tire_state.damage_type == TireState.DamageType.BLOWN_OUT else roundi(tire_state.psi)
	if actor is Player:
		var player: Player = actor as Player
		player.hands.play_right_action()
		player.hands.set_psi_gauge_reading(float(shown_psi))
	if tire_state.damage_type == TireState.DamageType.BLOWN_OUT:
		UiEvents.emit_message_requested("MSG_PSI_READING_BLOWN", 2.2)
	else:
		UiEvents.emit_message_formatted_requested("MSG_PSI_READING", [shown_psi], 2.2)


func _explode_mounted(actor: Node) -> void:
	tire_state.damage_type = TireState.DamageType.BLOWN_OUT
	tire_state.repaired = false
	tire_state.psi = 0.0
	_sync_pressure_visuals()
	if _burst_particles != null:
		_burst_particles.restart()
	wobble_requested.emit(1.6)
	if actor is Player:
		(actor as Player).camera_rig.impulse_kick(1.5)
	UiEvents.emit_message_requested("MSG_TIRE_EXPLODED", 2.8)


func _on_interacted(actor: Node) -> void:
	if hub_state.detached:
		if actor is Player:
			try_mount_wheel(actor as Player)
		return

	var tool_type: int = ToolTypes.Type.NONE
	if actor is Player:
		var p: Player = actor as Player
		tool_type = p.hands.equipped_tool
		if tool_type == ToolTypes.Type.LUG_NUTS or tool_type == ToolTypes.Type.LUG_WRENCH:
			return
		p.hands.play_right_action()

	var action: int = _map_tool_to_action(tool_type)
	var prev_lugs: int = hub_state.lug_nuts_remaining
	var prev_tight: int = hub_state.lug_nuts_tightened
	var res: WheelHubStepResult = WheelHubSim.evaluate(hub_state, action, is_car_raised, balance)
	WheelHubSim.apply(hub_state, res)

	if res.consumed_lug_nut and actor is Player:
		(actor as Player).hands.consume_lug_nut()

	if hub_state.lug_nuts_remaining < prev_lugs:
		if actor is Player:
			(actor as Player).hands.add_lug_nut(1, true)

	if hub_state.lug_nuts_remaining != prev_lugs or hub_state.lug_nuts_tightened != prev_tight:
		_sync_lugs()

	if hub_state.lubricated and _hub_rust_mesh != null:
		_hub_rust_mesh.set_surface_override_material(0, MAT_RUST_OILED)

	if action == WheelHubSim.ActionKind.KICK or action == WheelHubSim.ActionKind.HAMMER:
		var wobble: float = 1.0 if action == WheelHubSim.ActionKind.KICK else 0.65
		wobble_requested.emit(wobble)
		if actor is Player:
			var rig: CameraRig = (actor as Player).camera_rig
			if action == WheelHubSim.ActionKind.KICK:
				rig.impulse_kick(1.0)
			else:
				rig.impulse_hammer(1.0)

	if not res.note_key.is_empty():
		UiEvents.emit_message_requested(res.note_key, 2.2)

	if hub_state.detached:
		_spawn_detached_tire()


func _map_tool_to_action(tool_type: int) -> int:
	match tool_type:
		ToolTypes.Type.LUG_NUTS:
			return WheelHubSim.ActionKind.PLACE_LUG_HAND
		ToolTypes.Type.LUG_WRENCH:
			if hub_state.lug_nuts_tightened < hub_state.lug_nuts_remaining:
				return WheelHubSim.ActionKind.TIGHTEN_LUG
			return WheelHubSim.ActionKind.REMOVE_LUG
		ToolTypes.Type.OIL_CAN:
			return WheelHubSim.ActionKind.APPLY_OIL
		ToolTypes.Type.HAMMER:
			return WheelHubSim.ActionKind.HAMMER
		_:
			return WheelHubSim.ActionKind.KICK


func _sync_pressure_visuals() -> void:
	var on_ground: bool = ground_load > 0.01
	current_flatness = TirePressureSim.compute_flatness(tire_state, on_ground, on_ground, ground_load)
	var props: Dictionary = TirePressureSim.compute_physics_props(tire_state)
	if _deform_mat != null:
		_deform_mat.set_shader_parameter("flatness", current_flatness)
		_deform_mat.set_shader_parameter("overpressure", float(props["overpressure"]))
		_deform_mat.set_shader_parameter(
			"blown_out",
			1.0 if tire_state.damage_type == TireState.DamageType.BLOWN_OUT else 0.0
		)
	if absf(current_flatness - _last_emitted_flatness) > 0.005:
		_last_emitted_flatness = current_flatness
		flatness_changed.emit(current_flatness)


func _apply_deform_material(node: Node) -> void:
	if node == null or _deform_mat == null:
		return
	if node is MeshInstance3D:
		(node as MeshInstance3D).set_surface_override_material(0, _deform_mat)
	for child in node.get_children():
		_apply_deform_material(child)


func get_wheel_highlight_targets() -> Array[Node]:
	var res: Array[Node] = []
	if hub_state.detached:
		if _hub_studs != null:
			res.append(_hub_studs)
		return res
	if _visual_root != null:
		res.append(_visual_root)
	return res


func get_lug_highlight_node(slot_index: int) -> Node:
	if slot_index < 0 or slot_index >= hub_state.lug_states.size():
		return null
	if hub_state.lug_states[slot_index] != WheelHubState.LugState.MISSING:
		return _lug_nodes[slot_index]
	return null


func set_lug_slot_guide_active(slot_index: int, active: bool) -> void:
	for i in range(_lug_guide_nodes.size()):
		if _lug_guide_nodes[i] != null:
			_lug_guide_nodes[i].visible = false
	if not active or hub_state.detached:
		return
	if slot_index < 0 or slot_index >= hub_state.lug_states.size() or slot_index >= _lug_guide_nodes.size():
		return
	if hub_state.lug_states[slot_index] == WheelHubState.LugState.MISSING and _lug_guide_nodes[slot_index] != null:
		_lug_guide_nodes[slot_index].visible = true


func interact_lug_slot(actor: Node, slot_index: int) -> void:
	if hub_state.detached or slot_index < 0 or slot_index >= hub_state.lug_states.size():
		return
	var tool_type: int = ToolTypes.Type.NONE
	if actor is Player:
		var p: Player = actor as Player
		tool_type = p.hands.equipped_tool
		if tool_type == ToolTypes.Type.LUG_NUTS and p.hands.belt_inventory.lug_nuts <= 0:
			UiEvents.emit_message_requested("MSG_NO_LUG_NUTS_LEFT", 2.0)
			return
		p.hands.play_right_action()

	var action: int = WheelHubSim.ActionKind.REMOVE_LUG
	if tool_type == ToolTypes.Type.LUG_NUTS:
		action = WheelHubSim.ActionKind.PLACE_LUG_HAND
	elif hub_state.lug_states[slot_index] == WheelHubState.LugState.LOOSE:
		action = WheelHubSim.ActionKind.TIGHTEN_LUG

	var prev_lugs: int = hub_state.lug_nuts_remaining
	var res: WheelHubStepResult = WheelHubSim.evaluate_slot(hub_state, slot_index, action, is_car_raised, balance)
	WheelHubSim.apply_slot(hub_state, slot_index, action, res)

	if res.consumed_lug_nut and actor is Player:
		(actor as Player).hands.consume_lug_nut()
	if hub_state.lug_nuts_remaining < prev_lugs and actor is Player:
		(actor as Player).hands.add_lug_nut(1, true)

	_sync_lugs()
	if not res.note_key.is_empty():
		UiEvents.emit_message_requested(res.note_key, 2.2)
	if hub_state.detached:
		_spawn_detached_tire()


func _apply_wheel_scale() -> void:
	var ws: float = maxf(0.5, tire_state.wheel_scale)
	var sv := Vector3.ONE * ws
	if _visual_root != null:
		_visual_root.scale = sv
	if _hub_rust_mesh != null:
		_hub_rust_mesh.scale = sv
	if _hub_studs != null:
		_hub_studs.scale = sv
	if _align_ring != null:
		_align_ring.scale = sv
	for i in range(mini(_lug_slots.size(), _base_lug_slot_positions.size())):
		if _lug_slots[i] != null:
			_lug_slots[i].position = _base_lug_slot_positions[i] * ws
	if _interactable_cyl != null:
		_interactable_cyl.radius = 0.38 * ws
		_interactable_cyl.height = 0.20 * ws


func _sync_lugs() -> void:
	for i in range(_lug_nodes.size()):
		if _lug_nodes[i] != null and i < hub_state.lug_states.size():
			var st: int = hub_state.lug_states[i]
			_lug_nodes[i].visible = st != WheelHubState.LugState.MISSING
			_lug_nodes[i].position.x = -0.082 if st == WheelHubState.LugState.TIGHT else -0.106
		if i < _lug_slots.size() and _lug_slots[i] != null:
			_lug_slots[i].monitorable = not hub_state.detached
			_lug_slots[i].enabled = not hub_state.detached
		if i < _lug_guide_nodes.size() and _lug_guide_nodes[i] != null:
			if hub_state.detached or (i < hub_state.lug_states.size() and hub_state.lug_states[i] != WheelHubState.LugState.MISSING):
				_lug_guide_nodes[i].visible = false


func _spawn_detached_tire() -> void:
	_visual_root.visible = false
	if _align_ring != null:
		_align_ring.visible = false
	_sync_lugs()
	flatness_changed.emit(0.0)

	var tire: TireBody = TIRE_SCENE.instantiate() as TireBody
	tire.set_tire_state(tire_state)
	var parent_world: Node = get_tree().current_scene
	if parent_world == null:
		parent_world = get_parent()
	parent_world.add_child(tire)

	tire.global_transform = global_transform
	tire.global_position -= global_transform.basis.x * 0.18
	tire.linear_velocity = (-global_transform.basis.x * 1.4) + Vector3(0.0, 0.35, 0.0)
	wheel_detached.emit(tire)
