class_name StoolState
extends PlayerState

var _active_stool: Node3D = null
var _gravity: float = 9.8


func enter(payload: Dictionary = {}) -> void:
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	_active_stool = payload.get("stool", null) as Node3D
	if _active_stool != null and _active_stool.has_method("attach_to_player"):
		_active_stool.call("attach_to_player", player.global_position, player.rotation.y)

	player.camera_rig.set_target_neck_height(player.stool_config.seat_eye_height)
	player.camera_rig.impulse_crouch_toggle(true)
	UiEvents.emit_prompt_changed("PROMPT_STAND_STOOL", &"interact")


func exit() -> void:
	if _active_stool != null and is_instance_valid(_active_stool) and _active_stool.has_method("detach_from_player"):
		_active_stool.call("detach_from_player", player.velocity)
	_active_stool = null
	player.set_capsule_height(player.movement_config.stand_capsule_height)
	player.camera_rig.set_target_neck_height(player.movement_config.stand_eye_height)
	player.camera_rig.impulse_crouch_toggle(false)


func handle_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var cfg: PlayerMovementConfig = player.movement_config
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		player.apply_look(
			-motion.relative.x * cfg.mouse_sens,
			-motion.relative.y * cfg.mouse_sens,
			cfg.min_pitch_deg,
			cfg.max_pitch_deg
		)


func physics_update(delta: float) -> void:
	var cfg: PlayerMovementConfig = player.movement_config
	var scfg: StoolMovementConfig = player.stool_config

	if Input.is_action_just_pressed("interact") and player.interaction_detector.focused == null:
		transition_requested.emit(&"WalkingState", {})
		return

	if Input.is_action_just_pressed("drop_tool"):
		player.hands.drop_tool()

	var look_vec := Vector2(
		Input.get_action_strength("look_right") - Input.get_action_strength("look_left"),
		Input.get_action_strength("look_down") - Input.get_action_strength("look_up")
	)
	if look_vec.length_squared() > 0.001:
		player.apply_look(
			-look_vec.x * cfg.stick_sens * delta,
			-look_vec.y * cfg.stick_sens * delta,
			cfg.min_pitch_deg,
			cfg.max_pitch_deg
		)

	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var basis_yaw := Basis(Vector3.UP, player.rotation.y)
	var push_dir: Vector3 = (basis_yaw * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	var horiz := Vector3(player.velocity.x, 0.0, player.velocity.z)
	if push_dir.length_squared() > 0.001:
		horiz += push_dir * scfg.push_accel * delta
		if horiz.length() > scfg.max_speed:
			horiz = horiz.normalized() * scfg.max_speed
	else:
		var spd: float = maxf(0.0, horiz.length() - scfg.glide_friction * delta)
		horiz = horiz.normalized() * spd if spd > 0.001 else Vector3.ZERO

	player.velocity.x = horiz.x
	player.velocity.z = horiz.z
	if not player.is_on_floor():
		player.velocity.y -= _gravity * delta
	else:
		player.velocity.y = 0.0

	var pre_horiz := Vector3(player.velocity.x, 0.0, player.velocity.z)
	player.move_and_slide()

	if player.get_slide_collision_count() > 0:
		for i in range(player.get_slide_collision_count()):
			var col: KinematicCollision3D = player.get_slide_collision(i)
			var normal: Vector3 = col.get_normal()
			if absf(normal.y) < 0.5 and pre_horiz.length() > 0.8:
				var flat_n := Vector3(normal.x, 0.0, normal.z).normalized()
				var reflected: Vector3 = pre_horiz.bounce(flat_n) * scfg.bounce
				player.velocity.x = reflected.x
				player.velocity.z = reflected.z
				var local_n: Vector3 = basis_yaw.inverse() * flat_n
				player.camera_rig.impulse_bump(local_n, clampf(pre_horiz.length() / 4.0, 0.35, 1.3))
				break

	if _active_stool != null and is_instance_valid(_active_stool) and _active_stool.has_method("follow_player"):
		_active_stool.call("follow_player", player.global_position, player.rotation.y)

	var local_vel: Vector3 = basis_yaw.inverse() * player.velocity
	var lat_ratio: float = clampf(local_vel.x / maxf(scfg.max_speed, 0.1), -1.0, 1.0)
	player.camera_rig.update_motion(
		delta,
		local_vel,
		player.is_on_floor(),
		false,
		player.hands.has_tire(),
		lat_ratio,
		false
	)

	player.body_rig.update_body(delta, player.rotation.y, local_vel, PlayerBodyRig.Posture.SEATED, player.pitch_rad)
	player.hands.update_locomotion(
		delta,
		local_vel,
		player.is_on_floor(),
		false,
		player.interaction_detector.focused != null
	)
	player.hands.process_free_input(player, delta)
