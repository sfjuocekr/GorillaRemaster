extends SceneTree

const Bandana = preload("res://scripts/game/bandana.gd")


func _initialize() -> void:
	call_deferred("_run")


func _key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event


func _run() -> void:
	Bandana.settings_path = "user://test-bandanas-%s.cfg" % OS.get_process_id()
	var shell := preload("res://scenes/prototype/prototype_gorilla_game.tscn").instantiate()
	root.add_child(shell)
	var menu: Control = shell.get_node("MainMenu")
	assert(menu.level.selected == 0)
	assert(menu.accent_selectors[0].visible and menu.accent_selectors[1].visible)
	assert(menu.accent_selectors[0].selected == 1 and menu.accent_selectors[1].selected == 2)
	var settings := ConfigFile.new()
	settings.set_value("knots", "0", true)
	assert(settings.save(Bandana.settings_path) == OK)
	menu.accent_selectors[0].select(4)
	menu.accent_selectors[0].item_selected.emit(4)
	assert(menu._intro_bandanas[0].style == 4 and menu._accent_swatches[0].color == Bandana.COLORS[4])
	assert(settings.load(Bandana.settings_path) == OK and settings.get_value("knots", "0") == true)
	menu.level.select(4)
	menu._on_level_selected(4)
	menu._on_view_intro_pressed()
	assert(menu._intro_bandanas[0].style == 4 and menu._intro_bandanas[1].style == 2)
	menu._unhandled_key_input(_key(KEY_2))
	assert(menu._intro_bandanas[1].style == 3 and menu.accent_selectors[1].selected == 3)
	menu.accent_selectors[0].select(1)
	menu.accent_selectors[0].item_selected.emit(1)
	shell.free()
	shell = preload("res://scenes/prototype/prototype_gorilla_game.tscn").instantiate()
	root.add_child(shell)
	menu = shell.get_node("MainMenu")
	assert(menu.accent_selectors[0].selected == 1 and menu.accent_selectors[1].selected == 3)
	shell.free()
	for mode: String in ["8bit", "8bit", "CGA", "EGA"]:
		var scene: Node = load("res://scenes/prototype/modes/prototype_%s.tscn" % mode).instantiate()
		root.add_child(scene)
		var game: GameController = scene.get_node("GameController")
		var visuals := game._visuals
		if mode != "8bit":
			assert(visuals.bandanas.is_empty())
			game._unhandled_input(_key(KEY_B))
			scene.free()
			continue
		assert(visuals.bandanas[0].style == 1 and visuals.bandanas[1].style == 3)
		var bounds := visuals.gorilla_collision_bounds(0)
		var hud: InterfaceController = game.get_node("InterfaceController")
		for expected: int in [2, 3, 4, 5, 0, 1]:
			game._unhandled_input(_key(KEY_B))
			assert(visuals.bandanas[0].style == expected)
			assert(hud._bandana_label.visible and hud._bandana_label.text.contains(Bandana.NAMES[expected]))
			assert(visuals.bandanas[1].style == 3)
			assert(visuals.gorilla_collision_bounds(0) == bounds)
		visuals.advance_idle(visuals.idle_frame_duration)
		for index: int in 2:
			assert(visuals.bandanas[index].position == Vector2(32 * index, -2))
			for pose: int in 4:
				visuals._set_gorilla_frame(index, pose)
				assert(visuals.bandanas[index].position == Vector2(32 * index, 0))
		game._unhandled_input(_key(KEY_SPACE))
		game._unhandled_input(_key(KEY_B))
		assert(visuals.bandanas[0].style == 1)
		scene.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Bandana.settings_path))
	print("Bandana checks passed")
	quit()
