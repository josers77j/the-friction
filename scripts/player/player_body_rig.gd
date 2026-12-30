class_name PlayerBodyRig
extends Node3D

enum Posture {
	STANDING,
	CROUCHING,
	SEATED,
	AIRBORNE,
}

const UPPER_ARM_LEN: float = 0.31
const FOREARM_LEN: float = 0.29
const STAND_PELVIS_POS := Vector3(0.0, 0.94, 0.08)
const CROUCH_PELVIS_POS := Vector3(0.0, 0.50, 0.14)
const SEATED_PELVIS_POS := Vector3(0.0, 0.56, 0.08)

@onready var _pelvis: Node3D = $Pelvis
@onready var _torso: Node3D = $Pelvis/Torso
@onready var tool_belt: ToolBeltRig = $Pelvis/WaistAnchor/ToolBeltRig
@onready var _left_shoulder: Node3D = $Pelvis/Torso/LeftShoulderAnchor
@onready var _right_shoulder: Node3D = $Pelvis/Torso/RightShoulderAnchor
@onready var _head_pivot: Node3D = $Pelvis/Torso/HeadPivot

@onready var _left_hip: Node3D = $Pelvis/LeftHip
@onready var _left_knee: Node3D = $Pelvis/LeftHip/LeftKnee
@onready var _left_foot: Node3D = $Pelvis/LeftHip/LeftKnee/LeftFoot
@onready var _right_hip: Node3D = $Pelvis/RightHip
@onready var _right_knee: Node3D = $Pelvis/RightHip/RightKnee
@onready var _right_foot: Node3D = $Pelvis/RightHip/RightKnee/RightFoot

@onready var _left_upper_arm: Node3D = $ArmsIK/LeftUpperArm
@onready var _left_forearm: Node3D = $ArmsIK/LeftForearm
@onready var _right_upper_arm: Node3D = $ArmsIK/RightUpperArm
@onready var _right_forearm: Node3D = $ArmsIK/RightForearm

var body_world_yaw: float = 0.0
var neck_yaw_rad: float = 0.0

var _initialized: bool = false
var _walk_phase: float = 0.0
var _walk_blend: float = 0.0
var _turn_shuffle_phase: float = 0.0
var _turn_shuffle_blend: float = 0.0
var _breath_time: float = 0.0
var _pelvis_pos: Vector3 = STAND_PELVIS_POS
var _torso_pitch: float = 0.0


