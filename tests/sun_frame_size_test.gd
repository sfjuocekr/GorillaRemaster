extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for mode: String in ["CGA", "EGA", "8bit"]:
		var path: String = "res://assets/8bit/tilemaps/sun-8bit.tres" if mode == "8bit" else "res://assets/gorilla-bas-extract/tilemaps/sun-%s.tres" % mode.to_lower()
		var tile_set: TileSet = load(path) as TileSet
		var original_size: Vector2i = tile_set.tile_size
		tile_set.tile_size = Vector2i(24, 24)
		var scene: Node = (load("res://scenes/prototype/modes/prototype_%s.tscn" % mode) as PackedScene).instantiate()
		root.add_child(scene)
		var game: GameController = scene.get_node("GameController")
		var visuals: GameVisuals = game._visuals
		var sun: TileMapLayer = visuals._sun
		assert(is_equal_approx(sun.position.x + 12.0, game._world_size.x * 0.5), mode)
		var hud: InterfaceController = game.get_node("InterfaceController")
		hud._position_sun(0.0, 2)
		assert(sun.position.y * 2.0 >= hud._score_label.offset_bottom + hud._score_label.get_line_height(), mode)
		for night: bool in ([false, true] if mode == "8bit" else [false]):
			visuals.set_sun_night(night)
			for reacting: bool in [false, true]:
				visuals.set_sun_reacting(reacting)
				var atlas: TileSetAtlasSource = tile_set.get_source(sun.get_cell_source_id(Vector2i.ZERO)) as TileSetAtlasSource
				var region: Rect2i = atlas.get_tile_texture_region(sun.get_cell_atlas_coords(Vector2i.ZERO))
				var pixel: Color = atlas.texture.get_image().get_pixelv(region.position + Vector2i(12, 12))
				var expected: bool = pixel.a > 0.5 and (mode == "8bit" or pixel.is_equal_approx(game._sun_color))
				assert(visuals._point_is_sun_color(sun.position + Vector2(12.5, 12.5)) == expected, mode)
				assert(not visuals._point_is_sun_color(sun.position + Vector2(24, 12)), mode)
				assert(not visuals._point_is_sun_color(sun.position + Vector2(12, 24)), mode)
		scene.free()
		tile_set.tile_size = original_size
	print("Sun frame size checks passed")
	quit()
