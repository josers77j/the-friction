class_name ToolTypes
extends RefCounted

enum Type {
	NONE,
	LUG_WRENCH,
	HAMMER,
	OIL_CAN,
	HYDRAULIC_JACK,
	MARKER,
	ERASER,
	LUG_NUTS,
	AIR_CHUCK,
	PSI_GAUGE,
	AIR_HOSE,
	PLIERS,
	REAMER,
	PLUG_TOOL,
}

enum CarryClass {
	NONE,
	BELT_TOOL,
	HANDS_ONLY,
	POUCH_ITEM,
}

enum HoseAttachment {
	NONE,
	AIR_CHUCK,
}


static func carry_class(tool_type: int) -> int:
	match tool_type:
		Type.LUG_WRENCH, Type.HAMMER, Type.OIL_CAN, Type.MARKER, Type.ERASER, Type.AIR_CHUCK, Type.PSI_GAUGE, Type.PLIERS, Type.REAMER, Type.PLUG_TOOL:
			return CarryClass.BELT_TOOL
		Type.HYDRAULIC_JACK, Type.AIR_HOSE:
			return CarryClass.HANDS_ONLY
		Type.LUG_NUTS:
			return CarryClass.POUCH_ITEM
		_:
			return CarryClass.NONE


static func fits_on_belt(tool_type: int) -> bool:
	return carry_class(tool_type) == CarryClass.BELT_TOOL


static func is_two_handed(tool_type: int) -> bool:
	return tool_type == Type.HYDRAULIC_JACK


static func belt_take_prompt_key(tool_type: int) -> String:
	match tool_type:
		Type.LUG_WRENCH:
			return "PROMPT_BELT_TAKE_WRENCH"
		Type.HAMMER:
			return "PROMPT_BELT_TAKE_HAMMER"
		Type.OIL_CAN:
			return "PROMPT_BELT_TAKE_OIL"
		Type.MARKER:
			return "PROMPT_BELT_TAKE_MARKER"
		Type.ERASER:
			return "PROMPT_BELT_TAKE_ERASER"
		Type.LUG_NUTS:
			return "PROMPT_BELT_TAKE_LUG_NUTS"
		Type.AIR_CHUCK:
			return "PROMPT_BELT_TAKE_AIR_CHUCK"
		Type.PSI_GAUGE:
			return "PROMPT_BELT_TAKE_PSI_GAUGE"
		Type.PLIERS:
			return "PROMPT_BELT_TAKE_PLIERS"
		Type.REAMER:
			return "PROMPT_BELT_TAKE_REAMER"
		Type.PLUG_TOOL:
			return "PROMPT_BELT_TAKE_PLUG_TOOL"
		_:
			return ""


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
		Type.MARKER:
			return "TOOL_MARKER"
		Type.ERASER:
			return "TOOL_ERASER"
		Type.LUG_NUTS:
			return "TOOL_LUG_NUTS"
		Type.AIR_CHUCK:
			return "TOOL_AIR_CHUCK"
		Type.PSI_GAUGE:
			return "TOOL_PSI_GAUGE"
		Type.AIR_HOSE:
			return "TOOL_AIR_HOSE"
		Type.PLIERS:
			return "TOOL_PLIERS"
		Type.REAMER:
			return "TOOL_REAMER"
		Type.PLUG_TOOL:
			return "TOOL_PLUG_TOOL"
		_:
			return "TOOL_NONE"


static func icon_path(tool_type: int) -> String:
	match tool_type:
		Type.LUG_WRENCH:
			return "res://assets/icons/icon_wrench.svg"
		Type.HAMMER:
			return "res://assets/icons/icon_hammer.svg"
		Type.OIL_CAN:
			return "res://assets/icons/icon_oil_can.svg"
		Type.MARKER:
			return "res://assets/icons/icon_marker.svg"
		Type.ERASER:
			return "res://assets/icons/icon_eraser.svg"
		Type.AIR_CHUCK:
			return "res://assets/icons/icon_air_chuck.svg"
		Type.PSI_GAUGE:
			return "res://assets/icons/icon_psi_gauge.svg"
		Type.PLIERS:
			return "res://assets/icons/icon_pliers.svg"
		Type.REAMER:
			return "res://assets/icons/icon_reamer.svg"
		Type.PLUG_TOOL:
			return "res://assets/icons/icon_plug_tool.svg"
		_:
			return "res://assets/icons/icon_hand.svg"
