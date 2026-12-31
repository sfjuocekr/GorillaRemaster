extends SceneTree


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var shell := load("res://scenes/prototype/prototype_gorilla_game.tscn").instantiate() as Node
	root.add_child(shell)
	current_scene = shell
	var state := shell.get_node("StateController")
	var menu := shell.get_node("MainMenu")
	var audio := shell.get_node("AudioController")
	for seed_value in [123, 456]:
		menu.seed_field.text = str(seed_value)
		menu._on_play_pressed()
		await process_frame
		await process_frame
		var controller := shell.find_child("GameController", true, false)
		if root.has_node("StateController") or controller == null or controller.state_controller != state or controller._audio != audio or controller.initial_seed != seed_value:
			push_error("Match did not reuse the scene's StateController")
			quit(1)
			return
		controller.exit_requested.emit()
		await process_frame
		await process_frame
		if not menu.visible or is_instance_valid(controller) or audio.cue_set != menu._levels[menu.level.selected].menu_cues:
			quit(1)
			return
	print("State reuse passed across two matches")
	quit()
