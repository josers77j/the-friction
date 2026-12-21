class_name MountedWheel
extends Node3D

signal wobble_requested(strength: float)
signal wheel_detached(tire: TireBody)

const TIRE_SCENE: PackedScene = preload("res://scenes/props/tire.tscn")
const LUG_NUT_SCENE: PackedScene = preload("res://scenes/props/lug_nut.tscn")
const MAT_RUST_OILED: Material = preload("res://data/materials/mat_rust_oiled.tres")

@export var balance: WheelRemovalBalance
@export var initial_seized_resistance: float = 100.0

@onready var _visual_root: Node3D = $WheelVisual
@onready var _hub_rust_mesh: MeshInstance3D = $HubRustMesh
@onready var _interactable: MountedWheelInteractable = $Interactable
@onready var _lug_nodes: Array[Node3D] = [
	$WheelVisual/Lug0,
	$WheelVisual/Lug1,
	$WheelVisual/Lug2,
	$WheelVisual/Lug3,
	$WheelVisual/Lug4,
]

var hub_state: WheelHubState = WheelHubState.new()
var tire_state: TireState = TireState.new()
var is_car_raised: bool = false


func _ready() -> void:
	if balance == null:
		balance = WheelRemovalBalance.new()
	hub_state.lug_nuts_remaining = balance.initial_lug_nuts
	hub_state.seized_resistance = initial_seized_resistance
	tire_state.damage_type = TireState.DamageType.NAIL_TREAD
	tire_state.leak_angle_deg = 40.0
	tire_state.leak_size_mm = 4.0

	_interactable.interacted.connect(_on_interacted)
	_sync_lugs()


func set_car_raised(raised: bool) -> void:
	is_car_raised = raised
	if raised and not hub_state.detached and hub_state.lug_nuts_remaining == 0 and hub_state.seized_resistance <= 0.0:
		hub_state.detached = true
		_spawn_detached_tire()


func _on_interacted(actor: Node) -> void:
	if hub_state.detached:
		return

	var tool_type: int = ToolTypes.Type.NONE
	if actor is Player:
		var p: Player = actor as Player
		tool_type = p.hands.equipped_tool
		p.hands.play_right_action()

	var action: int = _map_tool_to_action(tool_type)
	var prev_lugs: int = hub_state.lug_nuts_remaining
	var res: WheelHubStepResult = WheelHubSim.evaluate(hub_state, action, is_car_raised, balance)
	WheelHubSim.apply(hub_state, res)

	if hub_state.lug_nuts_remaining < prev_lugs:
		_sync_lugs()
		_spawn_dropped_lug_nut(hub_state.lug_nuts_remaining)

	if hub_state.lubricated and _hub_rust_mesh != null:
		_hub_rust_mesh.set_surface_override_material(0, MAT_RUST_OILED)

	if action == WheelHubSim.ActionKind.KICK or action == WheelHubSim.ActionKind.HAMMER:
		var wobble: float = 1.0 if action == WheelHubSim.ActionKind.KICK else 0.65
		wobble_requested.emit(wobble)
		if actor is Player:
			(actor as Player).play_camera_shake(0.045 * wobble, 0.16)

	if not res.note_key.is_empty():
		UiEvents.emit_message_requested(res.note_key, 2.2)

	if hub_state.detached:
		_spawn_detached_tire()


func _map_tool_to_action(tool_type: int) -> int:
	match tool_type:
		ToolTypes.Type.LUG_WRENCH:
			return WheelHubSim.ActionKind.REMOVE_LUG
		ToolTypes.Type.OIL_CAN:
			return WheelHubSim.ActionKind.APPLY_OIL
		ToolTypes.Type.HAMMER:
			return WheelHubSim.ActionKind.HAMMER
		_:
			return WheelHubSim.ActionKind.KICK


func _sync_lugs() -> void:
	for i in range(_lug_nodes.size()):
		if _lug_nodes[i] != null:
			_lug_nodes[i].visible = i < hub_state.lug_nuts_remaining


func _spawn_dropped_lug_nut(index: int) -> void:
	var nut: LugNutBody = LUG_NUT_SCENE.instantiate() as LugNutBody
	var parent_world: Node = get_tree().current_scene
	if parent_world == null:
		parent_world = get_parent()
	parent_world.add_child(nut)

	var spawn_pos: Vector3 = global_position - global_transform.basis.x * 0.22
	if index >= 0 and index < _lug_nodes.size() and _lug_nodes[index] != null:
		spawn_pos = _lug_nodes[index].global_position - global_transform.basis.x * 0.12
	nut.global_position = spawn_pos
	nut.linear_velocity = (-global_transform.basis.x * 0.9) + Vector3(randf_range(-0.35, 0.35), 0.4, randf_range(-0.35, 0.35))


func _spawn_detached_tire() -> void:
	_visual_root.visible = false
	_interactable.enabled = false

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
