class_name Player
extends CharacterBody3D

enum State {
	WALKING,
	ON_STOOL,
	DOCKED,
}

const STAND_EYE_HEIGHT: float = 1.6
const STOOL_INTERACT_DIST: float = 2.5
const GRAB_TIRE_DIST: float = 2.2
const BENCH_INTERACT_DIST: float = 2.0
const SPRAY_INTERVAL: float = 0.08

var tuning: PlayerTuning
var stool_tuning: StoolTuning
var hud: Hud
var workbench: Workbench

var state: int = State.WALKING
var head: Node3D
var camera: Camera3D
var hands: Hands
var raycast: RayCast3D

var _pitch: float = 0.0
var _eye_height: float = STAND_EYE_HEIGHT
var _bob_phase: float = 0.0
var _active_stool: Stool = null
var _eye_tween: Tween
var _dock_tween: Tween

var _dock_base_yaw: float = 0.0
var _dock_base_pitch: float = 0.0
var _spray_cooldown: float = 0.0

var _shake_time: float = 0.0
var _shake_intensity: float = 0.0
var _gravity: float = 9.8


func _ready() -> void:
	if tuning == null:
		tuning = PlayerTuning.new()
	if stool_tuning == null:
		stool_tuning = StoolTuning.new()
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.75
	col.shape = cap
	col.position = Vector3(0.0, 0.875, 0.0)
	add_child(col)

	head = Node3D.new()
	head.position = Vector3(0.0, STAND_EYE_HEIGHT, 0.0)
	add_child(head)

	camera = Camera3D.new()
	camera.current = true
	head.add_child(camera)

	hands = Hands.new()
	camera.add_child(hands)

	raycast = RayCast3D.new()
	raycast.target_position = Vector3(0.0, 0.0, -2.5)
	raycast.add_exception(self)
	camera.add_child(raycast)

	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if DisplayServer.get_name() != "headless":
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _unhandled_input(event: InputEvent) -> void:
	InputSetup.track_input(event)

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

	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var dyaw: float = -event.relative.x * tuning.mouse_sens
		var dpitch: float = -event.relative.y * tuning.mouse_sens
		_apply_look(dyaw, dpitch)


func _apply_look(dyaw: float, dpitch: float) -> void:
	if state == State.DOCKED:
		var new_yaw: float = rotation.y + dyaw
		var diff_yaw: float = wrapf(new_yaw - _dock_base_yaw, -PI, PI)
		var max_yaw: float = deg_to_rad(30.0)
		rotation.y = _dock_base_yaw + clampf(diff_yaw, -max_yaw, max_yaw)

		var max_pitch: float = deg_to_rad(25.0)
		_pitch = clampf(_pitch + dpitch, _dock_base_pitch - max_pitch, _dock_base_pitch + max_pitch)
	else:
		rotation.y += dyaw
		var limit: float = deg_to_rad(85.0)
		_pitch = clampf(_pitch + dpitch, -limit, limit)

	head.rotation.x = _pitch
	hands.add_look_sway(dyaw, dpitch)


func _physics_process(delta: float) -> void:
	var look_vec := Vector2(
		Input.get_action_strength("look_right") - Input.get_action_strength("look_left"),
		Input.get_action_strength("look_down") - Input.get_action_strength("look_up")
	)
	if look_vec.length_squared() > 0.001:
		_apply_look(-look_vec.x * tuning.stick_sens * delta, -look_vec.y * tuning.stick_sens * delta)

	raycast.force_raycast_update()

	match state:
		State.WALKING:
			_process_walking(delta)
			_process_hands_free()
			_process_interact_free()
		State.ON_STOOL:
			_process_stool(delta)
			_process_hands_free()
			_process_interact_stool()
		State.DOCKED:
			_process_docked(delta)

	_update_camera_effects(delta)
	_update_prompt()


