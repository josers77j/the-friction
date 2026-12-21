class_name TireBody
extends RigidBody3D

const RADIUS: float = 0.33
const WIDTH: float = 0.22
const LAYER_FREE: int = 12 # tires (4) | interactables (8)
const MASK_FREE: int = 55 # world (1) | player (2) | tires (4) | vehicles (16) | props (32)
const LAYER_HELD: int = 4 # tires (4)
const MASK_HELD: int = 49 # world (1) | vehicles (16) | props (32) - excluye player (2)

@onready var _nail_mesh: Node3D = $NailMesh

var state: TireState


func _ready() -> void:
	if state == null:
		state = TireState.new()
	_sync_nail_visual()


func set_tire_state(new_state: TireState) -> void:
	state = new_state
	if is_node_ready():
		_sync_nail_visual()


func set_held_physics(held: bool) -> void:
	if held:
		collision_layer = LAYER_HELD
		collision_mask = MASK_HELD
		gravity_scale = 0.0
		linear_damp = 10.0
		angular_damp = 12.0
	else:
		collision_layer = LAYER_FREE
		collision_mask = MASK_FREE
		gravity_scale = 1.0
		linear_damp = 0.05
		angular_damp = 0.15


func _sync_nail_visual() -> void:
	if _nail_mesh == null:
		return
	var show_nail: bool = state.damage_type == TireState.DamageType.NAIL_TREAD and not state.repaired
	_nail_mesh.visible = show_nail
	if show_nail:
		var a: float = deg_to_rad(state.leak_angle_deg)
		_nail_mesh.position = Vector3(0.0, sin(a) * RADIUS, cos(a) * RADIUS)
		_nail_mesh.rotation.x = atan2(cos(a), sin(a))
