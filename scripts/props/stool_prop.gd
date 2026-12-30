class_name StoolProp
extends RigidBody3D

const LAYER_FREE: int = 32 # props
const MASK_FREE: int = 55 # world | player | tires | vehicles | props

@onready var _interactable: Interactable = $Interactable


func _ready() -> void:
	_interactable.interacted.connect(_on_interacted)


func _physics_process(_delta: float) -> void:
	if freeze:
		return
	if linear_velocity.length() > 4.5:
		linear_velocity = linear_velocity.normalized() * 4.5
	if linear_velocity.length() < 0.08 and angular_velocity.length() < 0.15:
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO


func _on_interacted(actor: Node) -> void:
	if actor is Player:
		var p: Player = actor as Player
		p.state_machine.transition_to(&"StoolState", {"stool": self})


func attach_to_player(pos: Vector3, yaw: float) -> void:
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	collision_layer = 0
	collision_mask = 0
	_interactable.enabled = false
	global_position = pos
	rotation = Vector3(0.0, yaw, 0.0)


func follow_player(pos: Vector3, yaw: float) -> void:
	global_position = pos
	rotation = Vector3(0.0, yaw, 0.0)


func detach_from_player(inherited_vel: Vector3) -> void:
	collision_layer = LAYER_FREE
	collision_mask = MASK_FREE
	_interactable.enabled = true
	freeze = false
	linear_velocity = Vector3(inherited_vel.x, 0.0, inherited_vel.z)
	angular_velocity = Vector3.ZERO
