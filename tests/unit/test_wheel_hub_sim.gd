class_name TestWheelHubSim
extends GdUnitTestSuite

var _balance: WheelRemovalBalance


func before_test() -> void:
	_balance = load("res://data/balance/wheel_removal_balance.tres") as WheelRemovalBalance


func test_evaluate_is_pure_and_does_not_mutate_hub() -> void:
	var hub := WheelHubState.new()
	hub.lug_nuts_remaining = 5
	hub.seized_resistance = 100.0

	var res: WheelHubStepResult = WheelHubSim.evaluate(hub, WheelHubSim.ActionKind.REMOVE_LUG, true, _balance)

	assert_int(hub.lug_nuts_remaining).is_equal(5)
	assert_int(res.next_lug_nuts).is_equal(4)
	assert_int(res.outcome).is_equal(WheelHubSim.Outcome.LUG_REMOVED)

	WheelHubSim.apply(hub, res)
	assert_int(hub.lug_nuts_remaining).is_equal(4)


func test_removing_all_lugs_without_lifting_is_allowed_but_held_by_weight() -> void:
	var hub := WheelHubState.new()
	hub.lug_nuts_remaining = 1
	hub.seized_resistance = 0.0

	var res: WheelHubStepResult = WheelHubSim.evaluate(hub, WheelHubSim.ActionKind.REMOVE_LUG, false, _balance)
	WheelHubSim.apply(hub, res)

	assert_int(hub.lug_nuts_remaining).is_equal(0)
	assert_bool(hub.detached).is_false()
	assert_int(res.outcome).is_equal(WheelHubSim.Outcome.HELD_BY_CAR_WEIGHT)
	assert_str(res.note_key).is_equal("MSG_CAR_WEIGHT_HOLDING_WHEEL")


func test_unseized_wheel_detaches_on_last_lug_when_raised() -> void:
	var hub := WheelHubState.new()
	hub.lug_nuts_remaining = 1
	hub.seized_resistance = 0.0

	var res: WheelHubStepResult = WheelHubSim.evaluate(hub, WheelHubSim.ActionKind.REMOVE_LUG, true, _balance)
	WheelHubSim.apply(hub, res)

	assert_bool(hub.detached).is_true()
	assert_int(res.outcome).is_equal(WheelHubSim.Outcome.DETACHED)


func test_seized_wheel_kicks_vs_hammer_vs_oil_plus_hammer() -> void:
	# 1. Solo patadas
	var hub_kick := WheelHubState.new()
	hub_kick.lug_nuts_remaining = 0
	hub_kick.seized_resistance = 100.0
	var kicks: int = 0
	while not hub_kick.detached and kicks < 20:
		var r: WheelHubStepResult = WheelHubSim.evaluate(hub_kick, WheelHubSim.ActionKind.KICK, true, _balance)
		WheelHubSim.apply(hub_kick, r)
		kicks += 1
	assert_bool(hub_kick.detached).is_true()

	# 2. Solo martillo
	var hub_hammer := WheelHubState.new()
	hub_hammer.lug_nuts_remaining = 0
	hub_hammer.seized_resistance = 100.0
	var hammer_hits: int = 0
	while not hub_hammer.detached and hammer_hits < 20:
		var r2: WheelHubStepResult = WheelHubSim.evaluate(hub_hammer, WheelHubSim.ActionKind.HAMMER, true, _balance)
		WheelHubSim.apply(hub_hammer, r2)
		hammer_hits += 1
	assert_bool(hub_hammer.detached).is_true()
	assert_int(hammer_hits).is_less(kicks)

	# 3. Aceite + martillo (aún menos golpes)
	var hub_oiled := WheelHubState.new()
	hub_oiled.lug_nuts_remaining = 0
	hub_oiled.seized_resistance = 100.0
	var r_oil: WheelHubStepResult = WheelHubSim.evaluate(hub_oiled, WheelHubSim.ActionKind.APPLY_OIL, true, _balance)
	WheelHubSim.apply(hub_oiled, r_oil)
	assert_bool(hub_oiled.lubricated).is_true()
	assert_float(hub_oiled.seized_resistance).is_less(100.0)

	var oiled_hits: int = 0
	while not hub_oiled.detached and oiled_hits < 20:
		var r3: WheelHubStepResult = WheelHubSim.evaluate(hub_oiled, WheelHubSim.ActionKind.HAMMER, true, _balance)
		WheelHubSim.apply(hub_oiled, r3)
		oiled_hits += 1
	assert_bool(hub_oiled.detached).is_true()
	assert_int(oiled_hits).is_less(hammer_hits)


