extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var shell: Node = load("res://scenes/prototype/prototype_gorilla_game.tscn").instantiate()
	root.add_child(shell)
	current_scene = shell
	var menu = shell.get_node("MainMenu")
	assert(menu._levels.size() == 10, "expected ten modes")
	var audio = shell.get_node("AudioController")
	for index in range(10):
		menu.level.select(index)
		for repetition in range(2):
			menu.seed_field.text = "123"
			menu._on_play_pressed()
			await process_frame
			await process_frame
			var controllers: Array = shell.find_children("*", "", true, false).filter(func(n): return n is GameController)
			var cameras: Array = shell.find_children("*", "Camera2D", true, false)
			assert(controllers.size() == 1, "independent controller count")
			assert(cameras.size() == 1, "independent camera count")
			var game: GameController = controllers[0]
			assert(game.initial_seed == 123 and game._audio == audio, "seed and shared audio")
			var actors := game.world_root.find_children("*", "", true, false).filter(func(n): return n is GameVisuals.GorillaActor)
			var bananas := game.world_root.find_children("*", "", true, false).filter(func(n): return n is GameVisuals.BananaProjectile)
			assert(actors.size() == 2 and bananas.size() == 1, "independent actor and projectile counts")
			var velocities: Array[Vector2] = []
			for player in range(2):
				game.active_player_index = player
				var state: PlayerState = game.player_one if player == 0 else game.player_two
				state.angle_degrees = 45.0
				state.velocity = 50.0
				game._fire_shot()
				velocities.append(game._projectile_velocity)
			assert(velocities[0].x > 0 and velocities[1].x < 0 and is_equal_approx(velocities[0].x, -velocities[1].x) and is_equal_approx(velocities[0].y, velocities[1].y), "both-player projectile parity")
			game.exit_requested.emit()
			await process_frame
			await process_frame
			assert(not is_instance_valid(game) and menu.visible and is_instance_valid(audio), "match teardown")
		print("PASS repeated launch and player parity: ", menu._levels[index].label)
	shell.queue_free()
	await process_frame
	await create_timer(0.25).timeout
	print("Unification regression passed")
	quit()
