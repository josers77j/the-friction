class_name ToolPickup
extends Node3D

@export var tool_type: int = ToolTypes.Type.LUG_WRENCH

@onready var _visual_root: Node3D = $Visual
@onready var _interactable: Interactable = $Interactable


func _ready() -> void:
	_interactable.interacted.connect(_on_interacted)


func _on_interacted(actor: Node) -> void:
	if actor is Player:
		var p: Player = actor as Player
		p.hands.equip_tool(tool_type, self)
		_visual_root.visible = false
		_interactable.enabled = false


func return_to_rack() -> void:
	_visual_root.visible = true
	_interactable.enabled = true
