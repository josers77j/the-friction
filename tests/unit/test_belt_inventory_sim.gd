class_name TestBeltInventorySim
extends GdUnitTestSuite


func test_carry_class_and_belt_fit_rules() -> void:
	assert_bool(ToolTypes.fits_on_belt(ToolTypes.Type.LUG_WRENCH)).is_true()
	assert_bool(ToolTypes.fits_on_belt(ToolTypes.Type.HAMMER)).is_true()
	assert_bool(ToolTypes.fits_on_belt(ToolTypes.Type.OIL_CAN)).is_true()
	assert_bool(ToolTypes.fits_on_belt(ToolTypes.Type.MARKER)).is_true()
	assert_bool(ToolTypes.fits_on_belt(ToolTypes.Type.ERASER)).is_true()

	assert_bool(ToolTypes.fits_on_belt(ToolTypes.Type.HYDRAULIC_JACK)).is_false()
	assert_bool(ToolTypes.fits_on_belt(ToolTypes.Type.NONE)).is_false()
	assert_int(ToolTypes.carry_class(ToolTypes.Type.HYDRAULIC_JACK)).is_equal(ToolTypes.CarryClass.HANDS_ONLY)
	assert_int(ToolTypes.carry_class(ToolTypes.Type.LUG_NUTS)).is_equal(ToolTypes.CarryClass.POUCH_ITEM)


func test_store_up_to_limit_and_reject_full_or_large() -> void:
	var inv := BeltInventoryState.new()

	# Evaluación pura no muta estado
	var eval_res: Dictionary = BeltInventorySim.evaluate_store_tool(inv, ToolTypes.Type.LUG_WRENCH)
	assert_bool(bool(eval_res["ok"])).is_true()
	assert_int(int(eval_res["slot"])).is_equal(0)
	assert_int(inv.slots[0]).is_equal(ToolTypes.Type.NONE)

	# Objeto grande rechazado
	var jack_res: Dictionary = BeltInventorySim.evaluate_store_tool(inv, ToolTypes.Type.HYDRAULIC_JACK)
	assert_bool(bool(jack_res["ok"])).is_false()
	assert_str(String(jack_res["reason"])).is_equal("not_small")

	# Llenar los 4 huecos del cinturón
	var small_tools: Array[int] = [
		ToolTypes.Type.LUG_WRENCH,
		ToolTypes.Type.HAMMER,
		ToolTypes.Type.OIL_CAN,
		ToolTypes.Type.MARKER,
	]
	for i in range(small_tools.size()):
		var r: Dictionary = BeltInventorySim.evaluate_store_tool(inv, small_tools[i])
		assert_bool(bool(r["ok"])).is_true()
		BeltInventorySim.apply_store_tool(inv, int(r["slot"]), small_tools[i])

	assert_int(BeltInventorySim.count_stored_tools(inv)).is_equal(4)

	# 5ta herramienta rechazada por cinturón lleno
	var full_res: Dictionary = BeltInventorySim.evaluate_store_tool(inv, ToolTypes.Type.ERASER)
	assert_bool(bool(full_res["ok"])).is_false()
	assert_str(String(full_res["reason"])).is_equal("belt_full")


func test_take_swap_and_lug_nut_pouch_ops() -> void:
	var inv := BeltInventoryState.new()
	BeltInventorySim.apply_store_tool(inv, 0, ToolTypes.Type.LUG_WRENCH)

	# Con gato en mano (objeto grande) no permite intercambiar con el cinturón
	var heavy_res: Dictionary = BeltInventorySim.evaluate_take_from_slot(inv, 0, ToolTypes.Type.HYDRAULIC_JACK)
	assert_bool(bool(heavy_res["ok"])).is_false()
	assert_str(String(heavy_res["reason"])).is_equal("hands_full_heavy")

	# Intercambiar martillo en mano por llave en cinturón
	var swap_eval: Dictionary = BeltInventorySim.evaluate_take_from_slot(inv, 0, ToolTypes.Type.HAMMER)
	assert_bool(bool(swap_eval["ok"])).is_true()
	assert_bool(bool(swap_eval["swap_to_slot"])).is_true()
	var taken: Dictionary = BeltInventorySim.apply_take_from_slot(inv, 0, ToolTypes.Type.HAMMER, null)
	assert_int(int(taken["tool"])).is_equal(ToolTypes.Type.LUG_WRENCH)
	assert_int(inv.slots[0]).is_equal(ToolTypes.Type.HAMMER)

	# Sacar con mano vacía deja el hueco libre
	var taken2: Dictionary = BeltInventorySim.apply_take_from_slot(inv, 0, ToolTypes.Type.NONE, null)
	assert_int(int(taken2["tool"])).is_equal(ToolTypes.Type.HAMMER)
	assert_int(inv.slots[0]).is_equal(ToolTypes.Type.NONE)

	# Bolsillo de birlos (límite superior y consumo)
	inv.lug_nuts = BeltInventorySim.evaluate_add_lug_nuts(inv, 5)
	assert_int(inv.lug_nuts).is_equal(5)
	inv.lug_nuts = BeltInventorySim.evaluate_add_lug_nuts(inv, 100)
	assert_int(inv.lug_nuts).is_equal(BeltInventoryState.MAX_LUG_NUTS)
	var cons: Dictionary = BeltInventorySim.evaluate_consume_lug_nut(inv)
	assert_bool(bool(cons["ok"])).is_true()
	assert_int(int(cons["next_count"])).is_equal(BeltInventoryState.MAX_LUG_NUTS - 1)
