extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for mode: String in ["CGA", "EGA", "8bit"]:
		var scene: Node = (load("res://scenes/prototype/modes/prototype_%s.tscn" % mode) as PackedScene).instantiate()
		root.add_child(scene)
		var game: GameController = scene.get_node("GameController")
		var visuals: GameVisuals = game._visuals
		# Verify the actual generated roof anchors before moving the test sprites.
		for player: int in range(2):
			var roof_y: float = -1.0
			for building: Rect2i in game.building_generator.generated_buildings:
				if game.gorilla_positions[player].x >= building.position.x and game.gorilla_positions[player].x < building.end.x:
					roof_y = float(building.position.y)
					break
			assert(roof_y >= 0.0, mode)
			assert(is_equal_approx(visuals.gorilla_collision_bounds(player).end.y, roof_y), mode)
		var positions: Array[Vector2] = [Vector2(100.5, 120.5), Vector2(200.5, 120.5)]
		visuals.place_gorillas(positions)
		for player: int in range(2):
			visuals._set_gorilla_frame(player, 0)
			var layer: GameVisuals.GorillaActor = visuals._gorilla_sprites[player]
			var source: TileSetAtlasSource = layer.tile_set.get_source(0) as TileSetAtlasSource
			var region: Rect2i = source.get_tile_texture_region(layer.atlas_coords)
			var image: Image = source.texture.get_image()
			var bounds: Rect2 = visuals.gorilla_collision_bounds(player)
			if mode == "EGA":
				assert(bounds.size == Vector2(28, 29), "EGA idle extent for player %d" % (player + 1))
			elif mode == "8bit":
				assert(bounds.size == Vector2(30, 29), "8-bit idle extent for player %d" % (player + 1))
			var visible_count: int = 0
			var edges: Array[bool] = [false, false, false, false]
			for y: int in range(region.size.y):
				for x: int in range(region.size.x):
					if image.get_pixel(region.position.x + x, region.position.y + y).a <= 0.5:
						continue
					visible_count += 1
					var pixel: Vector2 = layer.position + Vector2(x, y)
					assert(bounds.has_point(pixel), mode)
					edges[0] = edges[0] or pixel.x == bounds.position.x
					edges[1] = edges[1] or pixel.y == bounds.position.y
					edges[2] = edges[2] or pixel.x == bounds.end.x - 1
					edges[3] = edges[3] or pixel.y == bounds.end.y - 1
			assert(visible_count > 0 and not edges.has(false), mode)
			game._projectile_owner = 1 - player
			game._owner_was_cleared = true
			assert(game._gorilla_at_sample(bounds.get_center()) == player, mode)
			# Test the half-open rectangle at the head, feet, and transparent padding.
			for point: Vector2 in [Vector2(bounds.get_center().x, bounds.position.y), Vector2(bounds.get_center().x, bounds.end.y - 0.01)]:
				assert(game._gorilla_at_sample(point) == player, mode)
			for point: Vector2 in [Vector2(bounds.get_center().x, bounds.position.y - 0.01), Vector2(bounds.get_center().x, bounds.end.y), Vector2(bounds.position.x - 0.01, bounds.get_center().y), Vector2(bounds.end.x, bounds.get_center().y)]:
				assert(game._gorilla_at_sample(point) == -1, mode)
			game._projectile_owner = player
			game._owner_was_cleared = false
			assert(game._gorilla_at_sample(bounds.get_center()) == -1, mode)
			assert(not game._owner_was_cleared, mode)
			assert(game._gorilla_at_sample(Vector2(bounds.end.x, bounds.get_center().y)) == -1, mode)
			assert(game._owner_was_cleared, mode)
			assert(game._gorilla_at_sample(bounds.get_center()) == player, mode)
			for frame: int in range(1, 4 if mode == "8bit" else 3):
				visuals._set_gorilla_frame(player, frame)
				assert(visuals.gorilla_collision_bounds(player) == bounds, mode)
				assert(game._gorilla_at_sample(bounds.get_center()) == player, mode)
				assert(game._gorilla_at_sample(Vector2(bounds.end.x, bounds.get_center().y)) == -1, mode)
			visuals.start_projectile(player)
			assert(visuals.gorilla_collision_bounds(player) == bounds, mode)
			assert(game._gorilla_at_sample(bounds.get_center()) == player, mode)
			for step: int in range(2):
				visuals.advance_idle(0.5)
				assert(visuals.gorilla_collision_bounds(player) == bounds, mode)
				assert(game._gorilla_at_sample(bounds.get_center()) == player, mode)
				assert(game._gorilla_at_sample(Vector2(bounds.end.x, bounds.get_center().y)) == -1, mode)
		for player: int in range(2):
			game.start_match(12345)
			game._projectile_owner = 1 - player
			var center: Vector2 = visuals.gorilla_collision_bounds(player).get_center()
			var radius: float = visuals.hit_burst_radius()
			var before: Image = game.building_generator.destruction_image.duplicate()
			game._resolve_gorilla_hit(player)
			assert(visuals._hit_burst.position == center, mode)
			assert(game._impact_camera_x == center.x, mode)
			assert(game._camera.position.x == game._camera_center_for(center.x), mode)
			assert(game._player(1 - player).score == 1, mode)
			var changed: int = 0
			var after: Image = game.building_generator.destruction_image
			for y: int in range(after.get_height()):
				for x: int in range(after.get_width()):
					var old_pixel: Color = before.get_pixel(x, y)
					var new_pixel: Color = after.get_pixel(x, y)
					var inside: bool = (Vector2(x, y) + Vector2(0.5, 0.5)).distance_squared_to(center) <= radius * radius
					assert(new_pixel == (Color(0, 0, 0, 0) if inside else old_pixel), mode)
					if old_pixel != new_pixel:
						changed += 1
			assert(changed > 0, mode)
			if mode == "CGA":
				print("CGA player %d body-center displacement: %s" % [player + 1, center - game.gorilla_positions[player]])
		scene.free()
	print("Gorilla resting bounds checks passed")
	quit()
