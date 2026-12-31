extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for mode: String in ["CGA", "EGA", "8bit"]:
		var scene: Node = (load("res://scenes/prototype/modes/prototype_%s.tscn" % mode) as PackedScene).instantiate()
		root.add_child(scene)
		var game: GameController = scene.get_node("GameController")
		var visuals: GameVisuals = game._visuals
		# These points identify the raised hand in each throw-frame atlas row.
		var hand: Vector2 = Vector2(10.5, 16.5) if mode == "CGA" else Vector2(6.5, 2.5)
		var hand_color: Color = Color("00aa00") if mode == "CGA" else Color8(255, 170, 85)
		if mode == "8bit":
			hand = Vector2(3, 7)
			hand_color = Color8(172, 124, 0)
		for fraction: Vector2 in [Vector2(0.25, 0.75), Vector2(0.75, 0.25)]:
			var positions: Array[Vector2] = [Vector2(100, 120) + fraction, Vector2(200, 120) + fraction]
			visuals.place_gorillas(positions)
			for player: int in range(2):
				visuals.start_projectile(player)
				var layer: GameVisuals.GorillaActor = visuals._gorilla_sprites[player]
				var expected_origin: Vector2 = (positions[player] - Vector2(16, 16)).round()
				var expected_hand: Vector2 = hand if player == 0 else Vector2(32 - hand.x, hand.y)
				assert(layer.position == expected_origin, mode)
				assert(visuals._banana.position == expected_origin + expected_hand, mode)
				var atlas: TileSetAtlasSource = layer.tile_set.get_source(0) as TileSetAtlasSource
				var coords: Vector2i = layer.atlas_coords
				assert(coords == Vector2i(2 if mode == "8bit" else 1, player + (2 if mode == "CGA" else 0)), mode)
				var region: Rect2i = atlas.get_tile_texture_region(coords)
				assert(layer.region_rect == Rect2(region) and layer.texture == atlas.texture, mode)
				var pixel: Vector2i = region.position + Vector2i(floori(expected_hand.x), floori(expected_hand.y))
				assert(atlas.texture.get_image().get_pixelv(pixel).is_equal_approx(hand_color), mode)
		scene.free()
	print("Banana launch anchor checks passed")
	quit()
