class_name TestAirSystemAndTires
extends GdUnitTestSuite

const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const TIRE_SCENE: PackedScene = preload("res://scenes/props/tire.tscn")
const COMPRESSOR_SCENE: PackedScene = preload("res://scenes/props/air_compressor.tscn")
const SPAWNER_SCENE: PackedScene = preload("res://scenes/props/tire_spawner_button.tscn")
const MOUNTED_WHEEL_SCENE: PackedScene = preload("res://scenes/vehicles/mounted_wheel.tscn")
const STOOL_SCENE: PackedScene = preload("res://scenes/props/stool.tscn")
const HUD_SCENE: PackedScene = preload("res://scenes/ui/hud.tscn")
const SEDAN_SCENE: PackedScene = preload("res://scenes/vehicles/sedan.tscn")
const STAND_SCENE: PackedScene = preload("res://scenes/props/tire_inspect_stand.tscn")


func test_compressor_coupling_inflate_measure_deflate_burst_and_spawner() -> void:
	var root: Node3D = auto_free(Node3D.new())
	add_child(root)

	var player: Player = PLAYER_SCENE.instantiate() as Player
	player.start_seated = false
	root.add_child(player)

	var comp: AirCompressor = COMPRESSOR_SCENE.instantiate() as AirCompressor
	comp.position = Vector3(0.0, 0.0, -1.5)
	root.add_child(comp)

	var tire: TireBody = TIRE_SCENE.instantiate() as TireBody
	tire.initial_psi = 0.0
	tire.starts_repaired = true
	tire.position = Vector3(1.0, 0.35, -1.5)
	root.add_child(tire)

	var spawner: TireSpawnerButton = SPAWNER_SCENE.instantiate() as TireSpawnerButton
	spawner.position = Vector3(-1.5, 1.0, -2.0)
	root.add_child(spawner)

	var mounted: MountedWheel = MOUNTED_WHEEL_SCENE.instantiate() as MountedWheel
	mounted.position = Vector3(2.0, 0.33, -1.5)
	root.add_child(mounted)

	await get_tree().process_frame

	# 1. Rueda montada inicia ponchada (~4 PSI) y notablemente aplastada
	assert_float(mounted.tire_state.psi).is_equal_approx(4.0, 0.2)
	assert_float(mounted.current_flatness).is_greater(0.7)

	# 2. Acoplar boquilla infladora a la manguera y tomar la manguera
	player.hands.equip_tool(ToolTypes.Type.AIR_CHUCK)
	assert_bool(comp.attach_from_player(player)).is_true()
	assert_int(comp.attached_attachment).is_equal(ToolTypes.HoseAttachment.AIR_CHUCK)
	assert_int(player.hands.equipped_tool).is_equal(ToolTypes.Type.NONE)

	comp.pickup_hose(player)
	assert_int(player.hands.equipped_tool).is_equal(ToolTypes.Type.AIR_HOSE)
	assert_int(player.hands.get_hose_attachment()).is_equal(ToolTypes.HoseAttachment.AIR_CHUCK)

	# 3. Inflar llanta de 0 PSI hasta ~30 PSI y medir con calibrador PSI
	for i in range(5):
		tire.inflate(0.5, player)
	assert_float(tire.state.psi).is_greater(25.0)
	assert_float(tire.current_flatness).is_less(0.15)

	player.hands.equip_tool(ToolTypes.Type.PSI_GAUGE)
	var measured: int = tire.measure_psi(player)
	assert_int(measured).is_greater_equal(25)

	# 4. Desinflar poco a poco con la boquilla suelta
	var psi_before_deflate: float = tire.state.psi
	tire.deflate(1.0)
	assert_float(tire.state.psi).is_less(psi_before_deflate - 4.0)

	# 5. Sobreinflar hasta explotar
	for i in range(15):
		if tire.state.damage_type == TireState.DamageType.BLOWN_OUT:
			break
		tire.inflate(0.5, player)
	assert_int(tire.state.damage_type).is_equal(TireState.DamageType.BLOWN_OUT)
	assert_float(tire.state.psi).is_equal_approx(0.0, 0.001)

	# 6. Botón temporal genera llantas ciclando 32 -> 14 -> 0 PSI
	var t1: TireBody = spawner.spawn_next_tire()
	var t2: TireBody = spawner.spawn_next_tire()
	var t3: TireBody = spawner.spawn_next_tire()
	assert_float(t1.state.psi).is_equal_approx(32.0, 0.5)
	assert_float(t2.state.psi).is_equal_approx(14.0, 0.5)
	assert_float(t3.state.psi).is_equal_approx(0.0, 0.5)
	t1.queue_free()
	t2.queue_free()
	t3.queue_free()

	# 7. Silla roja detiene velocidades residuales y Hud apila alertas una tras otra
	var stool: StoolProp = STOOL_SCENE.instantiate() as StoolProp
	root.add_child(stool)
	stool.linear_velocity = Vector3(0.04, 0.0, 0.02)
	stool._physics_process(0.016)
	assert_float(stool.linear_velocity.length()).is_equal_approx(0.0, 0.001)

	var hud: Hud = HUD_SCENE.instantiate() as Hud
	root.add_child(hud)
	await get_tree().process_frame
	UiEvents.emit_message_requested("MSG_BELT_STORED", 3.0)
	UiEvents.emit_message_requested("MSG_HOSE_ATTACHED", 3.0)
	assert_int(hud.get_active_alert_count()).is_greater_equal(2)

	# 8. Montaje manual en 2 ejes (Q/E cara del rin + Scroll hoyos) + colocación fuera de orden y guías
	mounted.hub_state.detached = true
	mounted.set_car_raised(true)
	var spare_for_mount: TireBody = TIRE_SCENE.instantiate() as TireBody
	spare_for_mount.initial_psi = 32.0
	root.add_child(spare_for_mount)
	await get_tree().process_frame

	player.hands.grab_tire(spare_for_mount, player.get_rid())
	# Con player mirando -Z (basis.x = +X = hub_axle), yaw=90° deja la rueda de perfil -> rechaza
	player.hands.held_tire_yaw_angle = deg_to_rad(90.0)
	assert_int(mounted.get_mount_align_status(player)).is_equal(WheelHubSim.MountAlignStatus.WRONG_FACE_SIDEWAYS)
	assert_bool(mounted.try_mount_wheel(player)).is_false()
	# yaw=180° deja la rueda al revés -> rechaza
	player.hands.held_tire_yaw_angle = deg_to_rad(180.0)
	assert_int(mounted.get_mount_align_status(player)).is_equal(WheelHubSim.MountAlignStatus.WRONG_FACE_BACKWARDS)
	assert_bool(mounted.try_mount_wheel(player)).is_false()
	# yaw=0° cara alineada, pero roll=36° hoyos desalineados -> rechaza
	player.hands.held_tire_yaw_angle = 0.0
	player.hands.held_tire_roll_angle = deg_to_rad(36.0)
	assert_int(mounted.get_mount_align_status(player)).is_equal(WheelHubSim.MountAlignStatus.HOLES_MISALIGNED)
	assert_bool(mounted.try_mount_wheel(player)).is_false()
	# 3 pasos de scroll (3 * 12° = 36° -> total 72°) alinea los hoyos y permite montar
	for _s in range(3):
		player.hands.nudge_held_tire_roll(Hands.TIRE_ROLL_SCROLL_STEP_RAD)
	assert_int(mounted.get_mount_align_status(player)).is_equal(WheelHubSim.MountAlignStatus.READY)
	assert_bool(mounted.try_mount_wheel(player)).is_true()
	assert_bool(mounted.hub_state.detached).is_false()
	assert_int(mounted.hub_state.lug_nuts_remaining).is_equal(0)

	# Cuerpo general de la rueda NO debe aceptar LUG_NUTS ni LUG_WRENCH (solo LugSlot0..4)
	var wheel_int: MountedWheelInteractable = mounted.get_node("Interactable") as MountedWheelInteractable
	player.hands.add_lug_nut(2, true)
	player.hands.equip_lug_nuts_from_pouch()
	assert_bool(wheel_int.can_interact(player)).is_false()

	# Hover en LugSlot3 con birlos en mano muestra la guía blanca de hueco LugSlotGuide3
	var slot3: LugSlotInteractable = mounted.get_node("LugSlot3") as LugSlotInteractable
	var guide3: MeshInstance3D = mounted.get_node("WheelVisual/LugSlotGuide3") as MeshInstance3D
	slot3.on_focus_hover(player, Vector3.ZERO)
	assert_bool(guide3.visible).is_true()

	# Colocar birlos fuera de orden (#3 y #1) mantiene sus posiciones exactas
	mounted.interact_lug_slot(player, 3)
	assert_bool(guide3.visible).is_false()
	mounted.interact_lug_slot(player, 1)
	assert_int(mounted.hub_state.lug_states[0]).is_equal(WheelHubState.LugState.MISSING)
	assert_int(mounted.hub_state.lug_states[1]).is_equal(WheelHubState.LugState.LOOSE)
	assert_int(mounted.hub_state.lug_states[3]).is_equal(WheelHubState.LugState.LOOSE)
	assert_int(mounted.hub_state.lug_nuts_remaining).is_equal(2)
	assert_int(mounted.hub_state.lug_nuts_tightened).is_equal(0)

	# Con llave de cruz: cuerpo general bloqueado, LugSlot3 resalta Lug3 y aprieta solo el #3
	player.hands.equip_tool(ToolTypes.Type.LUG_WRENCH)
	assert_bool(wheel_int.can_interact(player)).is_false()
	slot3.on_focus_hover(player, Vector3.ZERO)
	var hl_targets: Array[Node] = slot3.get_highlight_targets()
	assert_int(hl_targets.size()).is_equal(1)
	assert_object(hl_targets[0]).is_equal(mounted.get_node("WheelVisual/Lug3"))
	mounted.interact_lug_slot(player, 3)
	assert_int(mounted.hub_state.lug_states[3]).is_equal(WheelHubState.LugState.TIGHT)
	assert_int(mounted.hub_state.lug_states[1]).is_equal(WheelHubState.LugState.LOOSE)
	assert_int(mounted.hub_state.lug_nuts_tightened).is_equal(1)

	# 9. Selección individual de birlo #2 en MountedWheel
	var mounted2: MountedWheel = MOUNTED_WHEEL_SCENE.instantiate() as MountedWheel
	root.add_child(mounted2)
	await get_tree().process_frame
	player.hands.equip_tool(ToolTypes.Type.LUG_WRENCH)
	mounted2.interact_lug_slot(player, 2)
	assert_int(mounted2.hub_state.lug_states[2]).is_equal(WheelHubState.LugState.MISSING)
	assert_int(mounted2.hub_state.lug_states[0]).is_equal(WheelHubState.LugState.TIGHT)

	# 10. Contorno blanco de selección (SelectionHighlighter) y guía de zona de mica en Sedan
	var hl := SelectionHighlighter.new()
	var test_mesh := MeshInstance3D.new()
	test_mesh.mesh = BoxMesh.new()
	root.add_child(test_mesh)
	hl.set_targets([test_mesh], false)
	assert_object(test_mesh.material_overlay).is_not_null()
	hl.clear()
	assert_object(test_mesh.material_overlay).is_null()

	var sedan: Sedan = SEDAN_SCENE.instantiate() as Sedan
	root.add_child(sedan)
	await get_tree().process_frame
	var zone: Node3D = sedan.get_node("JackZoneOutline") as Node3D
	UiEvents.emit_tool_changed("TOOL_HYDRAULIC_JACK")
	assert_bool(zone.visible).is_true()
	UiEvents.emit_tool_changed("TOOL_NONE")
	assert_bool(zone.visible).is_false()

	# 11. TireInteractable se desactiva al sostener la llanta + imán corto del buje (<= 0.42m)
	var mag_hub: MountedWheel = MOUNTED_WHEEL_SCENE.instantiate() as MountedWheel
	mag_hub.position = Vector3(-0.20, 0.90, -0.90)
	root.add_child(mag_hub)
	mag_hub.hub_state.detached = true
	mag_hub.set_car_raised(true)

	var mag_tire: TireBody = TIRE_SCENE.instantiate() as TireBody
	mag_tire.initial_psi = 32.0
	mag_tire.position = mag_hub.get_magnet_hover_global_pos()
	root.add_child(mag_tire)
	await get_tree().process_frame

	var tire_int: TireInteractable = mag_tire.get_node("TireInteractable") as TireInteractable
	assert_bool(tire_int.monitorable).is_true()
	player.position = Vector3(-0.22, 0.0, 0.0)
	player.rotation.y = 0.0
	player.hands.grab_tire(mag_tire, player.get_rid())
	assert_bool(tire_int.monitorable).is_false()
	assert_bool(tire_int.enabled).is_false()

	# Cara orientada al buje pero hoyos desalineados (36°): el imán engancha en hover sin encajar aún
	player.hands.held_tire_yaw_angle = 0.0
	player.hands.held_tire_roll_angle = deg_to_rad(36.0)
	assert_bool(player.hands.update_magnet_snap(player)).is_false()
	assert_bool(player.hands.is_tire_magnetized()).is_true()
	assert_str(player.hands.get_magnet_prompt_key()).is_equal("PROMPT_MAGNET_SCROLL_ALIGN")

	# Al girar con Scroll (3 pasos * 12° = 72°), el imán encaja la rueda automáticamente sin clic
	for _k in range(3):
		player.hands.nudge_held_tire_roll(Hands.TIRE_ROLL_SCROLL_STEP_RAD)
	assert_bool(player.hands.update_magnet_snap(player)).is_true()
	assert_bool(mag_hub.hub_state.detached).is_false()
	assert_bool(player.hands.has_tire()).is_false()
	assert_bool(player.hands.is_tire_magnetized()).is_false()

	# 12. Banco de inspección Repary-style: colocar llanta ponchada -> inspeccionar -> quitar clavo -> escariar -> mecha -> retirar
	var stand: TireInspectStand = STAND_SCENE.instantiate() as TireInspectStand
	stand.position = Vector3(-2.5, 0.0, -2.0)
	root.add_child(stand)
	var flat_tire: TireBody = TIRE_SCENE.instantiate() as TireBody
	flat_tire.initial_psi = 10.0
	flat_tire.starts_repaired = false
	flat_tire.initial_wheel_scale = 1.14
	root.add_child(flat_tire)
	await get_tree().process_frame

	player.hands.grab_tire(flat_tire, player.get_rid())
	assert_bool(stand.place_tire_from_player(player)).is_true()
	assert_bool(stand.has_tire()).is_true()
	assert_int(stand.tire_state.puncture_stage).is_equal(TireState.PunctureStage.OBJECT_EMBEDDED)

	stand.enter_inspect_mode(player)
	assert_str(player.state_machine.current_state.name).is_equal("TireInspectState")
	var active_rig: Node3D = stand.get_node("TireAnchor/TirePivot/PunctureSpot/ActiveToolRig") as Node3D
	var pliers_anim: Node3D = active_rig.get_node("PliersAnim") as Node3D
	var reamer_anim: Node3D = active_rig.get_node("ReamerAnim") as Node3D
	stand.update_active_tool_visual(ToolTypes.Type.PLIERS, true, 0.5, "pull_nail", false)
	assert_bool(active_rig.visible).is_true()
	assert_bool(pliers_anim.visible).is_true()
	assert_bool(reamer_anim.visible).is_false()
	stand.update_active_tool_visual(ToolTypes.Type.NONE, false, 0.0, "", false)
	assert_bool(active_rig.visible).is_false()

	var insp: TireInspectState = player.state_machine.current_state as TireInspectState
	insp.complete_repair_step(ToolTypes.Type.PLIERS, 0.5)
	assert_int(stand.tire_state.puncture_stage).is_equal(TireState.PunctureStage.HOLE_OPEN)
	insp.complete_repair_step(ToolTypes.Type.REAMER, 0.5)
	assert_int(stand.tire_state.puncture_stage).is_equal(TireState.PunctureStage.HOLE_REAMED)
	insp.complete_repair_step(ToolTypes.Type.PLUG_TOOL, 0.30)
	assert_int(stand.tire_state.puncture_stage).is_equal(TireState.PunctureStage.PLUGGED_SEALED)
	assert_bool(stand.tire_state.repaired).is_true()

	player.state_machine.transition_to(&"WalkingState", {})
	var repaired_body: TireBody = stand.take_tire_to_world(player)
	assert_object(repaired_body).is_not_null()
	assert_bool(repaired_body.state.repaired).is_true()
	assert_float(repaired_body.get_wheel_scale()).is_equal_approx(1.14, 0.001)
	repaired_body.queue_free()
