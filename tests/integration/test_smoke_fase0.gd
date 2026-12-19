class_name TestSmokeFase0
extends GdUnitTestSuite

const SANDBOX_SCENE: PackedScene = preload("res://scenes/world/sandbox_fase0.tscn")


func test_sandbox_fase0_scene_structure_and_translations() -> void:
	TranslationServer.set_locale("es")

	var world: Node3D = auto_free(SANDBOX_SCENE.instantiate() as Node3D)
	add_child(world)
	await get_tree().process_frame

	var player: Player = world.get_node_or_null("Player") as Player
	var hud: Hud = world.get_node_or_null("Hud") as Hud
	var prop: TestInteractableProp = world.get_node_or_null("TestInteractableDirect") as TestInteractableProp

	assert_object(player).is_not_null()
	assert_object(player.state_machine).is_not_null()
	assert_object(player.state_machine.current_state).is_not_null()
	assert_str(String(player.state_machine.current_state.name)).is_equal("WalkingState")
	assert_object(hud).is_not_null()
	assert_object(prop).is_not_null()
	assert_str(tr("PROMPT_TEST_INTERACT")).is_equal("Inspeccionar objeto de prueba")