func test_bolt_alignment_and_two_step_lug_install() -> void:
	# 5 espárragos cada 72°
	assert_bool(WheelHubSim.is_bolt_pattern_aligned(deg_to_rad(0.0))).is_true()
	assert_bool(WheelHubSim.is_bolt_pattern_aligned(deg_to_rad(72.0))).is_true()
	assert_bool(WheelHubSim.is_bolt_pattern_aligned(deg_to_rad(140.0))).is_true()
	assert_bool(WheelHubSim.is_bolt_pattern_aligned(deg_to_rad(36.0))).is_false()

	# Rueda recién encajada (0 birlos): poner a mano -> quedan flojos -> apretar con llave
	var hub := WheelHubState.new()
	hub.detached = false
	hub.lug_nuts_remaining = 0
	hub.lug_nuts_tightened = 0

	var r_place: WheelHubStepResult = WheelHubSim.evaluate(hub, WheelHubSim.ActionKind.PLACE_LUG_HAND, true, _balance)
	assert_int(r_place.outcome).is_equal(WheelHubSim.Outcome.LUG_PLACED_LOOSE)
	assert_bool(r_place.consumed_lug_nut).is_true()
	WheelHubSim.apply(hub, r_place)
	assert_int(hub.lug_nuts_remaining).is_equal(1)
	assert_int(hub.lug_nuts_tightened).is_equal(0)

	var r_tight: WheelHubStepResult = WheelHubSim.evaluate(hub, WheelHubSim.ActionKind.TIGHTEN_LUG, true, _balance)
	assert_int(r_tight.outcome).is_equal(WheelHubSim.Outcome.LUG_TIGHTENED)
	WheelHubSim.apply(hub, r_tight)
	assert_int(hub.lug_nuts_remaining).is_equal(1)
	assert_int(hub.lug_nuts_tightened).is_equal(1)


func test_individual_lug_slot_remove_place_and_tighten() -> void:
	var hub := WheelHubState.new()
	hub.seized_resistance = 100.0

	# Quitar específicamente el birlo #2 (los demás permanecen TIGHT)
	var r_rem: WheelHubStepResult = WheelHubSim.evaluate_slot(hub, 2, WheelHubSim.ActionKind.REMOVE_LUG, true, _balance)
	assert_int(r_rem.outcome).is_equal(WheelHubSim.Outcome.LUG_REMOVED)
	WheelHubSim.apply_slot(hub, 2, WheelHubSim.ActionKind.REMOVE_LUG, r_rem)
	assert_int(hub.lug_states[2]).is_equal(WheelHubState.LugState.MISSING)
	assert_int(hub.lug_states[0]).is_equal(WheelHubState.LugState.TIGHT)
	assert_int(hub.lug_nuts_remaining).is_equal(4)

	# Colocar birlo a mano en el slot #2 -> LOOSE
	var r_put: WheelHubStepResult = WheelHubSim.evaluate_slot(hub, 2, WheelHubSim.ActionKind.PLACE_LUG_HAND, true, _balance)
	assert_int(r_put.outcome).is_equal(WheelHubSim.Outcome.LUG_PLACED_LOOSE)
	WheelHubSim.apply_slot(hub, 2, WheelHubSim.ActionKind.PLACE_LUG_HAND, r_put)
	assert_int(hub.lug_states[2]).is_equal(WheelHubState.LugState.LOOSE)
	assert_int(hub.lug_nuts_remaining).is_equal(5)
	assert_int(hub.lug_nuts_tightened).is_equal(4)

	# Apretar slot #2 -> TIGHT
	var r_t: WheelHubStepResult = WheelHubSim.evaluate_slot(hub, 2, WheelHubSim.ActionKind.TIGHTEN_LUG, true, _balance)
	WheelHubSim.apply_slot(hub, 2, WheelHubSim.ActionKind.TIGHTEN_LUG, r_t)
	assert_int(hub.lug_states[2]).is_equal(WheelHubState.LugState.TIGHT)
	assert_int(hub.lug_nuts_tightened).is_equal(5)


