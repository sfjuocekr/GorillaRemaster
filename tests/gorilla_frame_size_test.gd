extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for mode: String in ["CGA", "EGA", "8bit"]:
		var scene: Node = (load("res://scenes/prototype/modes/prototype_%s.tscn" % mode) as PackedScene).instantiate()
		root.add_child(scene)
		var game: GameController = scene.get_node("GameController")
		var visuals: GameVisuals = game._visuals
		for layer: GameVisuals.GorillaActor in visuals._gorilla_sprites:
			layer.tile_set = layer.tile_set.duplicate() as TileSet
			layer.tile_set.tile_size = Vector2i(40, 24)
		var center: Vector2 = game._gorilla_position_for_building(Rect2i(0, 100, 41, 100), Rect2i(41, 100, 40, 100))
		assert(center.y == 88.0, mode)
		var positions: Array[Vector2] = [center, center + Vector2(100, 0)]
		visuals.place_gorillas(positions)
		for player: int in range(2):
			var origin: Vector2 = (positions[player] - Vector2(20, 12)).round()
			assert(visuals._gorilla_sprites[player].position == origin, mode)
			visuals.start_projectile(player)
			var hand: Vector2 = Vector2(-5.5, 0.5) if mode == "CGA" else Vector2(-9.5, -13.5)
			if mode == "8bit":
				hand = Vector2(-13, -9)
			if player == 1:
				hand.x = -hand.x
			assert(visuals._banana.position == origin + Vector2(20, 12) + hand, mode)
		scene.free()
	print("Gorilla frame size checks passed")
	quit()
