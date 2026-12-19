class_name Player
extends CharacterBody3D

@export var movement_config: PlayerMovementConfig

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var interaction_detector: InteractionDetector = $Head/Camera3D/InteractionDetector
@onready var state_machine: PlayerStateMachine = $PlayerStateMachine

var pitch_rad: float = 0.0


func _ready() -> void:
	if movement_config == null:
		movement_config = PlayerMovementConfig.new()

	head.position.y = movement_config.stand_eye_height
	interaction_detector.actor = self
	interaction_detector.add_exception(self)
	state_machine.initialize(self)

	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if DisplayServer.get_name() != "headless":
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if DisplayServer.get_name() != "headless":
			if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			else:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		return

	if event is InputEventMouseButton and event.pressed:
		if DisplayServer.get_name() != "headless" and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	state_machine.handle_input(event)


func _physics_process(delta: float) -> void:
	state_machine.physics_update(delta)


func _process(delta: float) -> void:
	state_machine.update(delta)


func apply_look(dyaw: float, dpitch: float, min_pitch_deg: float, max_pitch_deg: float) -> void:
	rotation.y += dyaw
	pitch_rad = clampf(pitch_rad + dpitch, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	head.rotation.x = pitch_rad
