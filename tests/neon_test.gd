extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var scene := preload("res://modes/16bit/neon_rain/prototype_neon.tscn").instantiate()
	root.add_child(scene)
	var game: GameController = scene.get_node("GameController")
	var city := game.building_generator
	var district = game.environment
	var neon = district.scenery
	for seed_value in [0,18,123456]:
		game.start_match(seed_value)
		assert(neon.phase == AmbientPhase.Phase.NIGHT)
		var skyline := city.generated_buildings.duplicate()
		for rect in city.generated_buildings:
			assert(rect.end.y == 384 and rect.position.y <= 288)
			# The last building can extend beyond the world mask.
			var visible := rect.intersection(Rect2i(Vector2i.ZERO,city.destruction_image.get_size()))
			assert(visible.has_area() and city.contains_solid_at(visible.get_center()))
			assert(not city.contains_solid_at(Vector2(rect.position.x,390)))
		var hit := Vector2(city.generated_buildings[2].get_center())
		city.clear_radius(hit,10.5)
		for index in 4:
			district.handle(_action("season"))
			assert(neon.phase == index and city.generated_buildings == skyline)
			assert(not city.contains_solid_at(hit))
			assert(neon.planes[4].material.get_shader_parameter("destruction_mask") == city.destruction_texture)
			assert(neon.signs.material == neon.cornice.material)
			assert(game._visuals._sun._night == AmbientPhase.is_night(index))
		neon.advance(.1,400,true,true)
		var time: float = neon.clock
		assert(neon.planes[1].position.x > neon.planes[2].position.x)
		assert(neon.planes[2].position.x > neon.planes[3].position.x)
		neon.advance(1.0,400,false,false)
		assert(neon.clock == time and not neon.weather.visible)
		assert(neon.planes[2].position.x == 400)
		game._fire_shot()
		for step in 1800:
			game._process(1.0/60)
			if game.phase == game.Phase.AIMING:
				break
		assert(game.phase == game.Phase.AIMING)
	scene.free()
	print("Neon Rain geometry, phase switches, damage, parallax, controls and shots passed")
	quit()


func _action(action: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event
