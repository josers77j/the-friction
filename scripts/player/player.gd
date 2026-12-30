class_name Player
extends CharacterBody3D

@export var movement_config: PlayerMovementConfig
@export var stool_config: StoolMovementConfig
@export var wheel_balance: WheelRemovalBalance
@export var start_seated: bool = false
@export var intro_stand_position: Vector3 = Vector3.ZERO

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var stand_clearance_cast: ShapeCast3D = $StandClearanceCast
@onready var camera_rig: CameraRig = $CameraRig
@onready var camera: Camera3D = $CameraRig/NeckPivot/LookPivot/MotionLayer/ImpulseLayer/Camera3D
@onready var hands: Hands = $CameraRig/NeckPivot/LookPivot/MotionLayer/ImpulseLayer/Camera3D/Hands
@onready var interaction_detector: InteractionDetector = $CameraRig/NeckPivot/LookPivot/MotionLayer/ImpulseLayer/Camera3D/InteractionDetector
@onready var hand_wall_cast: ShapeCast3D = $CameraRig/NeckPivot/LookPivot/MotionLayer/ImpulseLayer/Camera3D/HandWallCast
@onready var center_wall_cast: ShapeCast3D = $CameraRig/NeckPivot/LookPivot/MotionLayer/ImpulseLayer/Camera3D/CenterWallCast
@onready var body_rig: PlayerBodyRig = $PlayerBodyRig
@onready var tool_belt: ToolBeltRig = $PlayerBodyRig/Pelvis/WaistAnchor/ToolBeltRig
@onready var state_machine: PlayerStateMachine = $PlayerStateMachine

var pitch_rad: float = 0.0
var _capsule_shape: CapsuleShape3D


func _ready() -> void:
	if movement_config == null:
		movement_config = PlayerMovementConfig.new()
	if stool_config == null:
		stool_config = StoolMovementConfig.new()
	if wheel_balance == null:
		wheel_balance = WheelRemovalBalance.new()

	# Duplicar shape para que ajustar altura al agacharse no afecte otras instancias
	_capsule_shape = collision_shape.shape.duplicate() as CapsuleShape3D
	collision_shape.shape = _capsule_shape
	set_capsule_height(movement_config.stand_capsule_height)

	process_priority = 10
	camera_rig.setup(movement_config)
	body_rig.reset_yaw(rotation.y)
	tool_belt.setup(self)
	hands.attach_belt_rig(tool_belt)
	hands.tire_grabbed.connect(_on_tire_grabbed)

	interaction_detector.actor = self
	interaction_detector.add_exception(self)
	hand_wall_cast.add_exception(self)
	center_wall_cast.add_exception(self)
	hands.attach_wall_casts(hand_wall_cast, center_wall_cast)

	if start_seated:
		state_machine.initial_state = NodePath("SeatedIntroState")
	else:
		UiEvents.emit_intro_menu_changed(false)
	state_machine.initialize(self)
	tool_belt.sync_with_player(camera_rig.neck_pivot.position.y, pitch_rad, start_seated)

	if not start_seated and DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if DisplayServer.get_name() != "headless":
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _unhandled_input(event: InputEvent) -> void:
	var cur_name: StringName = StringName(state_machine.current_state.name) if state_machine.current_state != null else &""
	var is_ui_cursor_state: bool = cur_name == &"SeatedIntroState" or cur_name == &"TireInspectState"
	if event.is_action_pressed("ui_cancel"):
		if cur_name == &"TireInspectState":
			state_machine.handle_input(event)
			return
		if DisplayServer.get_name() != "headless" and not is_ui_cursor_state:
			if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			else:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		return

	if event is InputEventMouseButton and event.pressed:
		if DisplayServer.get_name() != "headless" and not is_ui_cursor_state:
			if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	state_machine.handle_input(event)


func _physics_process(delta: float) -> void:
	state_machine.physics_update(delta)
	var cur_name: StringName = StringName(state_machine.current_state.name) if state_machine.current_state != null else &""
	var hide_belt: bool = cur_name == &"SeatedIntroState" or cur_name == &"TireInspectState"
	tool_belt.sync_with_player(camera_rig.neck_pivot.position.y, pitch_rad, hide_belt)


func _process(delta: float) -> void:
	state_machine.update(delta)
	body_rig.update_arm_ik(hands.get_left_wrist_global(), hands.get_right_wrist_global())


func apply_look(dyaw: float, dpitch: float, min_pitch_deg: float, max_pitch_deg: float) -> void:
	rotation.y += dyaw
	pitch_rad = clampf(pitch_rad + dpitch, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	camera_rig.set_look_pitch(pitch_rad)
	hands.add_look_sway(dyaw, dpitch)


func can_stand_up() -> bool:
	stand_clearance_cast.force_shapecast_update()
	return not stand_clearance_cast.is_colliding()


func is_crouching() -> bool:
	if state_machine != null and state_machine.current_state is WalkingState:
		return (state_machine.current_state as WalkingState).is_crouching
	return false


func set_capsule_height(height: float) -> void:
	if _capsule_shape == null:
		return
	_capsule_shape.height = height
	collision_shape.position.y = height * 0.5


func get_capsule_height() -> float:
	if _capsule_shape == null:
		return movement_config.stand_capsule_height
	return _capsule_shape.height


func _on_tire_grabbed(_tire: TireBody) -> void:
	camera_rig.impulse_heavy_pickup()
