extends GdUnitTestSuite


enum Family { CLASSIC, EIGHT_BIT, SIXTEEN_BIT }


func _family(scene_path: String) -> Family:
	return Family.CLASSIC if scene_path.contains("/classic/") else (Family.EIGHT_BIT if scene_path.contains("/8bit/") else Family.SIXTEEN_BIT)


func test_world_tilesets() -> void:
	var base_world := preload("res://core/match/world/prototype_game_world.tscn").instantiate()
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
	get_tree().root.add_child(shell)
	get_tree().current_scene = shell
	for index in menu._levels.size():
		# Inspect the serialized composition before scripts enter the tree.
		var preview: Node = menu._levels[index].scene.instantiate(PackedScene.GEN_EDIT_STATE_MAIN)
		var packed_view: SubViewport = preview.get_node("GameViewportContainer/GameViewport")
		var packed: BuildingSkylineGenerator = packed_view.get_node("GameWorld")
		assert(packed.scene_file_path.contains("/prototype_game_mode_"))
		var mode_path: String = menu._levels[index].scene.resource_path
		var family := _family(mode_path)
		var animated := family != Family.CLASSIC
		assert(packed.has_node("RuntimeGameVisuals/AtlasImpact") == animated)
		assert(packed.has_node("RuntimeGameVisuals/BuildingImpact") == not animated)
		for player in ["Player1Gorilla", "Player2Gorilla"]:
			assert(packed.has_node("RuntimeGameVisuals/%s/Bandana" % player) == animated)
		assert(packed.get_node("DayNight").appearance != null
			and (packed.building_fills.tile_set != null) == (family != Family.SIXTEEN_BIT))
		assert(packed.has_node("MatchEnvironment/City") == (family == Family.SIXTEEN_BIT))
		assert(packed.has_node("RoundSky") == (family == Family.EIGHT_BIT))
		assert(packed.has_node("Background") == (family == Family.EIGHT_BIT))
		assert(not preview.has_node("Palette"))
		assert(packed.find_children("*Impact*", "", true, false).size() == 1)
		assert(packed.find_children("RuntimeGameVisuals*", "", true, false).size() == 1)
		menu.level.select(index)
		menu.seed_field.text = "18"
		menu._on_play_pressed()
		await get_tree().process_frame
		await get_tree().process_frame
		var game := shell.find_child("GameController", true, false) as GameController
		_check_components(game)
		var profile: WorldProfile = game.get_parent().world_profile
		assert(packed.get_script() == [ClassicSkyline, ApartmentSkyline, GridSkyline][family])
		assert(game.building_generator.layout == packed.layout and packed.layout != null)
		assert(packed.layout.resource_path.begins_with("res://modes/"))
		assert(game.world_root.get_viewport().size == packed_view.size)
		assert(game.building_generator.building_fills.tile_set == packed.building_fills.tile_set)
		assert(game._visuals._sun.appearance == packed.get_node("DayNight").appearance)
		assert(game._audio.cue_set == profile.gameplay_cues)
		if family == Family.SIXTEEN_BIT:
			assert(game.environment.start_season == packed.get_node("MatchEnvironment").initial_season)
			if "definition" in game.environment.scenery:
				assert(game.environment.scenery.definition == packed.get_node("MatchEnvironment/City").definition)
		assert(game._audio == shell.get_node("AudioController"))
		assert(shell.find_children("*", "Camera2D", true, false).size() == 1)
		assert(shell.find_children("GameController", "", true, false).size() == 1)
		assert(game.get_parent().scene_file_path == menu._levels[index].scene.resource_path)
		if family == Family.CLASSIC:
			var night := mode_path.ends_with("_night.tscn")
			assert(night == (menu._levels[index].label as String).ends_with("Night"))
			assert((game.building_generator as ClassicSkyline).tile_row == int(night))
			assert(game._visuals._gorilla_sprites[0].atlas_coords.y == 2 * int(night))
		if family == Family.EIGHT_BIT:
			var sky = game.environment
			assert(sky.scene_file_path.ends_with("/round_sky.tscn"))
			assert(not sky.has_node("Sky"))
			var background := game.world_root.get_node("Background") as TileMapLayer
			assert(background.z_index < 0 and background.tile_set == packed.get_node("Background").tile_set)
			for phase in 4:
				sky.theme.set_phase(phase)
				sky._apply_phase(game.building_generator, game._visuals)
				assert(background.get_used_cells() == [Vector2i.ZERO])
				var picture := background.tile_set.get_source(background.get_cell_source_id(Vector2i.ZERO)) as TileSetAtlasSource
				assert(picture.texture.resource_path.get_file() == ["sunrise", "day", "sunset", "night"][phase] + ".png")
				assert(Vector2(picture.texture.get_size()) == game.building_generator.layout.world_size)
				assert(game.building_generator.building_fills.modulate == sky.theme.wall_tint())
				assert(game._visuals._sun.self_modulate == sky.theme.sun_tint())
		var world := game.world_root
		var skyline := "8bit" if family != Family.CLASSIC else ("cga" if mode_path.contains("/cga/") else "ega")
		for slot in ["Buildings", "Outlines", "Windows"]:
			var layer := world.get_node(slot) as TileMapLayer
			if family == Family.SIXTEEN_BIT:
				# The city scene draws the buildings instead.
				assert(layer.tile_set == null and layer.get_child_count() == 0)
			else:
				assert(layer.tile_set.resource_path.ends_with("/skyline-" + skyline + ".tres"))
		var sun := world.get_node("DayNight") as DayNight
		assert(game._visuals._sun == sun)
		assert(sun.appearance == packed.get_node("DayNight").appearance)
		var street := ["neon_rain", "glassgarden", "ember_steps", "polar_harbor"].find(mode_path.split("/")[4])
		if street >= 0:
			var neon = game.environment.scenery
			for slot in ["Background", "Sidewalk", "Street", "Utilities"]:
				assert(neon.get_node(slot).tile_set != null)
			assert(neon.scene_file_path.ends_with(["neon_rain.tscn", "glassgarden_city.tscn", "ember_city.tscn", "polar_city.tscn"][street]))
			var slug: String = ["neon", "glassgarden", "ember", "polar"][street]
			var source: String = ["neon_rain/maps", "glassgarden/glassgarden", "ember_steps/ember", "polar_harbor/polar"][street]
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
		_check_lifecycle(game)
		var entry: PackedScene = menu._levels[index].scene
		print("BASELINE ", entry.resource_path, " ", hash(snapshot))
		print("PASS ", menu._levels[index].label)
		preview.free()
		game.exit_requested.emit()
		await get_tree().process_frame
		await get_tree().process_frame
		assert(not is_instance_valid(game))
		assert(shell.get_node("AudioController").district_players.is_empty())
		var direct: Node = menu._levels[index].instantiate_match()
		var standalone := direct.get_node("GameController") as GameController
		standalone.initial_seed = 18
		get_tree().root.add_child(direct)
		await get_tree().process_frame
		_check_components(standalone)
		assert(_signature(standalone) == snapshot, entry.resource_path)
		direct.queue_free()
		await get_tree().process_frame
		assert(not is_instance_valid(standalone))
	shell.queue_free()
	await get_tree().process_frame
	var unified := preload("res://core/match/prototype_unified.tscn").instantiate()
	assert(not unified.has_node("Palette") and not unified.has_node("GameViewportContainer/GameViewport/GameWorld"))
	unified.free()
	await get_tree().process_frame
	# Let the audio mixer release playback handles after the last scene exits.
	await get_tree().create_timer(0.25).timeout


