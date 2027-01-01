extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var base_world := preload("res://core/match/prototype_game_world.tscn").instantiate()
	var expected_children := [&"DayNight", &"Buildings", &"Outlines", &"Windows", &"GameplayCamera"]
	assert(base_world.get_child_count() == expected_children.size())
	for child_name: StringName in expected_children:
		assert(base_world.has_node(NodePath(child_name)))
	assert(base_world.get_node("DayNight").has_node("SunRays"))
	base_world.free()
	var shell := preload("res://shell/prototype_gorilla_game.tscn").instantiate()
	var menu := shell.get_node("MainMenu")
	var reordered: GameModeCatalog = menu.mode_catalog.duplicate() as GameModeCatalog
	reordered.modes = reordered.modes.duplicate()
	reordered.modes.reverse()
	menu.mode_catalog = reordered
	root.add_child(shell)
	current_scene = shell
	for index in menu._levels.size():
		# Inspect the serialized composition before scripts enter the tree.
		var preview: Node = menu._levels[index].scene.instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
		var packed_view: SubViewport = preview.get_node("GameViewportContainer/GameViewport")
		var packed: BuildingSkylineGenerator = packed_view.get_node("GameWorld")
		assert(packed.scene_file_path.contains("/prototype_game_mode_"))
		var animated: bool = menu._levels[index].intro >= 2
		assert(packed.has_node("RuntimeGameVisuals/AtlasImpact") == animated)
		assert(packed.has_node("RuntimeGameVisuals/BuildingImpact") == not animated)
		for player in ["Player1Gorilla", "Player2Gorilla"]:
			assert(packed.has_node("RuntimeGameVisuals/%s/Bandana" % player) == animated)
		assert(packed.get_node("DayNight").appearance != null and packed.building_fills.tile_set != null)
		assert(packed.has_node("MatchEnvironment/City") == (menu._levels[index].intro >= 3))
		assert(packed.has_node("RoundSky") == (menu._levels[index].intro == 2))
		assert(not preview.has_node("Palette"))
		assert(packed.find_children("*Impact*", "", true, false).size() == 1)
		assert(packed.find_children("RuntimeGameVisuals*", "", true, false).size() == 1)
		menu.level.select(index)
		menu.seed_field.text = "18"
		menu._on_play_pressed()
		await process_frame
		await process_frame
		var game := shell.find_child("GameController", true, false) as GameController
		_check_components(game)
		var profile: WorldProfile = game.get_parent().world_profile
		assert(game.building_generator.source_mode == packed.source_mode)
		assert(game.classic_night == menu._levels[index].night)
		assert(game.world_root.get_viewport().size == packed_view.size)
		assert(game.building_generator.building_fills.tile_set == packed.building_fills.tile_set)
		assert(game._visuals._sun.appearance == packed.get_node("DayNight").appearance)
		assert(game._audio.cue_set == profile.gameplay_cues)
		if game.environment:
			assert(game.environment.start_season == profile.initial_season)
			if game.environment.neon:
				assert(game.environment.neon.definition == packed.get_node("MatchEnvironment/City").definition)
		assert(game._audio == shell.get_node("AudioController"))
		assert(shell.find_children("*", "Camera2D", true, false).size() == 1)
		assert(shell.find_children("GameController", "", true, false).size() == 1)
		assert(game.get_parent().scene_file_path == menu._levels[index].scene.resource_path)
		if not game._is_8bit:
			assert(game._visuals._gorilla_sprites[0].atlas_coords.y == 2 * int(game.classic_night))
		if game._is_8bit and not game.sixteen_bit:
			assert(game._sky.scene_file_path.ends_with("/background_8bit.tscn"))
			var sky_sprite := game._sky.get_node("Sky") as Sprite2D
			for phase in 4:
				game.theme_controller.set_phase(phase)
				game._sky.apply_phase(game.building_generator, game._visuals)
				assert(sky_sprite.texture == game._sky.SKIES[phase])
				assert(game.building_generator.building_fills.modulate == game.theme_controller.wall_tint())
				assert(game._visuals._sun.self_modulate == game.theme_controller.sun_tint())
		var world := game.world_root
		var skyline := ["cga", "ega", "8bit"][game.building_generator.source_mode] as String
		for slot in ["Buildings", "Outlines", "Windows"]:
			var layer := world.get_node(slot) as TileMapLayer
			assert(layer.tile_set.resource_path.ends_with("/skyline-" + skyline + ".tres"))
		var sun := world.get_node("DayNight") as DayNight
		assert(game._visuals._sun == sun)
		assert(sun.appearance == packed.get_node("DayNight").appearance)
		if game.building_generator.neon_street:
			var neon = game.environment.neon
			for slot in ["Background", "Sidewalk", "Street", "Utilities"]:
				assert(neon.get_node(slot).tile_set != null)
			assert(neon.scene_file_path.ends_with("living_city.tscn") if game.biome else neon.scene_file_path.ends_with("neon_rain.tscn"))
			var slug: String = ["neon", "glassgarden", "ember", "polar"][game.biome]
			var source: String = ["neon_rain/maps", "glassgarden/glassgarden", "ember_steps/ember", "polar_harbor/polar"][game.biome]
			var layouts: Array = load("res://modes/16bit/" + source + ".gd").LAYERS
			for phase in 4:
				neon.rebuild(phase, world, neon.cornice.material)
				var light: String = ["dawn", "day", "dusk", "night"][phase]
				for i in 6:
					var plane: TileMapLayer = neon.planes[i]
					assert(plane.tile_set.resource_path.ends_with("/%s_%s.tres" % [slug, light]))
					var grid: Array = layouts[phase][i]
					var expected_cells := 0
					for y in grid.size():
						var row: Array = grid[y]
						expected_cells += 56 if i < 4 else row.size()
						for x in (56 if i < 4 else row.size()):
							var id: int = row[x % row.size()]
							assert(plane.get_cell_source_id(Vector2i(x, y)) == 0)
							assert(plane.get_cell_atlas_coords(Vector2i(x, y)) == Vector2i(id % 48, id / 48))
					assert(plane.get_used_cells().size() == expected_cells)
		var snapshot := _signature(game)
		_check_lifecycle(game, profile)
		var entry: PackedScene = menu._levels[index].scene
		print("BASELINE ", entry.resource_path, " ", hash(snapshot))
		print("PASS ", menu._levels[index].label)
		preview.free()
		game.exit_requested.emit()
		await process_frame
		await process_frame
		assert(not is_instance_valid(game))
		assert(shell.get_node("AudioController").district_players.is_empty())
		var direct: Node = menu._levels[index].instantiate_match()
		var standalone := direct.get_node("GameController") as GameController
		standalone.initial_seed = 18
		root.add_child(direct)
		await process_frame
		_check_components(standalone)
		assert(_signature(standalone) == snapshot, entry.resource_path)
		direct.queue_free()
		await process_frame
		assert(not is_instance_valid(standalone))
	shell.queue_free()
	await process_frame
	var unified := preload("res://core/match/prototype_unified.tscn").instantiate()
	assert(not unified.has_node("Palette") and not unified.has_node("GameViewportContainer/GameViewport/GameWorld"))
	unified.free()
	await process_frame
	# Let the audio mixer release playback handles after the last scene exits.
	await create_timer(0.25).timeout
	print("PASS unified components")
	quit()


