extends GdUnitTestSuite


func test_state_reuse() -> void:
	var shell := auto_free(load("res://shell/prototype_gorilla_game.tscn").instantiate()) as Node
	get_tree().root.add_child(shell)
	get_tree().current_scene = shell
	var state := shell.get_node("StateController")
	var menu := shell.get_node("MainMenu")
	var audio := shell.get_node("AudioController")
	for seed_value in [123, 456]:
		menu.seed_field.text = str(seed_value)
		menu._on_play_pressed()
		await get_tree().process_frame
		await get_tree().process_frame
		var controller := shell.find_child("GameController", true, false)
		if get_tree().root.has_node("StateController") or controller == null or controller.state_controller != state or controller._audio != audio or controller.initial_seed != seed_value:
			push_error("Match did not reuse the scene's StateController")
			fail("See the error above")
			return
		controller.exit_requested.emit()
		await get_tree().process_frame
		await get_tree().process_frame
		if not menu.visible or is_instance_valid(controller) or audio.cue_set != menu._levels[menu.level.selected].menu_cues:
			fail("See the error above")
			return
