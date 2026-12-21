class_name HydraulicJack
extends Node3D

signal lift_changed(progress: float)

@export var balance: WheelRemovalBalance

@onready var _arm_pivot: Node3D = $ArmPivot
@onready var _handle_pivot: Node3D = $HandlePivot
@onready var _interactable: Interactable = $Interactable

var jack_state: JackState = JackState.new()
var _pump_tween: Tween


func _ready() -> void:
	if balance == null:
		balance = WheelRemovalBalance.new()
	_interactable.interacted.connect(_on_toggle_valve)
	_interactable.secondary_interacted.connect(_on_pump)
	_sync_prompts()
	_sync_visuals()


func place_under_vehicle() -> void:
	jack_state.placed = true
	jack_state.valve_locked = false
	jack_state.lift_progress = 0.0
	visible = true
	_interactable.enabled = true
	_sync_prompts()
	_sync_visuals()


func _physics_process(delta: float) -> void:
	if not jack_state.placed:
		return
	var next_lift: float = JackSim.evaluate_lower(jack_state, delta, balance)
	if not is_equal_approx(next_lift, jack_state.lift_progress):
		jack_state.lift_progress = next_lift
		_sync_visuals()
		lift_changed.emit(jack_state.lift_progress)


func _on_toggle_valve(_actor: Node) -> void:
	var locked: bool = JackSim.toggle_valve(jack_state)
	_sync_prompts()
	if locked:
		UiEvents.emit_message_requested("MSG_JACK_LOCKED", 2.0)
	else:
		UiEvents.emit_message_requested("MSG_JACK_UNLOCKED", 2.0)


func _on_pump(actor: Node) -> void:
	if actor is Player:
		(actor as Player).hands.play_right_action()

	var res: Dictionary = JackSim.evaluate_pump(jack_state, balance)
	JackSim.apply_pump(jack_state, res)
	_animate_handle()
	_sync_visuals()

	var note_key: String = String(res.get("note_key", ""))
	if not note_key.is_empty():
		UiEvents.emit_message_requested(note_key, 2.2)

	if int(res.get("outcome", -1)) == JackSim.PumpOutcome.RAISED:
		lift_changed.emit(jack_state.lift_progress)


func _sync_prompts() -> void:
	_interactable.prompt_key = "PROMPT_JACK_UNLOCK" if jack_state.valve_locked else "PROMPT_JACK_LOCK"
	_interactable.secondary_prompt_key = "PROMPT_JACK_PUMP"


func _sync_visuals() -> void:
	if _arm_pivot != null:
		_arm_pivot.rotation.z = lerpf(0.0, deg_to_rad(32.0), jack_state.lift_progress)


func _animate_handle() -> void:
	if _handle_pivot == null or DisplayServer.get_name() == "headless":
		return
	if _pump_tween != null and _pump_tween.is_valid():
		_pump_tween.kill()
	_pump_tween = create_tween()
	_pump_tween.tween_property(_handle_pivot, "rotation:z", deg_to_rad(-35.0), 0.1)
	_pump_tween.tween_property(_handle_pivot, "rotation:z", 0.0, 0.16)
