class_name TireSpawnerButton
extends Node3D

signal tire_spawned(tire: TireBody, psi: float)

const TIRE_SCENE: PackedScene = preload("res://scenes/props/tire.tscn")
const TEST_PRESETS: Array[Dictionary] = [
	{"psi": 32.0, "rim": TireState.RimMaterial.ALLOY, "ply": 4, "repaired": true},
	{"psi": 14.0, "rim": TireState.RimMaterial.ALLOY, "ply": 4, "repaired": false},
	{"psi": 0.0, "rim": TireState.RimMaterial.ALLOY, "ply": 4, "repaired": false},
	{"psi": 32.0, "rim": TireState.RimMaterial.STEEL, "ply": 14, "repaired": true},
]
const MAX_SPAWNED_TIRES: int = 12

@export var spawn_local_offset := Vector3(0.3, -0.65, 1.15)

@onready var _button_cap: MeshInstance3D = $ButtonCap
@onready var _interactable: Interactable = $Interactable

var _cycle_index: int = 0
var _spawned_tires: Array[TireBody] = []
var _press_tween: Tween


func _ready() -> void:
	_interactable.interacted.connect(_on_pressed)


func spawn_next_tire() -> TireBody:
	var preset: Dictionary = TEST_PRESETS[_cycle_index % TEST_PRESETS.size()]
	var psi: float = float(preset["psi"])
	_cycle_index += 1

	var cleaned: Array[TireBody] = []
	for t in _spawned_tires:
		if is_instance_valid(t):
			cleaned.append(t)
	_spawned_tires = cleaned

	while _spawned_tires.size() >= MAX_SPAWNED_TIRES:
		var oldest: TireBody = _spawned_tires.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()

	var tire: TireBody = TIRE_SCENE.instantiate() as TireBody
	tire.initial_psi = psi
	tire.starts_repaired = bool(preset.get("repaired", true))
	tire.initial_rim_material = int(preset["rim"])
	tire.initial_ply_rating = int(preset["ply"])
	tire.initial_wheel_scale = 1.14

	var parent_world: Node = get_tree().current_scene
	if parent_world == null:
		parent_world = get_parent()
	parent_world.add_child(tire)
	tire.global_position = to_global(spawn_local_offset)
	tire.linear_velocity = Vector3(randf_range(-0.4, 0.4), 0.25, randf_range(-0.2, 0.4))

	_spawned_tires.append(tire)
	UiEvents.emit_message_formatted_requested("MSG_TEST_TIRE_SPAWNED", [roundi(psi)], 2.0)
	tire_spawned.emit(tire, psi)
	return tire


func _on_pressed(actor: Node) -> void:
	if actor is Player:
		(actor as Player).hands.play_right_action()
	_animate_press()
	spawn_next_tire()


func _animate_press() -> void:
	if _button_cap == null or DisplayServer.get_name() == "headless":
		return
	if _press_tween != null and _press_tween.is_valid():
		_press_tween.kill()
	_press_tween = create_tween()
	_press_tween.tween_property(_button_cap, "position:z", 0.032, 0.06)
	_press_tween.tween_property(_button_cap, "position:z", 0.055, 0.12)
