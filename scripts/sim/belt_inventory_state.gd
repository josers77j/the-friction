class_name BeltInventoryState
extends RefCounted

const MAX_TOOL_SLOTS: int = 4
const MAX_LUG_NUTS: int = 20

var slots: Array[int] = [
	ToolTypes.Type.NONE,
	ToolTypes.Type.NONE,
	ToolTypes.Type.NONE,
	ToolTypes.Type.NONE,
]
var slot_sources: Array[Node] = [null, null, null, null]
var lug_nuts: int = 0