func _check_components(game: GameController) -> void:
	var family := _family(game.get_parent().scene_file_path)
	var environments := game.world_root.get_children().filter(func(node: Node) -> bool: return node is ModeEnvironment)
	assert(environments.size() == 1 and environments[0] == game.environment and game.environment.game == game)
	if family == Family.SIXTEEN_BIT:
		assert(game.environment.name == "MatchEnvironment" and game.environment.is_node_ready())
		assert(game.environment.hud.info.get_parent() == game.get_node("InterfaceController/WindowHUD"))
	assert(game.scene_file_path.ends_with("/prototype_game_controller.tscn"))
	var hud := game.get_node("InterfaceController/WindowHUD") as Control
	assert(hud.scene_file_path.ends_with("/window_hud.tscn"))
	for label_name in ["PlayerOneHud", "PlayerTwoHud", "KeysHud", "HelpHud", "RoundHud", "ScoreHud", "MatchHud", "ReplayHud", "MessageOverlay"]:
		assert(hud.get_node(label_name) is Label)
	assert(game._camera == game.world_root.get_node("GameplayCamera"))
	assert(game._camera.scene_file_path.ends_with("/gameplay_camera.tscn"))
	assert(game._audio.scene_file_path.ends_with("/prototype_audio_controller.tscn"))
	var cues := ["classic", "8bit", "16bit"][family] + "_gameplay_cues.tres" as String
	assert(game._audio.cue_set.resource_path.ends_with(cues))
	assert(game._visuals == game.world_root.get_node("RuntimeGameVisuals"))
	assert(game._visuals.scene_file_path.get_file().begins_with("visuals"))
	var actors := game.world_root.find_children("*", "Sprite2D", true, false).filter(func(node): return node is GameVisuals.GorillaActor)
	var bananas := game.world_root.find_children("*", "Sprite2D", true, false).filter(func(node): return node is GameVisuals.BananaProjectile)
	assert(actors.size() == 2 and bananas.size() == 1)
	assert(game._visuals._gorilla_sprites.size() == 2)
	assert(game._visuals._gorilla_sprites[0] == actors[0] and game._visuals._gorilla_sprites[1] == actors[1])
	assert(game._visuals._banana == bananas[0])
	for actor in game._visuals._gorilla_sprites:
		assert(actor.scene_file_path.ends_with("/gorilla.tscn"))
		var atlas := actor.tile_set.get_source(0) as TileSetAtlasSource
		assert(actor.texture == atlas.texture)
		assert(actor.region_rect == Rect2(atlas.get_tile_texture_region(actor.atlas_coords)))
	assert(game._visuals._banana.scene_file_path.ends_with("/banana_projectile.tscn"))