func _ready() -> void:
	if _head_pivot != null:
		for child in _head_pivot.get_children():
			if child is MeshInstance3D:
				(child as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


func reset_yaw(world_yaw: float) -> void:
	body_world_yaw = world_yaw
	neck_yaw_rad = 0.0
	rotation.y = 0.0
	_initialized = true


func update_body(delta: float, head_yaw: float, local_vel: Vector3, posture: int, pitch_rad: float = 0.0) -> void:
	if not _initialized:
		reset_yaw(head_yaw)

	_breath_time += delta
	var horiz_speed: float = Vector2(local_vel.x, local_vel.z).length()
	var neck_limit_deg: float = BodyYawSim.get_neck_limit_deg(pitch_rad)
	var yaw_res: Dictionary = BodyYawSim.evaluate_body_yaw(body_world_yaw, head_yaw, horiz_speed, delta, neck_limit_deg)
	body_world_yaw = float(yaw_res["next_body_yaw"])
	neck_yaw_rad = float(yaw_res["neck_yaw"])
	rotation.y = wrapf(body_world_yaw - head_yaw, -PI, PI)
	if _head_pivot != null:
		_head_pivot.rotation = Vector3(clampf(pitch_rad, deg_to_rad(-75.0), deg_to_rad(70.0)), neck_yaw_rad, 0.0)

	var turned_by_limit: bool = bool(yaw_res["turned_by_limit"])
	var body_delta: float = absf(float(yaw_res["body_delta"]))
	if turned_by_limit and body_delta > 0.0005:
		_turn_shuffle_phase += body_delta * 7.0
		_turn_shuffle_blend = lerpf(_turn_shuffle_blend, 1.0, 1.0 - exp(-12.0 * delta))
	else:
		_turn_shuffle_blend = lerpf(_turn_shuffle_blend, 0.0, 1.0 - exp(-8.0 * delta))

	var target_pelvis: Vector3 = STAND_PELVIS_POS
	var target_torso_pitch: float = 0.0
	match posture:
		Posture.CROUCHING:
			target_pelvis = CROUCH_PELVIS_POS
			target_torso_pitch = deg_to_rad(-16.0)
		Posture.SEATED:
			target_pelvis = SEATED_PELVIS_POS
			target_torso_pitch = deg_to_rad(-4.0)
		Posture.AIRBORNE:
			target_pelvis = STAND_PELVIS_POS + Vector3(0.0, 0.04, 0.02)
			target_torso_pitch = deg_to_rad(-6.0)
		_:
			target_pelvis = STAND_PELVIS_POS
			target_torso_pitch = 0.0

	var pose_t: float = 1.0 - exp(-11.0 * delta)
	_pelvis_pos = _pelvis_pos.lerp(target_pelvis, pose_t)
	_torso_pitch = lerpf(_torso_pitch, target_torso_pitch, pose_t)

	var walking: bool = (posture == Posture.STANDING or posture == Posture.CROUCHING) and horiz_speed > 0.18
	var target_walk: float = clampf(horiz_speed / 3.5, 0.0, 1.15) if walking else 0.0
	_walk_blend = lerpf(_walk_blend, target_walk, 1.0 - exp(-9.0 * delta))
	if walking:
		var dir_sign: float = 1.0 if local_vel.z <= 0.05 else -1.0
		var freq: float = 6.2 if posture == Posture.CROUCHING else 7.6
		_walk_phase += delta * freq * maxf(0.45, target_walk) * dir_sign

	var breath_y: float = sin(_breath_time * 1.45) * 0.004
	var walk_bob: float = absf(sin(_walk_phase)) * 0.024 * _walk_blend
	_pelvis.position = _pelvis_pos + Vector3(0.0, breath_y + walk_bob, 0.0)
	_torso.rotation.x = _torso_pitch + sin(_breath_time * 1.45) * 0.008

	_update_legs(delta, posture)


func _update_legs(delta: float, posture: int) -> void:
	var l_hip_x: float = 0.0
	var r_hip_x: float = 0.0
	var l_knee_x: float = 0.0
	var r_knee_x: float = 0.0
	var l_foot_x: float = 0.0
	var r_foot_x: float = 0.0

	match posture:
		Posture.SEATED:
			l_hip_x = 1.42
			r_hip_x = 1.42
			l_knee_x = -1.42
			r_knee_x = -1.42
		Posture.CROUCHING:
			var stride_c: float = sin(_walk_phase) * 0.24 * _walk_blend
			l_hip_x = 1.18 + stride_c
			r_hip_x = 1.18 - stride_c
			l_knee_x = -1.35 - maxf(0.0, stride_c) * 0.25
			r_knee_x = -1.35 - maxf(0.0, -stride_c) * 0.25
			l_foot_x = -(l_hip_x + l_knee_x)
			r_foot_x = -(r_hip_x + r_knee_x)
		Posture.AIRBORNE:
			l_hip_x = 0.38
			r_hip_x = 0.24
			l_knee_x = -0.58
			r_knee_x = -0.42
			l_foot_x = 0.15
			r_foot_x = 0.15
		_:
			var stride: float = sin(_walk_phase) * 0.48 * _walk_blend
			var shuffle: float = sin(_turn_shuffle_phase) * 0.14 * _turn_shuffle_blend
			l_hip_x = stride + shuffle
			r_hip_x = -stride - shuffle
			l_knee_x = -maxf(0.0, -cos(_walk_phase)) * 0.55 * _walk_blend - absf(shuffle) * 0.8
			r_knee_x = -maxf(0.0, cos(_walk_phase)) * 0.55 * _walk_blend - absf(shuffle) * 0.8
			l_foot_x = -(l_hip_x + l_knee_x) * 0.75
			r_foot_x = -(r_hip_x + r_knee_x) * 0.75

	var leg_t: float = 1.0 - exp(-14.0 * delta)
	_left_hip.rotation.x = lerpf(_left_hip.rotation.x, l_hip_x, leg_t)
	_right_hip.rotation.x = lerpf(_right_hip.rotation.x, r_hip_x, leg_t)
	_left_knee.rotation.x = lerpf(_left_knee.rotation.x, l_knee_x, leg_t)
	_right_knee.rotation.x = lerpf(_right_knee.rotation.x, r_knee_x, leg_t)
	_left_foot.rotation.x = lerpf(_left_foot.rotation.x, l_foot_x, leg_t)
	_right_foot.rotation.x = lerpf(_right_foot.rotation.x, r_foot_x, leg_t)


func update_arm_ik(left_wrist_global: Vector3, right_wrist_global: Vector3) -> void:
	if not is_node_ready():
		return
	var l_shoulder: Vector3 = to_local(_left_shoulder.global_position)
	var r_shoulder: Vector3 = to_local(_right_shoulder.global_position)
	var l_wrist: Vector3 = to_local(left_wrist_global)
	var r_wrist: Vector3 = to_local(right_wrist_global)

	var l_res: Dictionary = TwoBoneIkSim.solve_elbow(
		l_shoulder,
		l_wrist,
		Vector3(-0.75, -0.55, 0.45),
		UPPER_ARM_LEN,
		FOREARM_LEN
	)
	var r_res: Dictionary = TwoBoneIkSim.solve_elbow(
		r_shoulder,
		r_wrist,
		Vector3(0.75, -0.55, 0.45),
		UPPER_ARM_LEN,
		FOREARM_LEN
	)

	var l_elbow: Vector3 = l_res["elbow"]
	var r_elbow: Vector3 = r_res["elbow"]
	_place_limb_segment(_left_upper_arm, l_shoulder, l_elbow, UPPER_ARM_LEN)
	_place_limb_segment(_left_forearm, l_elbow, l_wrist, FOREARM_LEN)
	_place_limb_segment(_right_upper_arm, r_shoulder, r_elbow, UPPER_ARM_LEN)
	_place_limb_segment(_right_forearm, r_elbow, r_wrist, FOREARM_LEN)


func _place_limb_segment(seg: Node3D, start: Vector3, end: Vector3, rest_len: float) -> void:
	var diff: Vector3 = end - start
	var dist: float = diff.length()
	if dist < 0.001:
		return
	var y_axis: Vector3 = diff / dist
	var ref_vec: Vector3 = Vector3.FORWARD if absf(y_axis.dot(Vector3.FORWARD)) < 0.92 else Vector3.RIGHT
	var x_axis: Vector3 = y_axis.cross(ref_vec).normalized()
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()
	var basis_rot := Basis(x_axis, y_axis, z_axis).orthonormalized()
	var len_scale: float = clampf(dist / maxf(0.05, rest_len), 0.75, 1.35)
	seg.position = (start + end) * 0.5
	seg.basis = basis_rot.scaled(Vector3(1.0, len_scale, 1.0))
