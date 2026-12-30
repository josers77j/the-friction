class_name SeatedIntroState
extends PlayerState

const SEATED_EYE_HEIGHT: float = 1.15
const PHASE1_END: float = 0.35
const PHASE2_END: float = 0.90
const STAND_DURATION: float = 1.25

var _standing_up: bool = false
var _stand_elapsed: float = 0.0
var _settle_triggered: bool = false
var _start_pos := Vector3.ZERO
var _target_pos := Vector3.ZERO
var _start_pitch_rad: float = 0.0


func enter(_payload: Dictionary = {}) -> void:
	_standing_up = false
	_stand_elapsed = 0.0
	_settle_triggered = false
	_start_pitch_rad = deg_to_rad(-4.0)
	player.pitch_rad = _start_pitch_rad
	player.camera_rig.set_look_pitch(player.pitch_rad)
	player.camera_rig.set_target_neck_height(SEATED_EYE_HEIGHT, true)
	player.camera_rig.clear_posture_offset()
	player.interaction_detector.detection_enabled = false

	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	if not UiEvents.game_started.is_connected(_on_game_started):
		UiEvents.game_started.connect(_on_game_started)

	UiEvents.emit_intro_menu_changed(true)


func exit() -> void:
	if UiEvents.game_started.is_connected(_on_game_started):
		UiEvents.game_started.disconnect(_on_game_started)
	player.camera_rig.clear_posture_offset()
	player.interaction_detector.detection_enabled = true
	UiEvents.emit_intro_menu_changed(false)


func handle_input(event: InputEvent) -> void:
	# En el menú inicial la cámara permanece fija hasta pulsar Comenzar
	if not _standing_up and event.is_action_pressed("ui_accept"):
		UiEvents.emit_game_started()


func physics_update(delta: float) -> void:
	if _standing_up:
		_update_stand_up(delta)
	player.camera_rig.update_motion(delta, Vector3.ZERO, true, false, false, 0.0, false)
	var intro_posture: int = PlayerBodyRig.Posture.STANDING if (_standing_up and _stand_elapsed > PHASE1_END) else PlayerBodyRig.Posture.SEATED
	player.body_rig.update_body(delta, player.rotation.y, Vector3.ZERO, intro_posture, player.pitch_rad)
	player.hands.update_locomotion(delta, Vector3.ZERO, true, false, false)


func _on_game_started() -> void:
	if _standing_up:
		return
	_standing_up = true
	_stand_elapsed = 0.0
	_settle_triggered = false
	_start_pos = player.global_position
	_target_pos = player.intro_stand_position
	if _target_pos == Vector3.ZERO:
		_target_pos = _start_pos - player.global_transform.basis.z * 0.85

	UiEvents.emit_intro_menu_changed(false)

	if DisplayServer.get_name() == "headless":
		player.global_position = _target_pos
		player.pitch_rad = 0.0
		player.camera_rig.set_look_pitch(0.0)
		player.camera_rig.set_target_neck_height(player.movement_config.stand_eye_height, true)
		player.camera_rig.clear_posture_offset()
		transition_requested.emit(&"WalkingState", {})
		return


func _update_stand_up(delta: float) -> void:
	_stand_elapsed += delta
	var t: float = _stand_elapsed
	var stand_h: float = player.movement_config.stand_eye_height
	var peak_h: float = stand_h + 0.025

	var neck_y: float = SEATED_EYE_HEIGHT
	var move_frac: float = 0.0
	var posture_pos := Vector3.ZERO
	var posture_rot := Vector3.ZERO

	if t < PHASE1_END:
		# Fase 1: inclinarse hacia adelante y cargar peso sobre los pies antes de subir
		var u: float = smoothstep(0.0, PHASE1_END, t)
		neck_y = lerpf(SEATED_EYE_HEIGHT, SEATED_EYE_HEIGHT - 0.05, u)
		move_frac = lerpf(0.0, 0.12, u)
		posture_pos = Vector3(lerpf(0.0, -0.025, u), 0.0, lerpf(0.0, -0.08, u))
		posture_rot = Vector3(deg_to_rad(lerpf(0.0, -7.5, u)), 0.0, deg_to_rad(lerpf(0.0, -1.6, u)))
	elif t < PHASE2_END:
		# Fase 2: empuje de piernas en arco con transferencia lateral de peso y micro-overshoot
		var u: float = smoothstep(PHASE1_END, PHASE2_END, t)
		neck_y = lerpf(SEATED_EYE_HEIGHT - 0.05, peak_h, u)
		move_frac = lerpf(0.12, 0.94, u)
		posture_pos = Vector3(lerpf(-0.025, 0.02, u), 0.0, lerpf(-0.08, -0.01, u))
		posture_rot = Vector3(deg_to_rad(lerpf(-7.5, 1.2, u)), 0.0, deg_to_rad(lerpf(-1.6, 1.4, u)))
		player.pitch_rad = lerpf(_start_pitch_rad, 0.0, u)
		player.camera_rig.set_look_pitch(player.pitch_rad)
	else:
		# Fase 3: asentamiento suave al terminar de estirar las piernas
		if not _settle_triggered:
			_settle_triggered = true
			player.camera_rig.impulse_land(1.8)
		var u: float = smoothstep(PHASE2_END, STAND_DURATION, t)
		neck_y = lerpf(peak_h, stand_h, u)
		move_frac = lerpf(0.94, 1.0, u)
		posture_pos = Vector3(lerpf(0.02, 0.0, u), 0.0, lerpf(-0.01, 0.0, u))
		posture_rot = Vector3(deg_to_rad(lerpf(1.2, 0.0, u)), 0.0, deg_to_rad(lerpf(1.4, 0.0, u)))
		player.pitch_rad = 0.0
		player.camera_rig.set_look_pitch(0.0)

	player.global_position = _start_pos.lerp(_target_pos, move_frac)
	player.camera_rig.set_target_neck_height(neck_y, true)
	player.camera_rig.set_posture_offset(posture_pos, posture_rot)

	if t >= STAND_DURATION:
		player.global_position = _target_pos
		player.camera_rig.set_target_neck_height(stand_h, true)
		player.camera_rig.clear_posture_offset()
		if DisplayServer.get_name() != "headless":
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		transition_requested.emit(&"WalkingState", {})
