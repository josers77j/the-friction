class_name StoolState
extends PlayerState

var _active_stool: Node3D = null
var _eye_tween: Tween
var _gravity: float = 9.8


func enter(payload: Dictionary = {}) -> void:
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	_active_stool = payload.get("stool", null) as Node3D
	if _active_stool != null and _active_stool.has_method("attach_to_player"):
		_active_stool.call("attach_to_player", player.global_position, player.rotation.y)

	var cfg: StoolMovementConfig = player.stool_config
	_tween_eye_height(cfg.seat_eye_height)
	UiEvents.emit_prompt_changed("PROMPT_STAND_STOOL", &"interact")


func exit() -> void:
	if _active_stool != null and is_instance_valid(_active_stool) and _active_stool.has_method("detach_from_player"):
		_active_stool.call("detach_from_player", player.velocity)
	_active_stool = null
	_tween_eye_height(player.movement_config.stand_eye_height)
	player.camera.rotation.z = 0.0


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
				player.play_camera_shake(clampf(pre_horiz.length() * 0.015, 0.015, 0.08), 0.18)
				break

	if _active_stool != null and is_instance_valid(_active_stool) and _active_stool.has_method("follow_player"):
		_active_stool.call("follow_player", player.global_position, player.rotation.y)

	var lat_speed: float = Vector3(player.velocity.x, 0.0, player.velocity.z).dot(basis_yaw.x)
	var lat_ratio: float = clampf(lat_speed / maxf(scfg.max_speed, 0.1), -1.0, 1.0)
	var target_tilt: float = -lat_ratio * deg_to_rad(scfg.tilt_deg)
	player.camera.rotation.z = lerp_angle(player.camera.rotation.z, target_tilt, minf(1.0, delta * 8.0))

	player.hands.process_free_input(player)


func _tween_eye_height(target_h: float) -> void:
	if _eye_tween != null and _eye_tween.is_valid():
		_eye_tween.kill()
	if DisplayServer.get_name() == "headless":
		player.head.position.y = target_h
		return
	_eye_tween = player.create_tween()
	_eye_tween.tween_property(player.head, "position:y", target_h, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
