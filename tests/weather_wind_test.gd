extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_indicator()
	var scenes := [
		"res://modes/16bit/rooftop_rivals/prototype_16bit.tscn",
		"res://modes/16bit/neon_rain/prototype_neon.tscn",
		"res://modes/16bit/glassgarden/prototype_glassgarden.tscn",
		"res://modes/16bit/ember_steps/prototype_ember.tscn",
		"res://modes/16bit/polar_harbor/prototype_polar.tscn"
	]
	for path in scenes:
		var scene := load(path).instantiate() as Node
		root.add_child(scene)
		var game: GameController = scene.get_node("GameController")
		var district = game.environment
		district.set_process(false)
		for season in 4:
			district.season = season
			var street: bool = not path.contains("rooftop_rivals")
			var weather = district.scenery if street else district
			for wind in [0, 3, -3, 9, -9]:
				weather.weather_drift = 0.0
				game.wind = wind
				district._process(2.0)
				assert(is_equal_approx(weather.weather_drift, wind * 6.0), "%s season %d wind %d" % [path, season, wind])
				var actual := _particle_x(district)
				weather.weather_drift = 0.0
				var calm := _particle_x(district)
				assert(is_equal_approx(actual - calm, wind * 6.0))
				if street:
					assert(weather.weather_wind == wind)
					if "wind_sign" in weather:
						assert(weather.wind_sign == signi(wind))
					else:
						assert(signf(weather.rain_slant()) == signf(wind))
			weather.weather_drift = 0.0
			game.wind = 4
			district._process(1.0)
			game.wind = -4
			district._process(0.0)
			assert(is_equal_approx(weather.weather_drift, 12.0))
			district._process(1.0)
			assert(is_zero_approx(weather.weather_drift))
			district.motion = false
			game.wind = 8
			district._process(1.0)
			assert(is_zero_approx(weather.weather_drift))
			district.motion = true
			district.particles = false
			district._process(0.0)
			if street:
				assert(not weather.weather.visible)
			district.particles = true
		scene.free()
	print("Weather wind integration, direction, strength, switches and all modes passed")
	quit()


func _particle_x(district) -> float:
	if district.scenery.has_method("biome_particle_x"):
		return district.scenery.biome_particle_x(2)
	if district.scenery.has_method("weather_particle_x"):
		return district.scenery.weather_particle_x(2, 0)
	return district.weather_particle_x(2, 856.0)


func _check_indicator() -> void:
	var indicator = load("res://core/hud/wind_indicator.tscn").instantiate()
	root.add_child(indicator)
	indicator.color = Color("aa5500")
	indicator.configure(Vector2(320, 200))
	assert(indicator.shaft.color == Color("aa5500"))
	assert(not indicator.visible)
	indicator.update_wind(3, 160.0, 180.0)
	assert(indicator.visible)
	assert(indicator.shaft.polygon[0] == Vector2(160, 183))
	assert(indicator.shaft.polygon[1] == Vector2(170, 183))
	assert(indicator.arrow.get_child(0).polygon[0] == Vector2(168, 182))
	indicator.update_wind(-3, 160.0, 180.0)
	assert(indicator.shaft.polygon[0] == Vector2(151, 183))
	assert(indicator.arrow.get_child(0).polygon[0] == Vector2(152, 182))
	indicator.color = Color("ffff55")
	indicator.configure(Vector2(640, 480))
	assert(indicator.shaft.color == Color("#ffff55"))
	for pixel in indicator.arrow.get_children():
		assert(pixel.color == indicator.shaft.color)
	indicator.update_wind(3, 320.0, -1.0, 450.0)
	assert(indicator.shaft.polygon[0] == Vector2(320, 442))
	assert(indicator.shaft.polygon[1] == Vector2(340, 442))
	indicator.update_wind(0)
	assert(not indicator.visible)
	indicator.free()