func test_two_axis_mount_alignment_and_non_lug_apply_preserves_slot_order() -> void:
	var hub_axle := Vector3(1.0, 0.14, 0.0).normalized() # simulando 8° de inclinación del gato
	# De perfil (90°) -> WRONG_FACE_SIDEWAYS
	assert_int(WheelHubSim.evaluate_mount_alignment(Vector3(0.0, 0.0, 1.0), hub_axle, 0.0)).is_equal(
		WheelHubSim.MountAlignStatus.WRONG_FACE_SIDEWAYS
	)
	# Al revés (180°) -> WRONG_FACE_BACKWARDS
	assert_int(WheelHubSim.evaluate_mount_alignment(Vector3(-1.0, 0.0, 0.0), hub_axle, 0.0)).is_equal(
		WheelHubSim.MountAlignStatus.WRONG_FACE_BACKWARDS
	)
	# Cara bien orientada pero hoyos desalineados (36°) -> HOLES_MISALIGNED
	assert_int(WheelHubSim.evaluate_mount_alignment(Vector3(1.0, 0.0, 0.0), hub_axle, deg_to_rad(36.0))).is_equal(
		WheelHubSim.MountAlignStatus.HOLES_MISALIGNED
	)
	# Cara y hoyos alineados -> READY
	assert_int(WheelHubSim.evaluate_mount_alignment(Vector3(1.0, 0.0, 0.0), hub_axle, deg_to_rad(72.0))).is_equal(
		WheelHubSim.MountAlignStatus.READY
	)

	# Quitar birlos fuera de orden (#2 y #4) y luego aplicar aceite/martillo NO debe reordenar lug_states
	var hub := WheelHubState.new()
	hub.seized_resistance = 100.0
	var r2: WheelHubStepResult = WheelHubSim.evaluate_slot(hub, 2, WheelHubSim.ActionKind.REMOVE_LUG, true, _balance)
	WheelHubSim.apply_slot(hub, 2, WheelHubSim.ActionKind.REMOVE_LUG, r2)
	var r4: WheelHubStepResult = WheelHubSim.evaluate_slot(hub, 4, WheelHubSim.ActionKind.REMOVE_LUG, true, _balance)
	WheelHubSim.apply_slot(hub, 4, WheelHubSim.ActionKind.REMOVE_LUG, r4)

	var r_oil: WheelHubStepResult = WheelHubSim.evaluate(hub, WheelHubSim.ActionKind.APPLY_OIL, true, _balance)
	WheelHubSim.apply(hub, r_oil)
	var r_ham: WheelHubStepResult = WheelHubSim.evaluate(hub, WheelHubSim.ActionKind.HAMMER, true, _balance)
	WheelHubSim.apply(hub, r_ham)

	assert_int(hub.lug_states[0]).is_equal(WheelHubState.LugState.TIGHT)
	assert_int(hub.lug_states[1]).is_equal(WheelHubState.LugState.TIGHT)
	assert_int(hub.lug_states[2]).is_equal(WheelHubState.LugState.MISSING)
	assert_int(hub.lug_states[3]).is_equal(WheelHubState.LugState.TIGHT)
	assert_int(hub.lug_states[4]).is_equal(WheelHubState.LugState.MISSING)