func _check_components(game: GameController) -> void:
	var districts := game.world_root.find_children("MatchEnvironment", "", false, false)
	assert(districts.size() == (1 if game.sixteen_bit else 0))
	if game.sixteen_bit:
		assert(districts[0] == game.environment and game.environment.game == game)
		assert(game.environment.is_node_ready() and game.environment.hud.info.get_parent() == game.get_node("InterfaceController/WindowHUD"))
	else:
		assert(game.environment == null)
	assert(game.scene_file_path.ends_with("/prototype_game_controller.tscn"))
	var hud := game.get_node("InterfaceController/WindowHUD") as Control
	assert(hud.scene_file_path.ends_with("/window_hud.tscn"))
	for label_name in ["PlayerOneHud", "PlayerTwoHud", "BandanaHud", "RoundHud", "ScoreHud", "MatchHud", "ReplayHud", "MessageOverlay"]:
		assert(hud.get_node(label_name) is Label)
	assert(game._camera == game.world_root.get_node("GameplayCamera"))
	assert(game._camera.scene_file_path.ends_with("/gameplay_camera.tscn"))
	assert(game._audio.scene_file_path.ends_with("/prototype_audio_controller.tscn"))
	var cues := "classic_gameplay_cues.tres" if not game._is_8bit else "8bit_gameplay_cues.tres"
	assert(game._audio.cue_set.resource_path.ends_with(cues))
	assert(game._visuals == game.world_root.get_node("RuntimeGameVisuals"))
	assert(game._visuals.scene_file_path.ends_with("/animated_visuals.tscn" if game._is_8bit else "/classic_visuals.tscn"))
	var actors := game.world_root.find_children("*", "Sprite2D", true, false).filter(func(node): return node is GameVisuals.GorillaActor)
	var bananas := game.world_root.find_children("*", "Sprite2D", true, false).filter(func(node): return node is GameVisuals.BananaProjectile)
	assert(actors.size() == 2 and bananas.size() == 1)
	assert(game._visuals._gorilla_sprites.size() == 2)
	assert(game._visuals._gorilla_sprites[0] == actors[0] and game._visuals._gorilla_sprites[1] == actors[1])
	assert(game._visuals._banana == bananas[0])
	for actor in game._visuals._gorilla_sprites:
		assert(actor.scene_file_path.ends_with("/bandana_gorilla.tscn" if game._is_8bit else "/gorilla_actor.tscn"))
		var atlas := actor.tile_set.get_source(0) as TileSetAtlasSource
		assert(actor.texture == atlas.texture)
		assert(actor.region_rect == Rect2(atlas.get_tile_texture_region(actor.atlas_coords)))
	assert(game._visuals._banana.scene_file_path.ends_with("/banana_projectile.tscn"))


