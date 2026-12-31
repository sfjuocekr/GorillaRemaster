extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for mode: String in ["CGA", "CGA_RGB", "EGA", "EGA_Night", "8bit"]:
		var scene: Node = (load("res://scenes/prototype/modes/prototype_%s.tscn" % mode) as PackedScene).instantiate()
		root.add_child(scene)
		var game: GameController = scene.get_node("GameController")
		var visuals: GameVisuals = game._visuals
		var sun: TileMapLayer = visuals._sun
		assert(sun.z_index == -1)
		assert(sun.has_node("SunRays"))
		assert((sun.get_node("SunRays") as TileMapLayer).visible == (mode in ["CGA_RGB", "EGA"]))
		for night: bool in ([false, true] if mode == "8bit" else [false]):
			visuals.set_sun_night(night)
			for reacting: bool in [false, true]:
				visuals.set_sun_reacting(reacting)
				var atlas: TileSetAtlasSource = sun.tile_set.get_source(sun.get_cell_source_id(Vector2i.ZERO)) as TileSetAtlasSource
				var region: Rect2i = atlas.get_tile_texture_region(sun.get_cell_atlas_coords(Vector2i.ZERO))
				var image: Image = atlas.texture.get_image()
				var matching: int = 0
				var transparent: int = 0
				var other_color: int = 0
				for y: int in range(sun.tile_set.tile_size.y):
					for x: int in range(sun.tile_set.tile_size.x):
						var pixel: Color = image.get_pixelv(region.position + Vector2i(x, y))
						if mode != "8bit":
							var ray := image.get_pixel(96 + x, y)
							assert(ray.a == 0 or pixel.a == 0)
							if not game.classic_night and ray.a > 0:
								pixel = ray
						var expected: bool = pixel.a > 0.5 and (mode == "8bit" or pixel.is_equal_approx(game._sun_color))
						var point: Vector2 = sun.position + Vector2(x + 0.5, y + 0.5)
						assert(visuals._point_is_sun_color(point) == expected, "%s night=%s reacting=%s pixel=%s" % [mode, night, reacting, Vector2i(x, y)])
						matching += int(expected)
						transparent += int(pixel.a <= 0.5)
						other_color += int(pixel.a > 0.5 and not pixel.is_equal_approx(game._sun_color))
				assert(matching > 0 and transparent > 0, mode)
				if mode != "8bit":
					assert(other_color > 0, mode)
				assert(not visuals._point_is_sun_color(sun.position + Vector2(-0.1, 0.5)))
				assert(not visuals._point_is_sun_color(sun.position + Vector2(sun.tile_set.tile_size.x, 0.5)))
				assert(not visuals._point_is_sun_color(sun.position + Vector2(0.5, sun.tile_set.tile_size.y)))
		if mode == "8bit":
			# Give the moon source its own texture to catch stale sun-image caches.
			sun.tile_set = sun.tile_set.duplicate(true)
			var moon: TileSetAtlasSource = sun.tile_set.get_source(1) as TileSetAtlasSource
			var replacement: Image = Image.create(moon.texture.get_width(), moon.texture.get_height(), false, Image.FORMAT_RGBA8)
			moon.texture = ImageTexture.create_from_image(replacement)
			visuals.set_sun_night(false)
			var sun_atlas: TileSetAtlasSource = sun.tile_set.get_source(0) as TileSetAtlasSource
			var sun_region: Rect2i = sun_atlas.get_tile_texture_region(Vector2i.ZERO)
			var sun_image: Image = sun_atlas.texture.get_image()
			var opaque_point: Vector2 = Vector2(-1, -1)
			for y: int in range(sun.tile_set.tile_size.y):
				for x: int in range(sun.tile_set.tile_size.x):
					if sun_image.get_pixelv(sun_region.position + Vector2i(x, y)).a > 0.5:
						opaque_point = Vector2(x + 0.5, y + 0.5)
						break
				if opaque_point.x >= 0:
					break
			assert(opaque_point.x >= 0 and visuals._point_is_sun_color(sun.position + opaque_point))
			visuals.set_sun_night(true)
			assert(not visuals._point_is_sun_color(sun.position + opaque_point))
			visuals.set_sun_night(false)
			assert(visuals._point_is_sun_color(sun.position + opaque_point))
		scene.free()
	print("Sun and moon overlap sampling checks passed")
	quit()