func test_magnetic_snap_phases_and_auto_mount_window() -> void:
	var hub_axle := Vector3(1.0, 0.1, 0.0).normalized()
	var good_axle := Vector3(1.0, 0.0, 0.0)
	var sideways_axle := Vector3(0.0, 0.0, 1.0)
	var backwards_axle := Vector3(-1.0, 0.0, 0.0)

	# Fuera de rango o coche sin levantar -> OUT_OF_RANGE
	var r_far: Dictionary = WheelHubSim.evaluate_magnetic_snap(
		Vector3(-1.5, 0.0, 0.0), Vector3(-1.5, 0.0, 0.0), good_axle, hub_axle, 0.0, true, true, true
	)
	assert_int(int(r_far["phase"])).is_equal(WheelHubSim.MagnetPhase.OUT_OF_RANGE)

	var r_unraised: Dictionary = WheelHubSim.evaluate_magnetic_snap(
		Vector3(-0.3, 0.0, 0.0), Vector3(-0.18, 0.0, 0.0), good_axle, hub_axle, 0.0, true, false, true
	)
	assert_int(int(r_unraised["phase"])).is_equal(WheelHubSim.MagnetPhase.OUT_OF_RANGE)

	# Detrás del buje (lado interior del auto x > 0.22) -> OUT_OF_RANGE
	var r_behind: Dictionary = WheelHubSim.evaluate_magnetic_snap(
		Vector3(0.4, 0.0, 0.0), Vector3(0.4, 0.0, 0.0), good_axle, hub_axle, 0.0, true, true, true
	)
	assert_int(int(r_behind["phase"])).is_equal(WheelHubSim.MagnetPhase.OUT_OF_RANGE)

	# Cerca pero de perfil o al revés -> HINT_WRONG_FACE
	var r_side: Dictionary = WheelHubSim.evaluate_magnetic_snap(
		Vector3(-0.35, 0.0, 0.0), Vector3(-0.35, 0.0, 0.0), sideways_axle, hub_axle, 0.0, true, true, true
	)
	assert_int(int(r_side["phase"])).is_equal(WheelHubSim.MagnetPhase.HINT_WRONG_FACE)
	assert_int(int(r_side["align_status"])).is_equal(WheelHubSim.MountAlignStatus.WRONG_FACE_SIDEWAYS)

	var r_back: Dictionary = WheelHubSim.evaluate_magnetic_snap(
		Vector3(-0.35, 0.0, 0.0), Vector3(-0.35, 0.0, 0.0), backwards_axle, hub_axle, 0.0, true, true, true
	)
	assert_int(int(r_back["phase"])).is_equal(WheelHubSim.MagnetPhase.HINT_WRONG_FACE)
	assert_int(int(r_back["align_status"])).is_equal(WheelHubSim.MountAlignStatus.WRONG_FACE_BACKWARDS)

	# Entre MAGNET_ENGAGE_RANGE (0.42) y MAGNET_HINT_RANGE (0.68) bien encarada -> HINT_APPROACH
	var r_approach: Dictionary = WheelHubSim.evaluate_magnetic_snap(
		Vector3(-0.55, 0.0, 0.0), Vector3(-0.55, 0.0, 0.0), good_axle, hub_axle, 0.0, true, true, true
	)
	assert_int(int(r_approach["phase"])).is_equal(WheelHubSim.MagnetPhase.HINT_APPROACH)

	# En rango magnético (<= 0.42) con hoyos desalineados -> MAGNET_HOVER_ALIGN_HOLES
	var r_hover: Dictionary = WheelHubSim.evaluate_magnetic_snap(
		Vector3(-0.35, 0.0, 0.0), Vector3(-0.19, 0.0, 0.0), good_axle, hub_axle, deg_to_rad(36.0), true, true, true
	)
	assert_int(int(r_hover["phase"])).is_equal(WheelHubSim.MagnetPhase.MAGNET_HOVER_ALIGN_HOLES)
	assert_int(int(r_hover["align_status"])).is_equal(WheelHubSim.MountAlignStatus.HOLES_MISALIGNED)

	# En rango magnético, hoyos alineados pero aún lejos del punto de encaje -> MAGNET_HOVER_ALIGN_HOLES (deslizando)
	var r_glide: Dictionary = WheelHubSim.evaluate_magnetic_snap(
		Vector3(-0.38, 0.0, 0.0), Vector3(-0.48, 0.0, 0.0), good_axle, hub_axle, 0.0, true, true, true
	)
	assert_int(int(r_glide["phase"])).is_equal(WheelHubSim.MagnetPhase.MAGNET_HOVER_ALIGN_HOLES)
	assert_int(int(r_glide["align_status"])).is_equal(WheelHubSim.MountAlignStatus.READY)

	# Cara + hoyos alineados y llanta ya junto a los espárragos -> SNAP_MOUNT_NOW
	var r_snap: Dictionary = WheelHubSim.evaluate_magnetic_snap(
		Vector3(-0.30, 0.0, 0.0), Vector3(-0.22, 0.0, 0.0), good_axle, hub_axle, deg_to_rad(72.0), true, true, true
	)
	assert_int(int(r_snap["phase"])).is_equal(WheelHubSim.MagnetPhase.SNAP_MOUNT_NOW)
