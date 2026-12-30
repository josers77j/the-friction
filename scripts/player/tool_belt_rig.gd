class_name ToolBeltRig
extends Node3D

const MAT_BELT_LEATHER: Material = preload("res://data/materials/mat_belt_leather.tres")
const MAT_BELT_HIGHLIGHT: Material = preload("res://data/materials/mat_belt_highlight.tres")

const LOOK_OFFER_PITCH_DEG: float = -66.0
const LOOK_INTERACT_PITCH_DEG: float = -70.0

@onready var _slot_roots: Array[Node3D] = [
	$Slot0,
	$Slot1,
	$Slot2,
	$Slot3,
]
@onready var _slot_loops: Array[MeshInstance3D] = [
	$Slot0/LoopMesh,
	$Slot1/LoopMesh,
	$Slot2/LoopMesh,
	$Slot3/LoopMesh,
]
@onready var _slot_visuals: Array[Node3D] = [
	$Slot0/ToolVisuals,
	$Slot1/ToolVisuals,
	$Slot2/ToolVisuals,
	$Slot3/ToolVisuals,
]
@onready var _slot_interactables: Array[BeltSlotInteractable] = [
	$Slot0/Interactable,
	$Slot1/Interactable,
	$Slot2/Interactable,
	$Slot3/Interactable,
]

@onready var _lug_pouch: Node3D = $LugPouch
@onready var _pouch_trim: MeshInstance3D = $LugPouch/PouchTrimMesh
@onready var _pouch_nuts_visual: Node3D = $LugPouch/PouchNutsVisual
@onready var _pouch_count_label: Label3D = $LugPouch/PouchCountLabel
@onready var _pouch_interactable: BeltSlotInteractable = $LugPouch/PouchInteractable
@onready var _hover_label: Label3D = $HoverLabel3D

var _player: Player = null
var is_looking_down_at_belt: bool = false
var active_offer_slot: int = -1
var focused_slot_index: int = -99


func setup(player: Player) -> void:
	_player = player
	for slot_int in _slot_interactables:
		slot_int.belt_rig = self
	_pouch_interactable.belt_rig = self
	refresh_visuals()


func sync_with_player(_neck_y: float, pitch_rad: float, is_seated_intro: bool) -> void:
	if is_seated_intro or _player == null:
		visible = false
		is_looking_down_at_belt = false
		active_offer_slot = -1
		focused_slot_index = -99
		if _hover_label != null:
			_hover_label.visible = false
		for slot_int in _slot_interactables:
			slot_int.enabled = false
			slot_int.monitorable = false
		_pouch_interactable.enabled = false
		_pouch_interactable.monitorable = false
		return

	visible = true
	var pitch_deg: float = rad_to_deg(pitch_rad)
	var hands: Hands = _player.hands
	var holding_tire: bool = hands.has_tire()
	var equipped: int = hands.equipped_tool
	var holding_large: bool = ToolTypes.carry_class(equipped) == ToolTypes.CarryClass.HANDS_ONLY

	var can_offer_small: bool = BeltInventorySim.can_store_tool(hands.belt_inventory, equipped)
	var can_offer_pouch: bool = equipped == ToolTypes.Type.LUG_NUTS

	if pitch_deg <= LOOK_OFFER_PITCH_DEG and not holding_tire and not holding_large:
		if can_offer_small:
			active_offer_slot = BeltInventorySim.find_first_empty_slot(hands.belt_inventory)
		elif can_offer_pouch:
			active_offer_slot = -2
		else:
			active_offer_slot = -1
	else:
		active_offer_slot = -1

	is_looking_down_at_belt = (pitch_deg <= LOOK_INTERACT_PITCH_DEG) and not holding_tire and not holding_large

	focused_slot_index = -99
	var focused_node: Interactable = _player.interaction_detector.focused if _player.interaction_detector != null else null
	if is_looking_down_at_belt and focused_node is BeltSlotInteractable:
		var bsi: BeltSlotInteractable = focused_node as BeltSlotInteractable
		focused_slot_index = -2 if bsi.is_lug_pouch else bsi.slot_index
		var p_key: String = bsi.get_prompt_key(_player)
		var label_text: String = InputPromptFormatter.format_prompt(p_key, bsi.action_name, InputDeviceTracker.current_device)
		if not label_text.is_empty():
			_hover_label.text = label_text
			_hover_label.visible = true
			if bsi.is_lug_pouch:
				_hover_label.position = _lug_pouch.position + Vector3(0.0, 0.105, -0.02)
			elif bsi.slot_index >= 0 and bsi.slot_index < _slot_roots.size():
				_hover_label.position = _slot_roots[bsi.slot_index].position + Vector3(0.0, 0.095, -0.02)
		else:
			_hover_label.visible = false
	else:
		_hover_label.visible = false

	for i in range(_slot_interactables.size()):
		var slot_has_tool: bool = hands.belt_inventory.slots[i] != ToolTypes.Type.NONE
		var slot_can_accept: bool = (not slot_has_tool) and ToolTypes.fits_on_belt(equipped)
		var active: bool = is_looking_down_at_belt and (slot_has_tool or slot_can_accept)
		_slot_interactables[i].enabled = active
		_slot_interactables[i].monitorable = active
		var is_hl: bool = (active_offer_slot == i) or (focused_slot_index == i)
		_slot_loops[i].set_surface_override_material(
			0,
			MAT_BELT_HIGHLIGHT if is_hl else MAT_BELT_LEATHER
		)
		var pop: bool = focused_slot_index == i and slot_has_tool
		_slot_visuals[i].scale = Vector3.ONE * (1.18 if pop else 1.0)
		_slot_visuals[i].position.y = -0.012 if pop else -0.03

	var pouch_active: bool = is_looking_down_at_belt and (
		hands.belt_inventory.lug_nuts > 0 or equipped == ToolTypes.Type.LUG_NUTS
	)
	_pouch_interactable.enabled = pouch_active
	_pouch_interactable.monitorable = pouch_active
	var pouch_hl: bool = (active_offer_slot == -2) or (focused_slot_index == -2)
	_pouch_trim.set_surface_override_material(
		0,
		MAT_BELT_HIGHLIGHT if pouch_hl else MAT_BELT_LEATHER
	)


