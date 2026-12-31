extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var shell = load("res://scenes/prototype/prototype_gorilla_game.tscn").instantiate()
	root.add_child(shell)
	var menu = shell.get_node("MainMenu")
	for mode in 10:
		menu.level.select(mode)
		menu._on_level_selected(mode)
		menu._on_view_intro_pressed()
		assert(menu._intro_panel.visible and menu._intro_step == 0)
		assert(not menu._intro_panel.has_node("EgaNightFilter"))
		menu._process(menu._intro_remaining + 0.01)
		assert(menu._intro_step == 1)
		var sprite: Sprite2D = menu._intro_sprites[0]
		if mode >= 4:
			assert(sprite.region_rect.position.x == 64)
		else:
			assert(sprite.frame_coords.x == 1)
		menu._process(menu._intro_remaining + 0.01)
		if mode >= 4:
			assert(sprite.region_rect.position.x == 96)
		else:
			assert(sprite.frame_coords.x == 2)
		var event = InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = true
		menu._unhandled_key_input(event)
		assert(not menu._intro_panel.visible and menu._intro_step == -1)
		assert(menu.view_intro.has_focus())
	shell.free()
	print("intro scene checks passed: ten modes, poses, sprite palettes, skip, focus")
	quit()
