extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var menu_scene := preload("res://shell/prototype_gorilla_game.tscn").instantiate()
	root.add_child(menu_scene)
	var menu: Control = menu_scene.get_node("MainMenu")
	var tracks := []
	for i in range(5,10):
		menu.level.select(i)
		menu.level.item_selected.emit(i)
		var clip: AudioStream = menu._levels[i].intro_theme
		assert(menu._city_intro.playing and menu._city_intro.stream == clip, "selecting a city plays its theme")
		assert(not (clip as AudioStreamOggVorbis).loop, "the theme plays once")
		assert(not menu._audio.get_cue_player(AudioKeys.MENU_TITLE).playing, "the title cue must not play over the theme")
		menu._on_view_intro_pressed()
		assert(menu._city_intro.playing and not tracks.has(menu._city_intro.stream))
		tracks.append(menu._city_intro.stream)
		menu._process(20)
		assert(not menu._city_intro.playing and not menu._intro_panel.visible)
	menu.level.select(5)
	menu.level.item_selected.emit(5)
	menu.level.select(4)
	menu.level.item_selected.emit(4)
	assert(not menu._city_intro.playing and menu._audio.get_cue_player(AudioKeys.MENU_TITLE).playing, "leaving the cities stops the theme")
	for i in range(7,10):
		_check_city(menu._levels[i].instantiate_match())
	menu_scene.free()
	print("Five title tracks, three living districts, damage, lighting, shots and scoring passed")
	quit()


func _check_city(scene: Node) -> void:
	root.add_child(scene)
	var game: GameController = scene.get_node("GameController")
	var city := game.building_generator
	var district = game.environment
	var neon = district.scenery
	for seed_value in [0,18,123456]:
		game.start_match(seed_value)
		var initial: int = neon.phase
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
			assert(neon.phase == (initial+index+1)%4 and city.generated_buildings == skyline)
			assert(not city.contains_solid_at(hit))
			assert(neon.planes[4].material.get_shader_parameter("destruction_mask") == city.destruction_texture)
			assert(neon.planes[4].material == neon.cornice.material)
			assert(game._visuals._sun._night == AmbientPhase.is_night(neon.phase))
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
		district.handle(_action("music"))
		district.handle(_action("sound"))
		assert(game._audio.get_node("Music").volume_db < -50 and not game._audio.sound_enabled)
		district.handle(_action("music"))
		district.handle(_action("sound"))
		district.check_bell(district.bell-Vector2(20,0),district.bell+Vector2(20,0))
		assert(district.bell_hit and neon.reaction > 0)
		game._resolve_gorilla_hit(1)
		assert(game.player_one.score == 1)
	scene.free()


func _action(action: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event
