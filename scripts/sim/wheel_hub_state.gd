class_name WheelHubState
extends RefCounted

enum LugState {
	MISSING,
	LOOSE,
	TIGHT,
}

var lug_states: Array[int] = [
	LugState.TIGHT,
	LugState.TIGHT,
	LugState.TIGHT,
	LugState.TIGHT,
	LugState.TIGHT,
]
var lug_nuts_remaining: int = 5
var lug_nuts_tightened: int = 5
var seized_resistance: float = 0.0
var lubricated: bool = false
var detached: bool = false


func sync_counts_from_slots() -> void:
	var rem: int = 0
	var tight: int = 0
	for s in lug_states:
		if s != LugState.MISSING:
			rem += 1
		if s == LugState.TIGHT:
			tight += 1
	lug_nuts_remaining = rem
	lug_nuts_tightened = tight


func sync_slots_from_counts() -> void:
	for i in range(lug_states.size()):
		if i < lug_nuts_tightened:
			lug_states[i] = LugState.TIGHT
		elif i < lug_nuts_remaining:
			lug_states[i] = LugState.LOOSE
		else:
			lug_states[i] = LugState.MISSING
