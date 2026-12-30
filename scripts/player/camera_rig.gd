class_name CameraRig
extends Node3D

@onready var neck_pivot: Node3D = $NeckPivot
@onready var look_pivot: Node3D = $NeckPivot/LookPivot
@onready var motion_layer: Node3D = $NeckPivot/LookPivot/MotionLayer
@onready var impulse_layer: Node3D = $NeckPivot/LookPivot/MotionLayer/ImpulseLayer
@onready var camera: Camera3D = $NeckPivot/LookPivot/MotionLayer/ImpulseLayer/Camera3D

var config: PlayerMovementConfig

var _pos_spring := CameraSpring.new()
var _rot_spring := CameraSpring.new()
var _target_neck_height: float = 1.60
var _step_phase: float = 0.0
var _breath_time: float = 0.0
var _prev_local_vel := Vector3.ZERO
var _inertia_pitch: float = 0.0
var _current_roll: float = 0.0
var _step_blend: float = 0.0
var _posture_offset_pos := Vector3.ZERO
var _posture_offset_rot := Vector3.ZERO


func setup(cfg: PlayerMovementConfig) -> void:
	config = cfg
	_target_neck_height = cfg.stand_eye_height
	if is_node_ready():
		neck_pivot.position.y = _target_neck_height
		camera.position = Vector3(0.0, 0.0, -cfg.neck_forward_offset)
	_pos_spring.configure(cfg.spring_pos_stiffness, cfg.spring_pos_damping)
	_rot_spring.configure(cfg.spring_rot_stiffness, cfg.spring_rot_damping)


func set_target_neck_height(height: float, immediate: bool = false) -> void:
	_target_neck_height = height
	if immediate and is_node_ready():
		neck_pivot.position.y = height


func set_look_pitch(pitch_rad: float) -> void:
	if is_node_ready():
		look_pivot.rotation.x = pitch_rad
		if config != null:
			var look_down_t: float = clampf((-rad_to_deg(pitch_rad) - 35.0) / 50.0, 0.0, 1.0)
			camera.position.z = -config.neck_forward_offset - look_down_t * 0.065


func set_posture_offset(pos: Vector3, rot: Vector3) -> void:
	_posture_offset_pos = pos
	_posture_offset_rot = rot


func clear_posture_offset() -> void:
	_posture_offset_pos = Vector3.ZERO
	_posture_offset_rot = Vector3.ZERO


