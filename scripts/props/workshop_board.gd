class_name WorkshopBoard
extends Node3D

const BOARD_WIDTH: float = 2.4
const BOARD_HEIGHT: float = 1.5

@onready var _surface: MeshInstance3D = $BoardSurface
@onready var _tutorial_label: Label = $SubViewport/Margin/TutorialLabel
@onready var _canvas_overlay: TextureRect = $SubViewport/CanvasOverlay
@onready var _interactable: BoardInteractable = $BoardInteractable

var canvas_sim := WhiteboardCanvasSim.new()
var _canvas_texture: ImageTexture
var _has_prev_uv: bool = false
var _prev_uv := Vector2.ZERO


func _ready() -> void:
	canvas_sim.setup(512, 320)
	_canvas_texture = ImageTexture.create_from_image(canvas_sim.image)
	_canvas_overlay.texture = _canvas_texture

	_interactable.stroke_held.connect(_on_stroke_held)
	_interactable.stroke_ended.connect(_on_stroke_ended)
	InputDeviceTracker.device_changed.connect(_on_device_changed)

	_refresh_tutorial_text()


func _on_device_changed(_device: int) -> void:
	_refresh_tutorial_text()


func _on_stroke_held(actor: Node, world_hit: Vector3, _delta: float) -> void:
	if not (actor is Player):
		return
	var tool_type: int = (actor as Player).hands.equipped_tool
	var local_hit: Vector3 = _surface.to_local(world_hit)
	var uv := Vector2(
		(local_hit.x / BOARD_WIDTH) + 0.5,
		0.5 - (local_hit.y / BOARD_HEIGHT)
	)
	if uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
		_has_prev_uv = false
		return

	if not _has_prev_uv:
		_prev_uv = uv
		_has_prev_uv = true

	var changed: bool = false
	if tool_type == ToolTypes.Type.MARKER:
		changed = canvas_sim.draw_segment(_prev_uv, uv, 4)
	elif tool_type == ToolTypes.Type.ERASER:
		changed = canvas_sim.erase_segment(_prev_uv, uv, 16, 0.55)

	if changed:
		_canvas_texture.update(canvas_sim.image)
	_prev_uv = uv


func _on_stroke_ended() -> void:
	_has_prev_uv = false


func _refresh_tutorial_text() -> void:
	var dev: int = InputDeviceTracker.current_device
	var jump_lbl: String = InputPromptFormatter.get_action_label(&"jump", dev)
	var crouch_lbl: String = InputPromptFormatter.get_action_label(&"crouch", dev)
	var interact_lbl: String = InputPromptFormatter.get_action_label(&"interact", dev)
	var hand_l_lbl: String = InputPromptFormatter.get_action_label(&"hand_left", dev)
	var hand_r_lbl: String = InputPromptFormatter.get_action_label(&"hand_right", dev)
	var drop_lbl: String = InputPromptFormatter.get_action_label(&"drop_tool", dev)

	_tutorial_label.text = "\n".join([
		tr("BOARD_TITLE"),
		"",
		tr("UI_HELP_MOVE"),
		tr("UI_HELP_LOOK"),
		tr("UI_HELP_JUMP") % jump_lbl,
		tr("UI_HELP_CROUCH") % crouch_lbl,
		tr("UI_HELP_INTERACT") % interact_lbl,
		tr("UI_HELP_HAND_LEFT") % hand_l_lbl,
		tr("UI_HELP_HAND_RIGHT") % hand_r_lbl,
		tr("UI_HELP_DROP_TOOL") % drop_lbl,
		tr("UI_HELP_BELT"),
		tr("UI_HELP_MOUSE"),
		"",
		tr("BOARD_HINT_MARKER"),
	])
