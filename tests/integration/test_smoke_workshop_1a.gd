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
	var hud: Hud = workshop.get_node_or_null("Hud") as Hud

	assert_object(player).is_not_null()
	assert_object(sedan).is_not_null()
	assert_object(stool).is_not_null()
	assert_object(hud).is_not_null()
	assert_str(String(player.state_machine.current_state.name)).is_equal("SeatedIntroState")

	var intro_overlay: Control = hud.get_node("Root/IntroOverlay") as Control
	assert_bool(intro_overlay.visible).is_true()

	# Simular clic en "Comenzar" vía señal desacoplada
	UiEvents.emit_game_started()
	await get_tree().process_frame

	assert_str(String(player.state_machine.current_state.name)).is_equal("WalkingState")
	assert_bool(intro_overlay.visible).is_false()