func _process_walking(delta: float) -> void:
	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var basis_yaw := Basis(Vector3.UP, rotation.y)
	var move_dir: Vector3 = (basis_yaw * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	var max_spd: float = tuning.walk_speed
	if hands.has_tire():
		max_spd *= tuning.carry_speed_mult

	if move_dir.length_squared() > 0.001:
		velocity.x = move_toward(velocity.x, move_dir.x * max_spd, tuning.accel * delta)
		velocity.z = move_toward(velocity.z, move_dir.z * max_spd, tuning.accel * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, tuning.friction * delta)
		velocity.z = move_toward(velocity.z, 0.0, tuning.friction * delta)

	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	move_and_slide()

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horiz_speed > 0.2:
		_bob_phase += delta * tuning.bob_freq * (horiz_speed / maxf(tuning.walk_speed, 0.1))
	else:
		_bob_phase = 0.0

	var target_roll: float = -input_dir.x * deg_to_rad(tuning.strafe_roll_deg)
	if hands.has_tire():
		target_roll += sin(_bob_phase) * deg_to_rad(tuning.carry_roll_deg)
	camera.rotation.z = lerp_angle(camera.rotation.z, target_roll, minf(1.0, delta * 10.0))


func _process_stool(delta: float) -> void:
	var input_dir: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var basis_yaw := Basis(Vector3.UP, rotation.y)
	var push_dir: Vector3 = (basis_yaw * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	if push_dir.length_squared() > 0.001:
		horiz += push_dir * stool_tuning.push_accel * delta
		if horiz.length() > stool_tuning.max_speed:
			horiz = horiz.normalized() * stool_tuning.max_speed
	else:
		var spd: float = maxf(0.0, horiz.length() - stool_tuning.glide_friction * delta)
		horiz = horiz.normalized() * spd if spd > 0.001 else Vector3.ZERO

	velocity.x = horiz.x
	velocity.z = horiz.z

	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	var pre_horiz := Vector3(velocity.x, 0.0, velocity.z)
	move_and_slide()

	if get_slide_collision_count() > 0:
		for i in range(get_slide_collision_count()):
			var col: KinematicCollision3D = get_slide_collision(i)
			var normal: Vector3 = col.get_normal()
			if absf(normal.y) < 0.5 and pre_horiz.length() > 0.8:
				var flat_n := Vector3(normal.x, 0.0, normal.z).normalized()
				var reflected: Vector3 = pre_horiz.bounce(flat_n) * stool_tuning.bounce
				velocity.x = reflected.x
				velocity.z = reflected.z
				_shake_time = 0.18
				_shake_intensity = clampf(pre_horiz.length() * 0.015, 0.015, 0.08)
				break

	if _active_stool != null:
		_active_stool.follow_player(global_position, rotation.y)

	var right_vec: Vector3 = basis_yaw.x
	var lat_speed: float = Vector3(velocity.x, 0.0, velocity.z).dot(right_vec)
	var lat_ratio: float = clampf(lat_speed / maxf(stool_tuning.max_speed, 0.1), -1.0, 1.0)
	var target_tilt: float = -lat_ratio * deg_to_rad(stool_tuning.tilt_deg)
	camera.rotation.z = lerp_angle(camera.rotation.z, target_tilt, minf(1.0, delta * 8.0))


func _process_hands_free() -> void:
	if Input.is_action_pressed("hand_left"):
		if not hands.has_tire() and raycast.is_colliding():
			var collider: Object = raycast.get_collider()
			var dist: float = camera.global_position.distance_to(raycast.get_collision_point())
			if collider is TireBody and dist <= GRAB_TIRE_DIST:
				var tire: TireBody = collider as TireBody
				if tire.mounted and workbench != null:
					workbench.unmount_tire()
				hands.grab_tire(tire)
	else:
		if hands.has_tire():
			hands.release_tire(velocity)

	if hands.has_tire():
		hands.update_held_tire(camera, global_transform.basis)

	if Input.is_action_just_pressed("hand_right"):
		hands.play_right_push()
		if hands.has_tire():
			var basis_yaw := Basis(Vector3.UP, rotation.y)
			var forward_flat: Vector3 = -basis_yaw.z
			var right_flat: Vector3 = basis_yaw.x
			hands.launch_tire_rolling(global_position, forward_flat, right_flat, velocity)


func _process_interact_free() -> void:
	if not Input.is_action_just_pressed("interact"):
		return

	if hands.has_tire() and workbench != null:
		var looking_at_bench: bool = _is_looking_at_workbench()
		var near_bench: bool = global_position.distance_to(workbench.global_position) <= BENCH_INTERACT_DIST
		if looking_at_bench or near_bench:
			var tire: TireBody = hands.take_held_tire()
			workbench.mount_tire(tire)
			_dock_to_workbench()
			return

	if raycast.is_colliding():
		var collider: Object = raycast.get_collider()
		var dist: float = camera.global_position.distance_to(raycast.get_collision_point())
		if collider is Stool and dist <= STOOL_INTERACT_DIST:
			_sit_on_stool(collider as Stool)
			return
		if workbench != null and _is_looking_at_workbench() and dist <= STOOL_INTERACT_DIST and workbench.has_tire():
			_dock_to_workbench()
			return


func _process_interact_stool() -> void:
	if Input.is_action_just_pressed("interact"):
		_stand_up_from_stool()


func _process_docked(delta: float) -> void:
	if workbench == null:
		_undock_from_workbench()
		return

	if Input.is_action_just_pressed("interact"):
		_undock_from_workbench()
		return

	var rot_input: float = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	if absf(rot_input) > 0.05:
		workbench.rotate_mount(rot_input * delta)

	_spray_cooldown = maxf(0.0, _spray_cooldown - delta)
	if Input.is_action_pressed("hand_right") and _spray_cooldown <= 0.0:
		_spray_cooldown = SPRAY_INTERVAL
		workbench.try_spray(camera, hud)

	if Input.is_action_just_pressed("repair_1"):
		workbench.apply_repair(Repair.Method.PLUG, hud)
	elif Input.is_action_just_pressed("repair_2"):
		workbench.apply_repair(Repair.Method.PATCH, hud)
	elif Input.is_action_just_pressed("repair_3"):
		workbench.apply_repair(Repair.Method.PATCH_PLUG, hud)
	elif Input.is_action_just_pressed("repair_4"):
		workbench.apply_repair(Repair.Method.NEW_TIRE, hud)


func _sit_on_stool(stool: Stool) -> void:
	_active_stool = stool
	_active_stool.attach_to_player(global_position, rotation.y)
	state = State.ON_STOOL
	_tween_eye_height(stool_tuning.seat_eye_height)


func _stand_up_from_stool() -> void:
	if _active_stool != null:
		_active_stool.detach_from_player(velocity)
		_active_stool = null
	state = State.WALKING
	_tween_eye_height(STAND_EYE_HEIGHT)


func _dock_to_workbench() -> void:
	state = State.DOCKED
	velocity = Vector3.ZERO
	hands.set_spray_visible(true)
	camera.rotation.z = 0.0

	var dock_pos: Vector3 = workbench.get_dock_position()
	var mount_pos: Vector3 = workbench.get_mount_world_position()
	var look_dir: Vector3 = (mount_pos - (dock_pos + Vector3(0.0, STAND_EYE_HEIGHT, 0.0))).normalized()
	_dock_base_yaw = atan2(-look_dir.x, -look_dir.z)
	_dock_base_pitch = asin(clampf(look_dir.y, -0.9, 0.9))

	if _dock_tween != null and _dock_tween.is_valid():
		_dock_tween.kill()
	_dock_tween = create_tween().set_parallel(true)
	_dock_tween.tween_property(self, "global_position", dock_pos, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_dock_tween.tween_property(self, "rotation:y", _dock_base_yaw, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_dock_tween.tween_property(self, "_pitch", _dock_base_pitch, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_dock_tween.tween_property(head, "rotation:x", _dock_base_pitch, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _undock_from_workbench() -> void:
	state = State.WALKING
	hands.set_spray_visible(false)


func _tween_eye_height(target_h: float) -> void:
	if _eye_tween != null and _eye_tween.is_valid():
		_eye_tween.kill()
	_eye_tween = create_tween()
	_eye_tween.tween_property(self, "_eye_height", target_h, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _update_camera_effects(delta: float) -> void:
	var bob_offset: float = 0.0
	if state == State.WALKING and _bob_phase > 0.0:
		bob_offset = sin(_bob_phase) * tuning.bob_amount

	var shake_offset := Vector3.ZERO
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		shake_offset = Vector3(
			randf_range(-_shake_intensity, _shake_intensity),
			randf_range(-_shake_intensity, _shake_intensity),
			0.0
		)

	head.position = Vector3(shake_offset.x, _eye_height + bob_offset + shake_offset.y, 0.0)


func _is_looking_at_workbench() -> bool:
	if not raycast.is_colliding():
		return false
	var col: Object = raycast.get_collider()
	if col is Node:
		var node: Node = col as Node
		if node.is_in_group("workbench"):
			return true
		if node.get_parent() != null and node.get_parent().is_in_group("workbench"):
			return true
		if col is TireBody and (col as TireBody).mounted:
			return true
	return false


func _update_prompt() -> void:
	if hud == null:
		return

	var gp: bool = InputSetup.using_gamepad
	var btn_e: String = "A" if gp else "E"
	var btn_l: String = "LT" if gp else "Clic izq."
	var btn_r: String = "RT" if gp else "Clic der."

	if state == State.DOCKED:
		if gp:
			hud.set_prompt("[Stick izq.] Girar · [RT] Rociar agua jabonosa · [Cruceta] Reparar (Izq Tapón, Arr Parche, Der Hongo, Aba Nuevo) · [A] Salir")
		else:
			hud.set_prompt("[A/D] Girar · [Clic der.] Rociar agua jabonosa · [1-4] Reparar (1 Tapón, 2 Parche, 3 Hongo, 4 Nuevo) · [E] Salir")
		return

	if state == State.ON_STOOL:
		if hands.has_tire():
			hud.set_prompt("[%s] Lanzar rodando · Soltar [%s] Dejar · [%s] Levantarse" % [btn_r, btn_l, btn_e])
		else:
			hud.set_prompt("[%s] Levantarse del taburete" % btn_e)
		return

	if hands.has_tire():
		var near_bench: bool = workbench != null and (_is_looking_at_workbench() or global_position.distance_to(workbench.global_position) <= BENCH_INTERACT_DIST)
		if near_bench:
			hud.set_prompt("[%s] Montar neumático en banco · [%s] Lanzar rodando" % [btn_e, btn_r])
		else:
			hud.set_prompt("[%s] Lanzar rodando · Soltar [%s] Dejar" % [btn_r, btn_l])
		return

	if raycast.is_colliding():
		var col: Object = raycast.get_collider()
		var dist: float = camera.global_position.distance_to(raycast.get_collision_point())
		if col is Stool and dist <= STOOL_INTERACT_DIST:
			hud.set_prompt("[%s] Sentarse en el taburete" % btn_e)
			return
		if col is TireBody and dist <= GRAB_TIRE_DIST:
			var t: TireBody = col as TireBody
			if t.mounted:
				hud.set_prompt("[%s] Trabajar en el banco · Mantener [%s] Desmontar" % [btn_e, btn_l])
			else:
				hud.set_prompt("Mantener [%s] Sujetar neumático" % btn_l)
			return
		if _is_looking_at_workbench() and dist <= STOOL_INTERACT_DIST and workbench != null and workbench.has_tire():
			hud.set_prompt("[%s] Trabajar en el banco" % btn_e)
			return

	hud.set_prompt("")
