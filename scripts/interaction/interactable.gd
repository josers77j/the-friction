class_name Interactable
extends Area3D

@export var interaction_id: StringName = &""
@export var prompt_key: String = ""
@export var action_name: StringName = &"interact"
@export var max_distance: float = 2.5
@export var enabled: bool = true

signal interacted(actor: Node)


func can_interact(_actor: Node) -> bool:
	return enabled


func get_prompt_key(_actor: Node) -> String:
	return prompt_key


func interact(actor: Node) -> void:
	if not can_interact(actor):
		return
	interacted.emit(actor)
