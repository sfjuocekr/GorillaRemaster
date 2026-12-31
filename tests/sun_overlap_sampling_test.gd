extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for mode: String in ["CGA", "CGA_RGB", "EGA", "EGA_Night", "8bit", "16bit", "neon", "glassgarden", "ember", "polar"]:
		var scene: Node = (load("res://scenes/prototype/modes/prototype_%s.tscn" % mode) as PackedScene).instantiate()
		root.add_child(scene)
		var game: GameController = scene.get_node("GameController")
		var sun: DayNight = game._visuals._sun
		assert(sun.centered and sun.z_index == -1 and sun.rays.centered)
		assert(sun.rays.visible == (mode in ["CGA_RGB", "EGA"]))
		for night: bool in ([false, true] if game._is_8bit else [false]):
			sun.set_night(night)
			for reacting: bool in [false, true]:
				sun.set_reacting(reacting)
				var image := sun.texture.get_image()
				var size := Vector2i(sun.region_rect.size)
				var matches := 0
				for y in size.y:
					for x in size.x:
						var pixel := image.get_pixelv(Vector2i(sun.region_rect.position) + Vector2i(x, y))
						if pixel.a <= 0.5 and sun.rays.visible:
							pixel = image.get_pixelv(Vector2i(sun.rays.region_rect.position) + Vector2i(x, y))
						var expected := pixel.a > 0.5 and (game._is_8bit or pixel.is_equal_approx(game._sun_color))
						var point := sun.position - Vector2(size) * 0.5 + Vector2(x + 0.5, y + 0.5)
						assert(game._visuals._point_is_sun_color(point) == expected, mode)
						matches += int(expected)
				assert(matches > 0, mode)
				assert(not sun.contains_color(sun.to_global(Vector2(size.x * 0.5, 0))))
		scene.free()
	print("Sun and moon overlap sampling checks passed")
	quit()
