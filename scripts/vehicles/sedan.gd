class_name Sedan
extends Node3D

const RIGHT_PIVOT_LOCAL := Vector3(0.946, 0.0, 0.0)
const MAX_TILT_DEG: float = 8.0
const RAISED_THRESHOLD: float = 0.70
const MAT_PREVIEW_GOOD: Material = preload("res://data/materials/mat_preview_good.tres")
const MAT_PREVIEW_FREE: Material = preload("res://data/materials/mat_preview_free.tres")

@onready var _tilt_pivot: Node3D = $CarTiltPivot
@onready var _mounted_wheel: MountedWheel = $CarTiltPivot/MountedWheelFL
@onready var _jack_point: JackPointInteractable = $JackPoint
@onready var _jack_ghost: Node3D = $JackGhostPreview
@onready var _jack_zone_outline: Node3D = $JackZoneOutline
@onready var _placed_jack: HydraulicJack = $PlacedJack

var _lift_progress: float = 0.0
var _wheel_flatness: float = 0.0
var _wobble_spring := CameraSpring.new()
var _jack_source_pickup: Node = null
var _preview_z: float = 0.82
var _player_holding_jack: bool = false


func _ready() -> void:
	_wobble_spring.configure(120.0, 10.0)
	_placed_jack.visible = false
	_placed_jack.get_node("Interactable").enabled = false

	_jack_point.interacted.connect(_on_place_jack)
	_jack_point.hover_updated.connect(_on_jack_hover)
	_jack_point.hover_ended.connect(_on_jack_hover_end)
	_placed_jack.lift_changed.connect(_on_lift_changed)
	_placed_jack.picked_up.connect(_on_jack_picked_up)
	_mounted_wheel.wobble_requested.connect(_on_wobble_requested)
	_mounted_wheel.flatness_changed.connect(_on_wheel_flatness_changed)
	UiEvents.tool_changed.connect(_on_tool_changed)
	_wheel_flatness = _mounted_wheel.current_flatness
	_sync_jack_zone_outline()
	_apply_tilt_transform()


func _exit_tree() -> void:
	if UiEvents.tool_changed.is_connected(_on_tool_changed):
		UiEvents.tool_changed.disconnect(_on_tool_changed)


func _physics_process(delta: float) -> void:
	if _wobble_spring.value.length_squared() > 0.000001 or _wobble_spring.velocity.length_squared() > 0.000001:
		_wobble_spring.step(delta, Vector3.ZERO)
		_apply_tilt_transform()


func _on_jack_hover(hit_world_pos: Vector3) -> void:
	if _jack_ghost == null or _jack_point.jack_already_placed:
		return
	var local_hit: Vector3 = to_local(hit_world_pos)
	_preview_z = clampf(local_hit.z, -1.25, 1.25)
	_jack_ghost.position = Vector3(-1.04, 0.0, _preview_z)
	_jack_ghost.visible = true
	var is_recommended: bool = absf(_preview_z - 0.82) <= 0.34 or absf(_preview_z + 0.82) <= 0.34
	var mat: Material = MAT_PREVIEW_GOOD if is_recommended else MAT_PREVIEW_FREE
	for child in _jack_ghost.get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).set_surface_override_material(0, mat)


func _on_jack_hover_end() -> void:
	if _jack_ghost != null:
		_jack_ghost.visible = false


func _on_tool_changed(tool_name_key: String) -> void:
	_player_holding_jack = (tool_name_key == "TOOL_HYDRAULIC_JACK")
	_sync_jack_zone_outline()


func _sync_jack_zone_outline() -> void:
	if _jack_zone_outline != null:
		_jack_zone_outline.visible = _player_holding_jack and not _jack_point.jack_already_placed


func _on_place_jack(actor: Node) -> void:
	if actor is Player:
		var hands: Hands = (actor as Player).hands
		_jack_source_pickup = hands.get_equipped_source()
		hands.consume_equipped_tool()
	if _jack_ghost != null:
		_jack_ghost.visible = false
	_placed_jack.position = Vector3(-1.04, 0.0, _preview_z)
	_jack_point.jack_already_placed = true
	_jack_point.enabled = false
	_sync_jack_zone_outline()
	_placed_jack.place_under_vehicle()


func _on_jack_picked_up(actor: Node) -> void:
	_jack_point.jack_already_placed = false
	_jack_point.enabled = true
	_on_lift_changed(0.0)
	if actor is Player:
		(actor as Player).hands.equip_tool(ToolTypes.Type.HYDRAULIC_JACK, _jack_source_pickup)
	_jack_source_pickup = null
	_sync_jack_zone_outline()


func _on_lift_changed(progress: float) -> void:
	_lift_progress = clampf(progress, 0.0, 1.0)
	_apply_tilt_transform()
	_mounted_wheel.set_lift_progress(_lift_progress)


func _on_wobble_requested(strength: float) -> void:
	_wobble_spring.add_impulse(Vector3(0.0, 0.0, deg_to_rad(14.0 * strength)))


func _on_wheel_flatness_changed(flatness: float) -> void:
	_wheel_flatness = clampf(flatness, 0.0, 1.0)
	_apply_tilt_transform()


func _apply_tilt_transform() -> void:
	var flat_dip: float = deg_to_rad(2.2) * _wheel_flatness * (1.0 - _lift_progress)
	var total_angle: float = deg_to_rad(-MAX_TILT_DEG * _lift_progress) + flat_dip + _wobble_spring.value.z
	var origin_to_pivot := Transform3D(Basis.IDENTITY, RIGHT_PIVOT_LOCAL)
	var pivot_to_origin := Transform3D(Basis.IDENTITY, -RIGHT_PIVOT_LOCAL)
	var rot := Transform3D(Basis(Vector3.BACK, total_angle), Vector3.ZERO)
	_tilt_pivot.transform = origin_to_pivot * rot * pivot_to_origin