func _signature(game: GameController) -> Array:
	var city := game.building_generator
	return [game.initial_seed, city.generated_buildings.duplicate(), city.wind,
		city.building_fills.tile_set, city.outlines.tile_set, city.windows.tile_set, game._visuals._sun.appearance.resource_path,
		game.world_root.get_viewport().size, game._camera.zoom,
		city.layout.resource_path, game.environment.scene_file_path]


func _check_lifecycle(game: GameController) -> void:
	var match_view = game.environment
	var seasonal := _family(game.get_parent().scene_file_path) == Family.SIXTEEN_BIT
	if seasonal:
		assert(match_view.scenery == match_view.get_node("City"))
		assert(match_view.find_children("*", "", false, false).filter(func(node): return node.get_script() != null and node.has_method("rebuild") and node.has_method("advance")).size() == 1)
		assert(game.state_changed.get_connections().filter(func(connection): return connection.callable == match_view.refresh).size() == 1)
	for repetition in 2:
		game.start_match(18)
		if seasonal:
			for season in 4:
				var event := InputEventAction.new()
				event.action = "season"
				event.pressed = true
				assert(match_view.handle(event))
				assert(match_view.season == (match_view.initial_season + season + 1) % 4)
			assert(game.environment == match_view)
			assert(game.state_changed.get_connections().filter(func(connection): return connection.callable == match_view.refresh).size() == 1)
