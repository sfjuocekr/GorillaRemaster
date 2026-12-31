extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for mode: String in ["CGA", "EGA", "8bit"]:
		var scene: Node = (load("res://scenes/prototype/modes/prototype_%s.tscn" % mode) as PackedScene).instantiate()
		root.add_child(scene)
		var game: GameController = scene.get_node("GameController")
		var sun: DayNight = game._visuals._sun
		sun.appearance = sun.appearance.duplicate() as CelestialAppearance
		sun.appearance.day_normal.size = Vector2i(24, 24)
		sun.appearance.day_reacting.size = Vector2i(24, 24)
		sun.appearance.night_normal.size = Vector2i(24, 24)
		sun.appearance.night_reacting.size = Vector2i(24, 24)
		sun.configure(game._world_size.x * 0.5, game._sun_color, game._is_8bit, game.classic_night)
		assert(is_equal_approx(sun.position.x, game._world_size.x * 0.5), mode)
		var hud: InterfaceController = game.get_node("InterfaceController")
		hud._position_sun(0.0, 2)
		assert((sun.position.y - sun.region_rect.size.y * 0.5) * 2.0 >= hud._score_label.offset_bottom + hud._score_label.get_line_height(), mode)
		assert(not sun.contains_color(sun.to_global(Vector2(sun.region_rect.size.x * 0.5, 0))), mode)
		scene.free()
	print("Sun frame size checks passed")
	quit()
