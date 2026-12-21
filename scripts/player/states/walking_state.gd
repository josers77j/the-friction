class_name WalkingState
extends PlayerState

var _bob_phase: float = 0.0
var _gravity: float = 9.8


func enter(_payload: Dictionary = {}) -> void:
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))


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
	var move_dir: Vector3 = (basis_yaw * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	var max_spd: float = cfg.walk_speed
	if player.hands.has_tire():
		max_spd *= cfg.carry_speed_mult

	if move_dir.length_squared() > 0.001:
		player.velocity.x = move_toward(player.velocity.x, move_dir.x * max_spd, cfg.accel * delta)
		player.velocity.z = move_toward(player.velocity.z, move_dir.z * max_spd, cfg.accel * delta)
	else:
		player.velocity.x = move_toward(player.velocity.x, 0.0, cfg.friction * delta)
		player.velocity.z = move_toward(player.velocity.z, 0.0, cfg.friction * delta)

	if not player.is_on_floor():
		player.velocity.y -= _gravity * delta
	else:
		player.velocity.y = 0.0

	player.move_and_slide()

	var horiz_speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	if player.is_on_floor() and horiz_speed > 0.2:
		_bob_phase += delta * cfg.bob_freq * (horiz_speed / maxf(cfg.walk_speed, 0.1))
	else:
		_bob_phase = 0.0

	var bob_offset: float = sin(_bob_phase) * cfg.bob_amount if _bob_phase > 0.0 else 0.0
	player.head.position.y = cfg.stand_eye_height + bob_offset

	var target_roll: float = -input_dir.x * deg_to_rad(cfg.strafe_roll_deg)
	if player.hands.has_tire():
		target_roll += sin(_bob_phase) * deg_to_rad(cfg.carry_roll_deg)
	player.camera.rotation.z = lerp_angle(player.camera.rotation.z, target_roll, minf(1.0, delta * 10.0))

	player.hands.process_free_input(player)
