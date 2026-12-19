class_name TestInteractableProp
extends StaticBody3D

@export var message_key: String = "MSG_TEST_INTERACTED"

@onready var _interactable: Interactable = $Interactable


func _ready() -> void:
	_interactable.interacted.connect(_on_interacted)


func _on_interacted(_actor: Node) -> void:
	UiEvents.emit_message_requested(message_key, 2.5)
