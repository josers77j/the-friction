class_name PlayerState
extends Node

signal transition_requested(next_state_name: StringName, payload: Dictionary)

var player: Player


func enter(_payload: Dictionary = {}) -> void:
	pass


func exit() -> void:
	pass


func handle_input(_event: InputEvent) -> void:
	pass


func physics_update(_delta: float) -> void:
	pass


func update(_delta: float) -> void:
	pass
