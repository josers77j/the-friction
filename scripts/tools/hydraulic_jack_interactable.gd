class_name HydraulicJackInteractable
extends Interactable

signal pump_requested(actor: Node)
signal release_pressure_held(delta: float)
signal release_pressure_ended()
signal pickup_requested(actor: Node)

var hold_threshold: float = 0.30
var can_pick_up: bool = false

var _hold_time: float = 0.0
var _is_holding: bool = false
var _releasing: bool = false


func _init() -> void:
	action_name = &"hand_left"
	secondary_action_name = &"hand_right"
	supports_hold = true
	prompt_key = "PROMPT_JACK_PUMP_HOLD"
	secondary_prompt_key = "PROMPT_PICKUP_JACK"


func can_secondary_interact(_actor: Node) -> bool:
	return enabled and can_pick_up


func interact_hold(_actor: Node, _hit_pos: Vector3, delta: float) -> void:
	if not enabled:
		return
	_is_holding = true
	_hold_time += delta
	if _hold_time >= hold_threshold:
		_releasing = true
		release_pressure_held.emit(delta)


func interact_hold_end(actor: Node) -> void:
	if not _is_holding:
		return
	var was_releasing: bool = _releasing
	_is_holding = false
	_hold_time = 0.0
	_releasing = false
	if was_releasing:
		release_pressure_ended.emit()
	else:
		pump_requested.emit(actor)


func secondary_interact(actor: Node) -> void:
	if not can_secondary_interact(actor):
		return
	pickup_requested.emit(actor)
	secondary_interacted.emit(actor)