func get_offer_slot_x() -> float:
	if active_offer_slot >= 0 and active_offer_slot < _slot_roots.size():
		return _slot_roots[active_offer_slot].position.x
	return 0.0


func get_offer_slot_global_pos() -> Vector3:
	if active_offer_slot >= 0 and active_offer_slot < _slot_roots.size():
		return _slot_roots[active_offer_slot].global_position
	if active_offer_slot == -2 and _pouch_interactable != null:
		return _pouch_interactable.global_position
	return global_position


func get_slot_interactables() -> Array[BeltSlotInteractable]:
	var result: Array[BeltSlotInteractable] = []
	for slot_int in _slot_interactables:
		result.append(slot_int)
	result.append(_pouch_interactable)
	return result


func get_pouch_label_text() -> String:
	return _pouch_count_label.text if _pouch_count_label != null else ""


func is_hover_label_visible() -> bool:
	return _hover_label != null and _hover_label.visible


func get_hover_label_text() -> String:
	return _hover_label.text if _hover_label != null else ""


func get_slot_highlight_targets(slot_index: int, is_lug_pouch: bool) -> Array[Node]:
	if is_lug_pouch:
		return [_lug_pouch] if _lug_pouch != null else []
	if slot_index >= 0 and slot_index < _slot_visuals.size():
		return [_slot_visuals[slot_index]]
	return []


func refresh_visuals() -> void:
	if _player == null or not is_node_ready():
		return
	var inv: BeltInventoryState = _player.hands.belt_inventory
	for i in range(_slot_visuals.size()):
		var stored: int = inv.slots[i]
		var vis: Node3D = _slot_visuals[i]
		vis.get_node("LugWrench").visible = stored == ToolTypes.Type.LUG_WRENCH
		vis.get_node("Hammer").visible = stored == ToolTypes.Type.HAMMER
		vis.get_node("OilCan").visible = stored == ToolTypes.Type.OIL_CAN
		vis.get_node("Marker").visible = stored == ToolTypes.Type.MARKER
		vis.get_node("Eraser").visible = stored == ToolTypes.Type.ERASER
		vis.get_node("AirChuck").visible = stored == ToolTypes.Type.AIR_CHUCK
		vis.get_node("PsiGauge").visible = stored == ToolTypes.Type.PSI_GAUGE
		if vis.has_node("Pliers"):
			vis.get_node("Pliers").visible = stored == ToolTypes.Type.PLIERS
		if vis.has_node("Reamer"):
			vis.get_node("Reamer").visible = stored == ToolTypes.Type.REAMER
		if vis.has_node("PlugTool"):
			vis.get_node("PlugTool").visible = stored == ToolTypes.Type.PLUG_TOOL

	_pouch_nuts_visual.visible = inv.lug_nuts > 0
	_pouch_count_label.text = str(inv.lug_nuts)


func can_interact_slot(actor: Node, slot_index: int, is_lug_pouch: bool) -> bool:
	if not (actor is Player) or not is_looking_down_at_belt:
		return false
	var hands: Hands = (actor as Player).hands
	if hands.has_tire() or ToolTypes.carry_class(hands.equipped_tool) == ToolTypes.CarryClass.HANDS_ONLY:
		return false

	if is_lug_pouch:
		return hands.equipped_tool == ToolTypes.Type.LUG_NUTS or hands.belt_inventory.lug_nuts > 0

	if slot_index < 0 or slot_index >= hands.belt_inventory.slots.size():
		return false
	var stored: int = hands.belt_inventory.slots[slot_index]
	if stored != ToolTypes.Type.NONE:
		return true
	return ToolTypes.fits_on_belt(hands.equipped_tool)


func get_slot_prompt_key(actor: Node, slot_index: int, is_lug_pouch: bool) -> String:
	if not (actor is Player):
		return ""
	var hands: Hands = (actor as Player).hands
	if is_lug_pouch:
		if hands.equipped_tool == ToolTypes.Type.LUG_NUTS:
			return "PROMPT_BELT_STORE_LUG_NUTS"
		if hands.belt_inventory.lug_nuts > 0:
			return "PROMPT_BELT_TAKE_LUG_NUTS"
		return ""

	if slot_index < 0 or slot_index >= hands.belt_inventory.slots.size():
		return ""
	var stored: int = hands.belt_inventory.slots[slot_index]
	if stored != ToolTypes.Type.NONE:
		return ToolTypes.belt_take_prompt_key(stored)
	if ToolTypes.fits_on_belt(hands.equipped_tool):
		return "PROMPT_BELT_STORE_TOOL"
	return ""


func interact_slot(actor: Node, slot_index: int, is_lug_pouch: bool) -> void:
	if not (actor is Player):
		return
	var hands: Hands = (actor as Player).hands
	if is_lug_pouch:
		if hands.equipped_tool == ToolTypes.Type.LUG_NUTS:
			hands.stow_lug_nuts_in_pouch()
		else:
			hands.equip_lug_nuts_from_pouch()
	else:
		if slot_index >= 0 and slot_index < hands.belt_inventory.slots.size():
			if hands.belt_inventory.slots[slot_index] == ToolTypes.Type.NONE:
				hands.stow_tool_in_belt(slot_index)
			else:
				hands.take_tool_from_belt(slot_index)
	refresh_visuals()
