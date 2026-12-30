class_name TestSmokeWorkshop1A
extends GdUnitTestSuite

const WORKSHOP_SCENE: PackedScene = preload("res://scenes/world/workshop.tscn")


func test_workshop_starts_seated_and_transitions_to_walking_on_start() -> void:
	TranslationServer.set_locale("es")

	var workshop: Node3D = auto_free(WORKSHOP_SCENE.instantiate() as Node3D)
	add_child(workshop)
	await get_tree().process_frame

	var player: Player = workshop.get_node_or_null("Player") as Player
	var sedan: Sedan = workshop.get_node_or_null("Sedan") as Sedan
	var stool: StoolProp = workshop.get_node_or_null("Stool") as StoolProp
	var board: WorkshopBoard = workshop.get_node_or_null("WorkshopBoard") as WorkshopBoard
	var marker: ToolPickup = workshop.get_node_or_null("MarkerPickup") as ToolPickup
	var eraser: ToolPickup = workshop.get_node_or_null("EraserPickup") as ToolPickup
	var air_chuck: ToolPickup = workshop.get_node_or_null("AirChuckPickup") as ToolPickup
	var psi_gauge: ToolPickup = workshop.get_node_or_null("PsiGaugePickup") as ToolPickup
	var compressor: AirCompressor = workshop.get_node_or_null("AirCompressor") as AirCompressor
	var spawner: TireSpawnerButton = workshop.get_node_or_null("TireSpawnerButton") as TireSpawnerButton
	var hud: Hud = workshop.get_node_or_null("Hud") as Hud

	assert_object(player).is_not_null()
	assert_object(player.body_rig).is_not_null()
	assert_object(player.tool_belt).is_not_null()
	assert_object(player.hands.belt_inventory).is_not_null()
	assert_object(sedan).is_not_null()
	assert_object(stool).is_not_null()
	assert_object(board).is_not_null()
	assert_object(marker).is_not_null()
	assert_object(eraser).is_not_null()
	assert_object(air_chuck).is_not_null()
	assert_object(psi_gauge).is_not_null()
	assert_object(compressor).is_not_null()
	assert_object(spawner).is_not_null()
	assert_object(hud).is_not_null()
	assert_str(String(player.state_machine.current_state.name)).is_equal("SeatedIntroState")
	await get_tree().physics_frame
	assert_bool(player.body_rig.visible).is_true()
	assert_bool(player.tool_belt.visible).is_false()

	var intro_overlay: Control = hud.get_node("Root/IntroOverlay") as Control
	var help_panel: Control = hud.get_node("Root/HelpPanel") as Control
	assert_bool(intro_overlay.visible).is_true()

	# Simular clic en "Comenzar" vía señal desacoplada
	UiEvents.emit_game_started()
	await get_tree().process_frame

	assert_str(String(player.state_machine.current_state.name)).is_equal("WalkingState")
	assert_bool(intro_overlay.visible).is_false()
	assert_bool(help_panel.visible).is_false()
