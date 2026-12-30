class_name BeltInventorySim
extends RefCounted


static func find_first_empty_slot(state: BeltInventoryState) -> int:
	for i in range(state.slots.size()):
		if state.slots[i] == ToolTypes.Type.NONE:
			return i
	return -1


static func count_stored_tools(state: BeltInventoryState) -> int:
	var count: int = 0
	for tool_type in state.slots:
		if tool_type != ToolTypes.Type.NONE:
			count += 1
	return count


static func can_store_tool(state: BeltInventoryState, tool_type: int) -> bool:
	return ToolTypes.fits_on_belt(tool_type) and find_first_empty_slot(state) != -1


static func evaluate_store_tool(
	state: BeltInventoryState,
	tool_type: int,
	preferred_slot: int = -1
) -> Dictionary:
	if tool_type == ToolTypes.Type.LUG_NUTS:
		return {"ok": true, "slot": -1, "reason": "pouch_return"}
	if not ToolTypes.fits_on_belt(tool_type):
		return {"ok": false, "slot": -1, "reason": "not_small"}
	if preferred_slot >= 0 and preferred_slot < state.slots.size():
		if state.slots[preferred_slot] == ToolTypes.Type.NONE:
			return {"ok": true, "slot": preferred_slot, "reason": "ok"}
	var empty_idx: int = find_first_empty_slot(state)
	if empty_idx == -1:
		return {"ok": false, "slot": -1, "reason": "belt_full"}
	return {"ok": true, "slot": empty_idx, "reason": "ok"}


static func apply_store_tool(
	state: BeltInventoryState,
	slot: int,
	tool_type: int,
	source: Node = null
) -> void:
	if slot >= 0 and slot < state.slots.size():
		state.slots[slot] = tool_type
		state.slot_sources[slot] = source


static func evaluate_take_from_slot(
	state: BeltInventoryState,
	slot: int,
	current_hand_tool: int
) -> Dictionary:
	if slot < 0 or slot >= state.slots.size() or state.slots[slot] == ToolTypes.Type.NONE:
		return {
			"ok": false,
			"taken_tool": ToolTypes.Type.NONE,
			"swap_to_slot": false,
			"reason": "empty_slot",
		}
	if ToolTypes.carry_class(current_hand_tool) == ToolTypes.CarryClass.HANDS_ONLY:
		return {
			"ok": false,
			"taken_tool": ToolTypes.Type.NONE,
			"swap_to_slot": false,
			"reason": "hands_full_heavy",
		}
	return {
		"ok": true,
		"taken_tool": state.slots[slot],
		"swap_to_slot": ToolTypes.fits_on_belt(current_hand_tool),
		"reason": "ok",
	}


static func apply_take_from_slot(
	state: BeltInventoryState,
	slot: int,
	hand_tool: int,
	hand_source: Node
) -> Dictionary:
	if slot < 0 or slot >= state.slots.size():
		return {"tool": ToolTypes.Type.NONE, "source": null}
	var taken_tool: int = state.slots[slot]
	var taken_source: Node = state.slot_sources[slot]
	if ToolTypes.fits_on_belt(hand_tool):
		state.slots[slot] = hand_tool
		state.slot_sources[slot] = hand_source
	else:
		state.slots[slot] = ToolTypes.Type.NONE
		state.slot_sources[slot] = null
	return {"tool": taken_tool, "source": taken_source}


static func evaluate_add_lug_nuts(state: BeltInventoryState, amount: int) -> int:
	return clampi(state.lug_nuts + amount, 0, BeltInventoryState.MAX_LUG_NUTS)


static func evaluate_consume_lug_nut(state: BeltInventoryState) -> Dictionary:
	if state.lug_nuts <= 0:
		return {"ok": false, "next_count": 0}
	return {"ok": true, "next_count": state.lug_nuts - 1}
