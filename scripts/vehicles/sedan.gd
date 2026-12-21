class_name Sedan
extends Node3D

const MAX_LIFT_HEIGHT: float = 0.24
const MAX_TILT_DEG: float = 7.5
const RAISED_THRESHOLD: float = 0.70

@onready var _tilt_pivot: Node3D = $CarTiltPivot
@onready var _mounted_wheel: MountedWheel = $CarTiltPivot/MountedWheelFL
@onready var _jack_point: JackPointInteractable = $JackPoint
@onready var _placed_jack: HydraulicJack = $PlacedJack

var _base_pivot_y: float = 0.0
var _wobble_tween: Tween


func _ready() -> void:
	_base_pivot_y = _tilt_pivot.position.y
	_placed_jack.visible = false
	_placed_jack.get_node("Interactable").enabled = false

	_jack_point.interacted.connect(_on_place_jack)
	_placed_jack.lift_changed.connect(_on_lift_changed)
	_mounted_wheel.wobble_requested.connect(_on_wobble_requested)


func _on_place_jack(actor: Node) -> void:
	if actor is Player:
		(actor as Player).hands.consume_equipped_tool()
	_jack_point.jack_already_placed = true
	_jack_point.enabled = false
	_placed_jack.place_under_vehicle()


func _on_lift_changed(progress: float) -> void:
	_tilt_pivot.position.y = _base_pivot_y + progress * MAX_LIFT_HEIGHT
	_tilt_pivot.rotation.z = deg_to_rad(-MAX_TILT_DEG * progress)
	_mounted_wheel.set_car_raised(progress >= RAISED_THRESHOLD)


func _on_wobble_requested(strength: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var base_z: float = _tilt_pivot.rotation.z
	var delta_rad: float = deg_to_rad(1.6 * strength)
	if _wobble_tween != null and _wobble_tween.is_valid():
		_wobble_tween.kill()
	_wobble_tween = create_tween()
	_wobble_tween.tween_property(_tilt_pivot, "rotation:z", base_z + delta_rad, 0.06)
	_wobble_tween.tween_property(_tilt_pivot, "rotation:z", base_z - delta_rad * 0.6, 0.08)
	_wobble_tween.tween_property(_tilt_pivot, "rotation:z", base_z, 0.1)
