class_name PlayerStateMachine
extends Node

@export var initial_state: NodePath

signal state_changed(previous_name: StringName, current_name: StringName)

var current_state: PlayerState = null
var _states: Dictionary = {}


func initialize(owner_player: Player) -> void:
	_states.clear()
	for child in get_children():
		if child is PlayerState:
			var st: PlayerState = child as PlayerState
			var key := StringName(st.name)
			st.player = owner_player
			if not st.transition_requested.is_connected(_on_state_transition_requested):
				st.transition_requested.connect(_on_state_transition_requested)
			_states[key] = st

	var start_state: PlayerState = null
	if not initial_state.is_empty() and has_node(initial_state):
		start_state = get_node(initial_state) as PlayerState
	elif not _states.is_empty():
		var first_key: StringName = _states.keys()[0]
		start_state = _states[first_key] as PlayerState

	if start_state != null:
		current_state = start_state
		current_state.enter({})
		state_changed.emit(&"", StringName(current_state.name))


func transition_to(next_name: StringName, payload: Dictionary = {}) -> bool:
	if not _states.has(next_name):
		push_error("PlayerStateMachine: estado inexistente '%s'" % String(next_name))
		return false

	var next_state: PlayerState = _states[next_name] as PlayerState
	var prev_name: StringName = StringName(current_state.name) if current_state != null else &""
	if current_state != null:
		current_state.exit()

	current_state = next_state
	current_state.enter(payload)
	state_changed.emit(prev_name, next_name)
	return true


func handle_input(event: InputEvent) -> void:
	if current_state != null:
		current_state.handle_input(event)


func physics_update(delta: float) -> void:
	if current_state != null:
		current_state.physics_update(delta)


func update(delta: float) -> void:
	if current_state != null:
		current_state.update(delta)


func _on_state_transition_requested(next_name: StringName, payload: Dictionary) -> void:
	transition_to(next_name, payload)
