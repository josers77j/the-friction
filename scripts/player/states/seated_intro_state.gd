class_name SeatedIntroState
extends PlayerState

const SEATED_EYE_HEIGHT: float = 1.15
const MAX_LOOK_YAW_DEG: float = 18.0
const MAX_LOOK_PITCH_DEG: float = 14.0

var _base_yaw: float = 0.0
var _standing_up: bool = false
var _stand_tween: Tween


func enter(_payload: Dictionary = {}) -> void:
	_standing_up = false
	_base_yaw = player.rotation.y
	player.pitch_rad = deg_to_rad(-4.0)
	player.head.rotation.x = player.pitch_rad
	player.head.position.y = SEATED_EYE_HEIGHT
	player.interaction_detector.detection_enabled = false

	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	if not UiEvents.game_started.is_connected(_on_game_started):
		UiEvents.game_started.connect(_on_game_started)

	UiEvents.emit_intro_menu_changed(true)


func exit() -> void:
	if UiEvents.game_started.is_connected(_on_game_started):
		UiEvents.game_started.disconnect(_on_game_started)
	if _stand_tween != null and _stand_tween.is_valid():
		_stand_tween.kill()
	player.interaction_detector.detection_enabled = true
	UiEvents.emit_intro_menu_changed(false)


func handle_input(event: InputEvent) -> void:
	if _standing_up:
		return
	if event.is_action_pressed("ui_accept"):
		UiEvents.emit_game_started()
		return
	if event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		var cfg: PlayerMovementConfig = player.movement_config
		var dyaw: float = -motion.relative.x * cfg.mouse_sens * 0.25
		var dpitch: float = -motion.relative.y * cfg.mouse_sens * 0.25
		var diff_yaw: float = wrapf((player.rotation.y + dyaw) - _base_yaw, -PI, PI)
		player.rotation.y = _base_yaw + clampf(diff_yaw, deg_to_rad(-MAX_LOOK_YAW_DEG), deg_to_rad(MAX_LOOK_YAW_DEG))
		player.pitch_rad = clampf(player.pitch_rad + dpitch, deg_to_rad(-MAX_LOOK_PITCH_DEG), deg_to_rad(MAX_LOOK_PITCH_DEG))
		player.head.rotation.x = player.pitch_rad


func _on_game_started() -> void:
	if _standing_up:
		return
	_standing_up = true
	UiEvents.emit_intro_menu_changed(false)

	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	var target_pos: Vector3 = player.intro_stand_position
	if target_pos == Vector3.ZERO:
		target_pos = player.global_position - player.global_transform.basis.z * 0.85

	if DisplayServer.get_name() == "headless":
		player.global_position = target_pos
		player.head.position.y = player.movement_config.stand_eye_height
		transition_requested.emit(&"WalkingState", {})
		return

	_stand_tween = player.create_tween().set_parallel(true)
	_stand_tween.tween_property(player, "global_position", target_pos, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_stand_tween.tween_property(player.head, "position:y", player.movement_config.stand_eye_height, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_stand_tween.tween_property(player, "pitch_rad", 0.0, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_stand_tween.tween_property(player.head, "rotation:x", 0.0, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_stand_tween.finished.connect(func() -> void:
		transition_requested.emit(&"WalkingState", {})
	)
