extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game: Node = load("res://scenes/prototype/prototype_gorilla_game.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var menu: Control = game.get_node("MainMenu")
	assert(menu.play.pressed.is_connected(menu._on_play_pressed))
	assert(menu.level.item_selected.is_connected(menu._on_level_selected))
	menu.player_one.grab_focus()
	var event := InputEventKey.new()
	event.keycode = KEY_E
	event.pressed = true
	menu._unhandled_key_input(event)
	assert(not menu._confirming_exit)
	menu.player_one.release_focus()
	menu._unhandled_key_input(event)
	assert(menu._confirming_exit)
	var cancel := InputEventKey.new()
	cancel.keycode = KEY_N
	cancel.pressed = true
	menu._input(cancel)
	assert(not menu._confirming_exit)
	var original := InputMap.action_get_events("menu_exit")
	InputMap.action_erase_events("menu_exit")
	var replacement := InputEventKey.new()
	replacement.keycode = KEY_X
	InputMap.action_add_event("menu_exit", replacement)
	menu._unhandled_key_input(event)
	assert(not menu._confirming_exit)
	replacement.pressed = true
	menu._unhandled_key_input(replacement)
	assert(menu._confirming_exit)
	InputMap.action_erase_events("menu_exit")
	for binding in original:
		InputMap.action_add_event("menu_exit", binding)
	game.queue_free()
	print("Input actions, scene connections, text focus and remapping passed")
	quit()
