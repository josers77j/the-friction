class_name WalkingState
extends PlayerState

var is_crouching: bool = false
var wants_crouch: bool = false

var _gravity: float = 9.8
var _was_on_floor: bool = true
var _last_air_vy: float = 0.0


func enter(_payload: Dictionary = {}) -> void:
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	_was_on_floor = player.is_on_floor()
	_last_air_vy = 0.0
	var target_eye: float = player.movement_config.crouch_eye_height if is_crouching else player.movement_config.stand_eye_height
	player.camera_rig.set_target_neck_height(target_eye)


func request_crouch_toggle() -> void:
	wants_crouch = not wants_crouch


func perform_jump() -> bool:
	if not player.is_on_floor():
		return false
	if is_crouching:
		if not player.can_stand_up():
			return false
		is_crouching = false
		wants_crouch = false
		player.camera_rig.set_target_neck_height(player.movement_config.stand_eye_height)

	var cfg: PlayerMovementConfig = player.movement_config
	var jump_spd: float = cfg.jump_velocity
	if player.hands.has_tire():
		jump_spd *= cfg.carry_jump_mult
	player.velocity.y = jump_spd
	player.camera_rig.impulse_jump()
	return true


func handle_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and player.hands.has_tire():
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			player.hands.nudge_held_tire_roll(Hands.TIRE_ROLL_SCROLL_STEP_RAD)
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			player.hands.nudge_held_tire_roll(-Hands.TIRE_ROLL_SCROLL_STEP_RAD)
			return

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

	if Input.is_action_just_pressed("crouch"):
		request_crouch_toggle()

	_update_crouch_state(delta, cfg)

	if Input.is_action_just_pressed("jump"):
		perform_jump()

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
	if is_crouching:
		max_spd *= cfg.crouch_speed_mult
	if player.hands.has_tire():
		max_spd *= player.hands.get_carry_speed_mult(cfg.carry_speed_mult)

	if move_dir.length_squared() > 0.001:
		player.velocity.x = move_toward(player.velocity.x, move_dir.x * max_spd, cfg.accel * delta)
		player.velocity.z = move_toward(player.velocity.z, move_dir.z * max_spd, cfg.accel * delta)
	else:
		player.velocity.x = move_toward(player.velocity.x, 0.0, cfg.friction * delta)
		player.velocity.z = move_toward(player.velocity.z, 0.0, cfg.friction * delta)

	if not player.is_on_floor():
		player.velocity.y -= _gravity * delta
		_last_air_vy = minf(_last_air_vy, player.velocity.y)
	elif player.velocity.y < 0.0:
		player.velocity.y = 0.0

	if player.hands.has_tire() and player.hands.held_tire_blocked:
		player.velocity = Hands.evaluate_blocked_velocity(player.velocity, player.hands.held_tire_block_normal)

	player.move_and_slide()

	if player.hands.has_tire() and player.hands.held_tire_blocked:
		var pb_step: Vector3 = Hands.evaluate_pushback_step(
			player.hands.held_tire_pushback_depth,
			player.hands.held_tire_block_normal
		)
		if pb_step.length_squared() > 0.000001:
			player.move_and_collide(pb_step)

	# Empuje físico de llantas sueltas sin click (escalado por peso real y aire)
	var player_horiz_spd: float = Vector2(player.velocity.x, player.velocity.z).length()
	for i in range(player.get_slide_collision_count()):
		var col: KinematicCollision3D = player.get_slide_collision(i)
		var collider: Object = col.get_collider()
		if collider is TireBody:
			var tire: TireBody = collider as TireBody
			if tire != player.hands.held_tire:
				var push_dir := Vector3(-col.get_normal().x, 0.0, -col.get_normal().z)
				if push_dir.length_squared() > 0.001:
					push_dir = push_dir.normalized()
					var push_mult: float = float(tire.get_handling_profile()["push_impulse_mult"])
					var push_force: float = clampf(maxf(1.2, player_horiz_spd) * 2.0 * push_mult, 0.4, 4.5)
					tire.apply_central_impulse(push_dir * push_force * tire.mass * delta * 12.0)

	var grounded_now: bool = player.is_on_floor()
	if not _was_on_floor and grounded_now and _last_air_vy < -1.2:
		player.camera_rig.impulse_land(absf(_last_air_vy))
	if grounded_now:
		_last_air_vy = 0.0
	_was_on_floor = grounded_now

	var local_vel: Vector3 = basis_yaw.inverse() * player.velocity
	player.camera_rig.update_motion(
		delta,
		local_vel,
		grounded_now,
		is_crouching,
		player.hands.has_tire(),
		input_dir.x,
		true
	)

	var posture: int = PlayerBodyRig.Posture.AIRBORNE if not grounded_now else (
		PlayerBodyRig.Posture.CROUCHING if is_crouching else PlayerBodyRig.Posture.STANDING
	)
	player.body_rig.update_body(delta, player.rotation.y, local_vel, posture, player.pitch_rad)
	player.hands.update_locomotion(
		delta,
		local_vel,
		grounded_now,
		is_crouching,
		player.interaction_detector.focused != null
	)
	player.hands.process_free_input(player, delta)


func _update_crouch_state(delta: float, cfg: PlayerMovementConfig) -> void:
	if wants_crouch and not is_crouching:
		is_crouching = true
		player.camera_rig.set_target_neck_height(cfg.crouch_eye_height)
		player.camera_rig.impulse_crouch_toggle(true)
	elif not wants_crouch and is_crouching:
		if player.can_stand_up():
			is_crouching = false
			player.camera_rig.set_target_neck_height(cfg.stand_eye_height)
			player.camera_rig.impulse_crouch_toggle(false)

	var target_h: float = cfg.crouch_capsule_height if is_crouching else cfg.stand_capsule_height
	var current_h: float = player.get_capsule_height()
	if not is_equal_approx(current_h, target_h):
		var t: float = 1.0 - exp(-cfg.crouch_transition_speed * delta)
		player.set_capsule_height(lerpf(current_h, target_h, t))