func update_motion(
	delta: float,
	local_vel: Vector3,
	is_grounded: bool,
	is_crouching: bool,
	is_carrying: bool,
	strafe_input: float,
	enable_walk_bob: bool = true
) -> void:
	if config == null or not is_node_ready():
		return

	var height_t: float = 1.0 - exp(-config.crouch_transition_speed * delta)
	neck_pivot.position.y = lerpf(neck_pivot.position.y, _target_neck_height, height_t)

	var intensity: float = clampf(config.camera_motion_intensity, 0.0, 1.0)
	_breath_time += delta

	var horiz_speed: float = Vector2(local_vel.x, local_vel.z).length()
	var speed_ratio: float = clampf(horiz_speed / maxf(config.walk_speed, 0.1), 0.0, 1.3)

	var walking_now: bool = enable_walk_bob and is_grounded and horiz_speed > 0.15
	var target_blend: float = speed_ratio if walking_now else 0.0
	_step_blend = lerpf(_step_blend, target_blend, 1.0 - exp(-9.0 * delta))

	if walking_now:
		var freq_scale: float = 0.82 if is_carrying else (0.78 if is_crouching else 1.0)
		_step_phase += delta * config.bob_freq * maxf(0.45, speed_ratio) * freq_scale

	# Pisada humana asimétrica en figura de 8 (el talón cae más rápido que lo que sube)
	var amp_mult: float = 0.65 if is_crouching else (1.15 if is_carrying else 1.0)
	var s2: float = sin(_step_phase * 2.0)
	var step_y: float = (s2 - 0.25 * sin(_step_phase * 4.0)) * config.bob_vertical * amp_mult * _step_blend
	var step_x: float = cos(_step_phase) * config.bob_horizontal * amp_mult * _step_blend
	var step_roll: float = -cos(_step_phase) * deg_to_rad(config.bob_roll_deg) * amp_mult * _step_blend
	var step_pitch: float = -absf(sin(_step_phase)) * deg_to_rad(config.bob_pitch_deg) * amp_mult * _step_blend

	# Respiración sutil en reposo (atenuada al caminar)
	var idle_factor: float = clampf(1.0 - _step_blend, 0.0, 1.0)
	var breath_y: float = sin(_breath_time * 1.45) * config.breath_amount * idle_factor
	var breath_pitch: float = cos(_breath_time * 1.45) * 0.0025 * idle_factor

	# Inercia suave al arrancar / frenar
	var safe_dt: float = maxf(delta, 0.001)
	var local_accel_z: float = clampf((local_vel.z - _prev_local_vel.z) / safe_dt, -14.0, 14.0)
	_prev_local_vel = local_vel
	var target_inertia_pitch: float = clampf(local_accel_z / 12.0, -1.0, 1.0) * deg_to_rad(config.inertia_pitch_deg)
	_inertia_pitch = lerpf(_inertia_pitch, target_inertia_pitch, 1.0 - exp(-8.0 * delta))

	var extra_carry_roll: float = sin(_step_phase) * deg_to_rad(config.carry_roll_deg) * _step_blend if is_carrying else 0.0
	var target_roll: float = -strafe_input * deg_to_rad(config.strafe_roll_deg) + step_roll + extra_carry_roll
	_current_roll = lerp_angle(_current_roll, target_roll, 1.0 - exp(-10.0 * delta))

	motion_layer.position = (Vector3(step_x, step_y + breath_y, 0.0) + _posture_offset_pos) * intensity
	motion_layer.rotation = (Vector3(step_pitch + breath_pitch + _inertia_pitch, 0.0, _current_roll) + _posture_offset_rot) * intensity

	# Capa de impulsos físicos por resortes amortiguados
	var pos_off: Vector3 = _pos_spring.step(delta, Vector3.ZERO)
	var rot_off: Vector3 = _rot_spring.step(delta, Vector3.ZERO)
	impulse_layer.position = pos_off * intensity
	impulse_layer.rotation = rot_off * intensity


func impulse_land(impact_speed: float) -> void:
	var factor: float = clampf(impact_speed / 6.0, 0.25, 1.2)
	_pos_spring.add_impulse(Vector3(0.0, -1.35 * factor, 0.0))
	_rot_spring.add_impulse(Vector3(-0.38 * factor, 0.0, randf_range(-0.08, 0.08) * factor))


func impulse_jump() -> void:
	_pos_spring.add_impulse(Vector3(0.0, 0.45, 0.0))
	_rot_spring.add_impulse(Vector3(0.22, 0.0, 0.0))


func impulse_crouch_toggle(crouching: bool) -> void:
	if crouching:
		_pos_spring.add_impulse(Vector3(0.0, -0.55, 0.0))
		_rot_spring.add_impulse(Vector3(-0.14, 0.0, -0.06))
	else:
		_pos_spring.add_impulse(Vector3(0.0, 0.35, 0.0))
		_rot_spring.add_impulse(Vector3(0.10, 0.0, 0.04))


func impulse_heavy_pickup() -> void:
	_pos_spring.add_impulse(Vector3(-0.12, -0.75, 0.08))
	_rot_spring.add_impulse(Vector3(-0.20, 0.0, 0.14))


func impulse_kick(strength: float = 1.0) -> void:
	var s: float = clampf(strength, 0.3, 1.5)
	_pos_spring.add_impulse(Vector3(0.14 * s, -0.35 * s, -0.55 * s))
	_rot_spring.add_impulse(Vector3(-0.32 * s, 0.18 * s, -0.28 * s))


func impulse_hammer(strength: float = 1.0) -> void:
	var s: float = clampf(strength, 0.3, 1.5)
	_pos_spring.add_impulse(Vector3(-0.10 * s, -0.28 * s, -0.30 * s))
	_rot_spring.add_impulse(Vector3(-0.26 * s, -0.10 * s, 0.22 * s))


func impulse_bump(local_normal: Vector3, strength: float = 1.0) -> void:
	var s: float = clampf(strength, 0.2, 1.5)
	_pos_spring.add_impulse(Vector3(local_normal.x * 0.45 * s, -0.12 * s, local_normal.z * 0.45 * s))
	_rot_spring.add_impulse(Vector3(local_normal.z * 0.25 * s, 0.0, -local_normal.x * 0.32 * s))