func _signature(game: GameController) -> Array:
	var city := game.building_generator
	return [game.classic_night, game.initial_seed, city.generated_buildings.duplicate(), city.wind,
		city.building_fills.tile_set.resource_path, city.outlines.tile_set.resource_path,
		city.windows.tile_set.resource_path, game._visuals._sun.appearance.resource_path,
		game.world_root.get_viewport().size, game._camera.zoom, game.sixteen_bit,
		city.neon_street, game.biome, is_instance_valid(game._sky)]


func _check_lifecycle(game: GameController, profile: WorldProfile) -> void:
	var match_view = game.environment
	if match_view == null:
		assert((game._sky != null) == (game._is_8bit))
		if game._sky:
			assert(game._sky.state == game.theme_controller)
	else:
		assert(match_view.scenery == match_view.get_node("City"))
		assert(match_view.find_children("*", "", false, false).filter(func(node): return node.get_script() != null and node.has_method("rebuild") and node.has_method("advance")).size() == 1)
		assert(game.state_changed.get_connections().filter(func(connection): return connection.callable == match_view.refresh).size() == 1)
	for repetition in 2:
		game.start_match(18)
		if match_view:
			for season in 4:
				var event := InputEventAction.new()
				event.action = "season"
				event.pressed = true
				assert(match_view.handle(event))
				assert(match_view.season == (profile.initial_season + season + 1) % 4)
			assert(game.environment == match_view)
			assert(game.state_changed.get_connections().filter(func(connection): return connection.callable == match_view.refresh).size() == 1)
