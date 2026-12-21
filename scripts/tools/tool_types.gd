class_name ToolTypes
extends RefCounted

enum Type {
	NONE,
	LUG_WRENCH,
	HAMMER,
	OIL_CAN,
	HYDRAULIC_JACK,
}


static func name_key(tool_type: int) -> String:
	match tool_type:
		Type.LUG_WRENCH:
			return "TOOL_LUG_WRENCH"
		Type.HAMMER:
			return "TOOL_HAMMER"
		Type.OIL_CAN:
			return "TOOL_OIL_CAN"
		Type.HYDRAULIC_JACK:
			return "TOOL_HYDRAULIC_JACK"
		_:
			return "TOOL_NONE"
