class_name LugNutBody
extends RigidBody3D

@onready var _interactable: Interactable = $Interactable


func _ready() -> void:
	_interactable.interacted.connect(_on_interacted)


func _on_interacted(actor: Node) -> void:
	if actor is Player:
		(actor as Player).hands.add_lug_nut()
	queue_free()
