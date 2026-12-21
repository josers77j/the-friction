class_name Player
extends CharacterBody3D

@export var movement_config: PlayerMovementConfig
@export var stool_config: StoolMovementConfig
@export var wheel_balance: WheelRemovalBalance
@export var start_seated: bool = false
@export var intro_stand_position: Vector3 = Vector3.ZERO

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var hands: Hands = $Head/Camera3D/Hands
@onready var interaction_detector: InteractionDetector = $Head/Camera3D/InteractionDetector
@onready var state_machine: PlayerStateMachine = $PlayerStateMachine

var pitch_rad: float = 0.0
var _shake_time: float = 0.0
var _shake_intensity: float = 0.0


func _ready() -> void:
	if movement_config == null:
		movement_config = PlayerMovementConfig.new()
	if stool_config == null:
		stool_config = StoolMovementConfig.new()
	if wheel_balance == null:
		wheel_balance = WheelRemovalBalance.new()

	head.position.y = movement_config.stand_eye_height
	interaction_detector.actor = self
	interaction_detector.add_exception(self)

	if start_seated:
		state_machine.initial_state = NodePath("SeatedIntroState")
	else:
		UiEvents.emit_intro_menu_changed(false)
	state_machine.initialize(self)

	if not start_seated and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if DisplayServer.get_name() != "headless":
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if DisplayServer.get_name() != "headless" and (state_machine.current_state == null or state_machine.current_state.name != "SeatedIntroState"):
			if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			else:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		return

	if event is InputEventMouseButton and event.pressed:
		if DisplayServer.get_name() != "headless" and (state_machine.current_state == null or state_machine.current_state.name != "SeatedIntroState"):
			if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	state_machine.handle_input(event)


func _physics_process(delta: float) -> void:
	state_machine.physics_update(delta)
	_update_camera_shake(delta)


func _process(delta: float) -> void:
	state_machine.update(delta)


func apply_look(dyaw: float, dpitch: float, min_pitch_deg: float, max_pitch_deg: float) -> void:
	rotation.y += dyaw
	pitch_rad = clampf(pitch_rad + dpitch, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	head.rotation.x = pitch_rad
	hands.add_look_sway(dyaw, dpitch)


func play_camera_shake(intensity: float = 0.04, duration: float = 0.16) -> void:
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_time = maxf(_shake_time, duration)


func _update_camera_shake(delta: float) -> void:
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		camera.position = Vector3(
			randf_range(-_shake_intensity, _shake_intensity),
			randf_range(-_shake_intensity, _shake_intensity),
			0.0
		)
	elif camera.position != Vector3.ZERO:
		camera.position = Vector3.ZERO
		_shake_intensity = 0.0
