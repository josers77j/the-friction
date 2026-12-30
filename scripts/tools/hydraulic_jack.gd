class_name HydraulicJack
extends Node3D

const PICKUP_THRESHOLD: float = 0.02

signal lift_changed(progress: float)
signal picked_up(actor: Node)

@export var balance: WheelRemovalBalance

@onready var _arm_pivot: Node3D = $ArmPivot
@onready var _handle_pivot: Node3D = $HandlePivot
@onready var _interactable: HydraulicJackInteractable = $Interactable

var jack_state: JackState = JackState.new()
var _display_lift: float = 0.0
var _is_releasing: bool = false
var _release_msg_shown: bool = false
var _handle_twist_angle: float = 0.0
var _pump_tween: Tween


func _ready() -> void:
	if balance == null:
		balance = WheelRemovalBalance.new()
	_interactable.hold_threshold = balance.jack_release_hold_threshold
	_interactable.pump_requested.connect(_on_pump)
	_interactable.release_pressure_held.connect(_on_release_held)
	_interactable.release_pressure_ended.connect(_on_release_ended)
	_interactable.pickup_requested.connect(_on_pickup_requested)
	_sync_prompts()
	_sync_visuals()


func place_under_vehicle() -> void:
	jack_state.placed = true
	jack_state.valve_locked = true
	jack_state.lift_progress = 0.0
	_display_lift = 0.0
	_is_releasing = false
	_release_msg_shown = false
	visible = true
	_interactable.enabled = true
	_sync_prompts()
	_sync_visuals()


func remove_from_vehicle() -> void:
	jack_state.placed = false
	jack_state.lift_progress = 0.0
	_display_lift = 0.0
	_is_releasing = false
	_release_msg_shown = false
	visible = false
	_interactable.enabled = false
	_sync_prompts()
	_sync_visuals()


func can_be_picked_up() -> bool:
	return (
		jack_state.placed
		and jack_state.lift_progress <= PICKUP_THRESHOLD
		and _display_lift <= PICKUP_THRESHOLD
	)


func _physics_process(delta: float) -> void:
	if not jack_state.placed:
		return

	if not _is_releasing:
		var lower_target: float = JackSim.evaluate_lower(jack_state, delta, balance)
		if not is_equal_approx(lower_target, jack_state.lift_progress):
			jack_state.lift_progress = lower_target

	var prev_display: float = _display_lift
	_display_lift = JackSim.evaluate_smooth_display(
		_display_lift,
		jack_state.lift_progress,
		delta,
		balance.jack_rise_smooth
	)

	var target_twist: float = deg_to_rad(50.0) if _is_releasing else 0.0
	_handle_twist_angle = lerpf(_handle_twist_angle, target_twist, 1.0 - exp(-10.0 * delta))

	_sync_prompts()
	_sync_visuals()
	if not is_equal_approx(prev_display, _display_lift):
		lift_changed.emit(_display_lift)


func _on_pump(actor: Node) -> void:
	if actor is Player:
		(actor as Player).hands.play_right_action()

	jack_state.valve_locked = true
	var res: Dictionary = JackSim.evaluate_pump(jack_state, balance)
	JackSim.apply_pump(jack_state, res)
	_animate_handle()

	var note_key: String = String(res.get("note_key", ""))
	if not note_key.is_empty():
		UiEvents.emit_message_requested(note_key, 2.2)


func _on_release_held(delta: float) -> void:
	_is_releasing = true
	if not _release_msg_shown and jack_state.lift_progress > 0.0:
		_release_msg_shown = true
		UiEvents.emit_message_requested("MSG_JACK_RELEASING", 1.8)
	jack_state.lift_progress = JackSim.evaluate_release_step(jack_state, delta, balance)


func _on_release_ended() -> void:
	_is_releasing = false
	_release_msg_shown = false


func _on_pickup_requested(actor: Node) -> void:
	if not can_be_picked_up():
		return
	remove_from_vehicle()
	picked_up.emit(actor)


func _sync_prompts() -> void:
	_interactable.prompt_key = "PROMPT_JACK_PUMP_HOLD"
	_interactable.secondary_prompt_key = "PROMPT_PICKUP_JACK"
	_interactable.can_pick_up = can_be_picked_up()


func _sync_visuals() -> void:
	if _arm_pivot != null:
		_arm_pivot.rotation.z = lerpf(0.0, deg_to_rad(32.0), _display_lift)
	if _handle_pivot != null:
		_handle_pivot.rotation.x = _handle_twist_angle


func _animate_handle() -> void:
	if _handle_pivot == null or DisplayServer.get_name() == "headless":
		return
	if _pump_tween != null and _pump_tween.is_valid():
		_pump_tween.kill()
	_pump_tween = create_tween()
	_pump_tween.tween_property(_handle_pivot, "rotation:z", deg_to_rad(-38.0), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pump_tween.tween_property(_handle_pivot, "rotation:z", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
