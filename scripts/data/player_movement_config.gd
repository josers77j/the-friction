class_name PlayerMovementConfig
extends Resource

@export var walk_speed: float = 3.5
@export var accel: float = 12.0
@export var friction: float = 14.0
@export var mouse_sens: float = 0.0025
@export var stick_sens: float = 3.0
@export var carry_speed_mult: float = 0.75
@export var crouch_speed_mult: float = 0.55
@export var crouch_transition_speed: float = 10.0

@export var stand_capsule_height: float = 1.75
@export var crouch_capsule_height: float = 1.05
@export var stand_eye_height: float = 1.60
@export var crouch_eye_height: float = 0.95

@export var jump_velocity: float = 4.3
@export var carry_jump_mult: float = 0.72

@export var min_pitch_deg: float = -85.0
@export var max_pitch_deg: float = 85.0

@export_range(0.0, 1.0, 0.05) var camera_motion_intensity: float = 1.0
@export var neck_forward_offset: float = 0.07
@export var bob_amount: float = 0.03
@export var bob_freq: float = 7.5
@export var bob_vertical: float = 0.024
@export var bob_horizontal: float = 0.016
@export var bob_roll_deg: float = 0.65
@export var bob_pitch_deg: float = 0.35
@export var strafe_roll_deg: float = 1.4
@export var carry_roll_deg: float = 1.6
@export var inertia_pitch_deg: float = 1.2
@export var breath_amount: float = 0.0045

@export var spring_pos_stiffness: float = 140.0
@export var spring_pos_damping: float = 16.0
@export var spring_rot_stiffness: float = 160.0
@export var spring_rot_damping: float = 18.0
