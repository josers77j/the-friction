class_name AirCompressor
extends Node3D

const MAX_HOSE_LENGTH: float = 6.5

@onready var _outlet_anchor: Node3D = $OutletAnchor
@onready var _hose_dock: Node3D = $HoseDock
@onready var _nozzle_visual: Node3D = $HoseDock/NozzleVisual
@onready var _attached_chuck_visual: Node3D = $HoseDock/NozzleVisual/AttachedChuckVisual
@onready var _nozzle_interactable: HoseNozzleInteractable = $HoseDock/NozzleInteractable
@onready var _hose_segments_root: Node3D = $HoseSegments

var attached_attachment: int = ToolTypes.HoseAttachment.NONE

var _attachment_source: Node = null
var _holder: Player = null
var _segments: Array[Node3D] = []


func _ready() -> void:
	_nozzle_interactable.compressor = self
	for child in _hose_segments_root.get_children():
		if child is Node3D:
			_segments.append(child as Node3D)
	_sync_dock_visuals()
	_update_hose_curve()


func _process(_delta: float) -> void:
	if _holder != null:
		if not is_instance_valid(_holder) or _holder.hands.equipped_tool != ToolTypes.Type.AIR_HOSE:
			return_to_rack()
		else:
			var tip_global: Vector3 = _holder.hands.get_hose_attach_global()
			if _outlet_anchor.global_position.distance_to(tip_global) > MAX_HOSE_LENGTH:
				var p: Player = _holder
				p.hands.drop_tool()
				UiEvents.emit_message_requested("MSG_HOSE_MAX_LENGTH", 2.2)
	_update_hose_curve()


func can_primary_nozzle(actor: Node) -> bool:
	return _holder == null and actor is Player


func get_primary_nozzle_prompt(actor: Node) -> String:
	if actor is Player:
		var hands: Hands = (actor as Player).hands
		if attached_attachment == ToolTypes.HoseAttachment.NONE and hands.equipped_tool == ToolTypes.Type.AIR_CHUCK:
			return "PROMPT_ATTACH_AIR_CHUCK"
	return "PROMPT_TAKE_HOSE"


func interact_primary_nozzle(actor: Node) -> void:
	if not (actor is Player) or _holder != null:
		return
	var player: Player = actor as Player
	if attached_attachment == ToolTypes.HoseAttachment.NONE and player.hands.equipped_tool == ToolTypes.Type.AIR_CHUCK:
		attach_from_player(player)
	else:
		pickup_hose(player)


func can_secondary_nozzle(actor: Node) -> bool:
	return _holder == null and attached_attachment != ToolTypes.HoseAttachment.NONE and actor is Player


func get_secondary_nozzle_prompt(_actor: Node) -> String:
	if attached_attachment == ToolTypes.HoseAttachment.AIR_CHUCK:
		return "PROMPT_DETACH_ATTACHMENT"
	return ""


func interact_secondary_nozzle(actor: Node) -> void:
	if actor is Player:
		detach_to_player(actor as Player)


func attach_from_player(player: Player) -> bool:
	if attached_attachment != ToolTypes.HoseAttachment.NONE:
		return false
	if player.hands.equipped_tool != ToolTypes.Type.AIR_CHUCK:
		return false
	_attachment_source = player.hands.get_equipped_source()
	player.hands.consume_equipped_tool()
	attached_attachment = ToolTypes.HoseAttachment.AIR_CHUCK
	_sync_dock_visuals()
	UiEvents.emit_message_requested("MSG_HOSE_ATTACHED", 1.8)
	return true


func detach_to_player(player: Player) -> bool:
	if attached_attachment == ToolTypes.HoseAttachment.NONE or _holder != null:
		return false
	var prev_att: int = attached_attachment
	var src: Node = _attachment_source
	attached_attachment = ToolTypes.HoseAttachment.NONE
	_attachment_source = null
	_sync_dock_visuals()
	if prev_att == ToolTypes.HoseAttachment.AIR_CHUCK:
		player.hands.equip_tool(ToolTypes.Type.AIR_CHUCK, src)
	UiEvents.emit_message_requested("MSG_HOSE_DETACHED", 1.8)
	return true


func pickup_hose(player: Player) -> void:
	_holder = player
	_nozzle_visual.visible = false
	_nozzle_interactable.enabled = false
	_nozzle_interactable.monitorable = false
	player.hands.equip_air_hose(self)


func return_to_rack() -> void:
	_holder = null
	_nozzle_visual.visible = true
	_nozzle_interactable.enabled = true
	_nozzle_interactable.monitorable = true
	_sync_dock_visuals()


func get_nozzle_highlight_targets() -> Array[Node]:
	return [_nozzle_visual] if _nozzle_visual != null else []


func _sync_dock_visuals() -> void:
	if _attached_chuck_visual != null:
		_attached_chuck_visual.visible = attached_attachment == ToolTypes.HoseAttachment.AIR_CHUCK


func _update_hose_curve() -> void:
	if _segments.is_empty():
		return
	var start_local: Vector3 = _outlet_anchor.position
	var end_local: Vector3 = _hose_dock.position
	if _holder != null and is_instance_valid(_holder):
		end_local = to_local(_holder.hands.get_hose_attach_global())

	var dist: float = start_local.distance_to(end_local)
	var slack: float = clampf(1.25 - dist * 0.16, 0.18, 1.15)
	var mid_local: Vector3 = (start_local + end_local) * 0.5
	mid_local.y = maxf(0.04, mid_local.y - slack)

	var count: int = _segments.size()
	for i in range(count):
		var t0: float = float(i) / float(count)
		var t1: float = float(i + 1) / float(count)
		var p0: Vector3 = _quad_bezier(start_local, mid_local, end_local, t0)
		var p1: Vector3 = _quad_bezier(start_local, mid_local, end_local, t1)
		_place_hose_segment(_segments[i], p0, p1)


func _quad_bezier(a: Vector3, b: Vector3, c: Vector3, t: float) -> Vector3:
	var inv: float = 1.0 - t
	return a * (inv * inv) + b * (2.0 * inv * t) + c * (t * t)


func _place_hose_segment(seg: Node3D, a: Vector3, b: Vector3) -> void:
	var diff: Vector3 = b - a
	var seg_len: float = diff.length()
	if seg_len < 0.001:
		return
	var y_axis: Vector3 = diff / seg_len
	var ref_vec: Vector3 = Vector3.FORWARD if absf(y_axis.dot(Vector3.FORWARD)) < 0.92 else Vector3.RIGHT
	var x_axis: Vector3 = y_axis.cross(ref_vec).normalized()
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()
	seg.position = (a + b) * 0.5
	seg.basis = Basis(x_axis, y_axis, z_axis).orthonormalized().scaled(Vector3(1.0, seg_len, 1.0))
