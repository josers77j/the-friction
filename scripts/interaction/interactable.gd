class_name Interactable
extends Area3D

@export var interaction_id: StringName = &""
@export var prompt_key: String = ""
@export var action_name: StringName = &"interact"
@export var secondary_prompt_key: String = ""
@export var secondary_action_name: StringName = &""
@export var max_distance: float = 2.5
@export var enabled: bool = true

signal interacted(actor: Node)
signal secondary_interacted(actor: Node)


func can_interact(_actor: Node) -> bool:
	return enabled


func get_prompt_key(_actor: Node) -> String:
	return prompt_key


func interact(actor: Node) -> void:
	if not can_interact(actor):
		return
	interacted.emit(actor)


func can_secondary_interact(_actor: Node) -> bool:
	return enabled and not String(secondary_action_name).is_empty()


func get_secondary_prompt_key(_actor: Node) -> String:
	return secondary_prompt_key


func secondary_interact(actor: Node) -> void:
	if not can_secondary_interact(actor):
		return
	secondary_interacted.emit(actor)
