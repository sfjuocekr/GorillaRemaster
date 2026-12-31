extends Node

# Each pair is the original small pane followed by one wide room.
# W = wall, s/S = small/wide shadows, F = floor, G = small-pane glow.
const WINDOW_PAIR := [
	"........................",
	"########################",
	"#ssssss##SSSSSSSSSSSSSS#",
	"#WWWWWW##WWWWWWWWWWSSSS#",
	"#WGGGWW##WWWWWWWWWWSSSS#",
	"#WWWWWW##WWWWWWWWWWSSSS#",
	"#WWWWWW##WWWWWWWWWWSSSS#",
	"#WWWWWW##WWWWWWWWWWSSSS#",
	"#WWWWss##WWWWWWWWWWSSSS#",
	"#WWWWss##FFFFFFFFFFSSSS#",
	"#WWWW#s##FFFFFFFFFFFFSS#",
	"#WWWW#s##FFFFFFFFFFFFFF#",
	"########################",
	"========================",
	"------------------------",
	"._______._______________",
]


func _check_windows(atlas: Image, sprites: Dictionary) -> bool:
	var families := ["teal", "brick", "blue"]
	var sill_shades := [0x004058ff, 0xa81000ff, 0x0000bcff]
	for row: int in range(families.size()):
		for dark: bool in [false, true]:
			var start: int = 80 if dark else 56
			var colors := {
				".": 0, "#": 0x000000ff, "=": 0xf8f8f8ff, "-": 0xbcbcbcff, "_": sill_shades[row],
				"s": 0x000000ff if dark else 0xac7c00ff,
				"W": 0x004058ff if dark else 0xf8b800ff, "G": 0x008888ff if dark else 0xfce0a8ff,
				"S": 0x0000bcff if dark else 0xac7c00ff, "F": 0x008888ff if dark else 0xf8d878ff,
			}
			for size_name: String in ["small", "wide"]:
				var key: String = families[row] + "_window_" + size_name + ("_dark" if dark else "")
				var x: int = start if size_name == "small" else start + 8
				var width: int = 8 if size_name == "small" else 16
				assert(PackedInt32Array(sprites[key].px) == PackedInt32Array([x, row * 16, width, 16]), key)
				assert(PackedInt32Array(sprites[key].tiles) == PackedInt32Array([x >> 3, row * 2, width >> 3, 2]), key)
			for y: int in range(16):
				for dx: int in range(24):
					var pixel := Vector2i(start + dx, row * 16 + y)
					var ink: String = WINDOW_PAIR[y][dx]
					assert(atlas.get_pixelv(pixel).to_rgba32() == colors[ink], "Window pixel %s" % pixel)
	return true


func _check_launch_camera(game: GameController) -> void:
	for player: int in range(2):
		for fps: int in [30, 60, 120]:
			game.start_match(12345)
			game.wind = 0
			game.active_player_index = player
			# Test away from the level limits, where clamping cannot hide a reversal.
			game.gorilla_positions[player] = Vector2(640, 100)
			game._visuals.place_gorillas(game.gorilla_positions)
			game._focus_active_player()
			game._fire_shot()
			var direction := 1.0 if player == 0 else -1.0
			var previous := game._camera.position.x
			for tick: int in range(fps):
				game._process(1.0 / fps)
				assert(game.phase == GameController.Phase.PROJECTILE)
				if tick == fps / 6 - 1:
					assert(is_equal_approx(game._visuals._banana.rotation, PI / 2.0))
				var movement := direction * (game._camera.position.x - previous)
				assert(movement >= 0.0, "Launch camera moved backward")
				assert(movement <= absf(game._projectile_velocity.x) * 2.0 / fps + 0.001, "Launch camera jumped")
				previous = game._camera.position.x
			assert(is_equal_approx(previous, game._visuals._banana.position.x))
			assert(is_equal_approx(game._projectile_elapsed, 2.0))


func _ready() -> void:
	var scene: Node = (load("res://scenes/prototype/modes/prototype_8bit.tscn") as PackedScene).instantiate()
	add_child(scene)
	var viewport: SubViewport = scene.get_node("GameViewportContainer/GameViewport")
	var world: BuildingSkylineGenerator = viewport.get_node("GameWorld")
	var game: GameController = scene.get_node("GameController")
	var visuals: GameVisuals = game._visuals
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/8bit/textures/nes-atlas.json"))
	var atlas_image: Image = GameVisuals.ATLAS_8BIT.get_image()
	assert(_check_windows(atlas_image, manifest.sprites))
	var pose_names: Array[String] = ["idle_a", "idle_b", "left_up", "right_up", "both_down"]
	for frame: int in range(pose_names.size()):
		var base: String = "gorilla_" + pose_names[frame]
		assert(PackedInt32Array(manifest.sprites[base].px) == PackedInt32Array([frame * 32, 112, 32, 32]))
		assert(PackedInt32Array(manifest.sprites[base + "_facing_left"].px) == PackedInt32Array([frame * 32, 144, 32, 32]))
		assert(PackedInt32Array(manifest.sprites[base].tiles) == PackedInt32Array([frame * 4, 14, 4, 4]))
		assert(PackedInt32Array(manifest.sprites[base + "_facing_left"].tiles) == PackedInt32Array([frame * 4, 18, 4, 4]))
		for y: int in range(32):
			for x: int in range(32):
				assert(atlas_image.get_pixel(frame * 32 + x, 112 + y) == atlas_image.get_pixel(frame * 32 + 31 - x, 144 + y))
	for row: int in [112, 144]:
		var soles := atlas_image.get_region(Rect2i(0, row + 29, 32, 3))
		assert(soles.get_pixel(6, 2).a == 1.0 and soles.get_pixel(25, 2).a == 1.0)
		assert(soles.get_data() == atlas_image.get_region(Rect2i(32, row + 29, 32, 3)).get_data())
	assert(viewport.size == Vector2i(640, 480))
	assert(scene.find_children("*", "Camera2D", true, false).size() == 1)
	assert(game.get_parent() == scene and game.world_root == world and world.source_mode == 2)
	assert(game.get_node("AudioController").cue_set.resource_path == "res://resources/audio/8bit_gameplay_cues.tres")
	var music: AudioStreamPlayer = game.get_node("AudioController/Music")
	assert(music.playing and (game.get_node("ThemeController") as ThemeController).phase == game._starting_phase)
	assert(game._last_tracks[game._starting_phase] in game.audio_config.phase_playlists[game._starting_phase].tracks)
	for playlist: MusicPlaylist in game.audio_config.phase_playlists:
		for track: AudioStream in playlist.tracks:
			var wav := track as AudioStreamWAV
			assert(wav != null and wav.get_length() > 0)
	for line in [931, 267, 475, 1138, 1141]:
		assert(game.get_node("AudioController")._entries[line].player.stream.resource_path == "res://assets/8bit/audio/play-%d.wav" % line)
	assert(scene.get_node("ViewportController").get_parent() == scene)
	assert(scene.get_node("GameViewportContainer").texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST)
	var hud: InterfaceController = game.get_node("InterfaceController")
	var backdrop := hud._message_label.get_theme_stylebox("normal") as StyleBoxFlat
	assert(backdrop.bg_color == scene.get_node("Background").color)
	assert(game._screen_size == Vector2(640, 480) and game._world_size == Vector2(1280, 480))
	assert(is_equal_approx(game._gravity_scale, 480.0 / 350.0))
	assert(world.destruction_image.get_size() == Vector2i(1280, 480))
	assert(game._camera != null and game._camera.enabled and game._camera.get_parent() == world)
	assert(game._camera_center_for(0.0) == 320.0 and game._camera_center_for(1280.0) == 960.0)
	assert(game._camera.position.x >= 320.0 and game._camera.position.x <= 960.0)
	assert(not game._projectile_left_world(Vector2(650, 200)))
	assert(game._projectile_left_world(Vector2(1293, 200)))
	var saved_wind: int = game.wind
	game.wind = 7
	game._set_camera_target(1280.0)
	assert(game._camera.position == Vector2(960, 240))
	assert(is_equal_approx(visuals.wind_indicator.shaft.polygon[0].x, 960.0))
	game.wind = saved_wind
	game._set_camera_target(game.gorilla_positions[0].x)
	assert(visuals._gorilla_sprites[0].atlas_coords == Vector2i(0, 0))
	assert(visuals._gorilla_sprites[1].atlas_coords == Vector2i(0, 1))
	game._process(0.49)
	assert(visuals._gorilla_sprites[0].atlas_coords == Vector2i(0, 0))
	game._process(0.02)
	for index: int in range(2):
		assert(visuals._gorilla_sprites[index].atlas_coords == Vector2i(1, index))
	game.confirmation = GameController.Confirmation.RESTART
	game._process(1.0)
	assert(visuals._gorilla_sprites[0].atlas_coords == Vector2i(1, 0))
	game.confirmation = GameController.Confirmation.NONE
	game._process(0.49)
	assert(visuals._gorilla_sprites[0].atlas_coords == Vector2i(0, 0))
	visuals.hide_gorilla(1)
	game._process(0.5)
	assert(not visuals._gorilla_sprites[1].visible and visuals._gorilla_sprites[1].atlas_coords == Vector2i(0, 1))
	game.start_match(12345)
	var roof_center: Vector2 = game._gorilla_position_for_building(Rect2i(0, 100, 40, 100), Rect2i(40, 100, 40, 100))
	assert(roof_center.y + visuals.gorilla_frame_size().y * 0.5 == 100.0)
	for index: int in range(2):
		var planted_position: Vector2 = visuals._gorilla_sprites[index].position
		game.active_player_index = index
		visuals.advance_idle(0.5)
		game._fire_shot()
		assert(visuals._gorilla_sprites[1 - index].atlas_coords.x == 0)
		assert(game.phase == GameController.Phase.PROJECTILE)
		# The outside arm rises without changing the idle facing row.
		assert(visuals._gorilla_sprites[index].atlas_coords == Vector2i(2, index))
		assert(visuals._gorilla_sprites[index].position == planted_position)
		assert(visuals._banana.position == visuals._gorilla_sprites[index].position + Vector2(16, 16) + Vector2(-13 if index == 0 else 13, -9))
	visuals._banana.position = Vector2(320, -1000)
	game._projectile_velocity = Vector2.ZERO
	game._process(0.6)
	for frozen_phase: GameController.Phase in [GameController.Phase.PROJECTILE, GameController.Phase.IMPACT_PAUSE, GameController.Phase.TURN_PAUSE, GameController.Phase.ROUND_PAUSE, GameController.Phase.MATCH_OVER]:
		game.phase = frozen_phase
		game._phase_timer = 5.0
		game._process(0.6)
		for index: int in range(2):
			assert(visuals._gorilla_sprites[index].atlas_coords == Vector2i(2 if index == 1 else 0, index))
	game.start_match(12345)
	var sky_y := 176 if (game.get_node("ThemeController") as ThemeController).phase == 3 else 48
	assert((visuals._sun.tile_set.get_source(0) as TileSetAtlasSource).texture == GameVisuals.ATLAS_8BIT)
	assert(visuals._sun.tile_set.tile_size == Vector2i(48, 48))
	assert(visuals._sun.position.x == 616 and visuals._sun.position.y >= 8)
	var sun_image: Image = GameVisuals.ATLAS_8BIT.get_image()
	for frame: int in range(2):
		visuals.set_sun_reacting(frame == 1)
		assert(visuals._sun.get_cell_atlas_coords(Vector2i.ZERO) == Vector2i(frame, 0))
		for y: int in range(48):
			for x: int in range(48):
				var point := visuals._sun.position + Vector2(x + 0.5, y + 0.5)
				assert(visuals._point_is_sun_color(point) == (sun_image.get_pixel(x + frame * 48, y + sky_y).a > 0.5))
		assert(not visuals._point_is_sun_color(visuals._sun.position + Vector2(48, 24)))
	assert(visuals._banana.region_rect == Rect2(120, 0, 8, 8))
	assert(visuals._banana.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST)
	visuals.set_sun_reacting(false)
	assert(visuals._sun.get_cell_atlas_coords(Vector2i.ZERO) == Vector2i.ZERO)
	game.start_match(12345)
	var buildings: Array[Rect2i] = world.generated_buildings.duplicate()
	var positions: Array[Vector2] = game.gorilla_positions.duplicate()
	var wind: int = game.wind
	for position: Vector2 in positions:
		var on_roof: bool = false
		for building: Rect2i in buildings:
			if is_equal_approx(position.y + 16.0, float(building.position.y)) and position.x >= building.position.x and position.x < building.end.x:
				on_roof = true
		assert(on_roof)
	var center: Vector2 = Vector2(buildings[0].position) + Vector2(buildings[0].size) * 0.5
	assert(world.contains_solid_at(center))
	game._clear_crater(center)
	assert(not world.contains_solid_at(center))
	game.start_match(12345)
	assert(world.generated_buildings == buildings and game.gorilla_positions == positions and game.wind == wind)
	game._set_camera_target(0.0)
	assert(game._camera.position.x == 320.0)
	game._set_camera_target(1280.0)
	assert(game._camera.position.x == 960.0)
	game._projectile_velocity = Vector2.ZERO
	visuals._banana.position = Vector2(1200, -1000)
	game._advance_projectile(0.01)
	assert(game._camera.position.x == 960.0, "The 8-bit camera should follow the banana and clamp at the far edge")
	game._projectile_owner = 0
	game._handoff_turn()
	assert(game.active_player_index == 1)
	assert(game._camera.position.x == game._camera_center_for(positions[1].x))
	game.start_match(12345)
	game._projectile_owner = 0
	game._begin_impact_pause(Vector2(640, 200), GameController.ImpactResolution.MISS)
	game._impact_elapsed = 1.0 / 48.0
	game._apply_impact_camera_shake()
	assert(game.phase == GameController.Phase.IMPACT_PAUSE and game.active_player_index == 0)
	assert(game._camera.offset.x == 2.0, "Impact shake should offset the camera a couple of pixels horizontally")
	game._process(0.25)
	assert(game.phase == GameController.Phase.IMPACT_PAUSE and game.active_player_index == 0)
	game._process(0.25)
	assert(game.phase == GameController.Phase.TURN_PAUSE and game.active_player_index == 1)
	game.start_match(12345)
	assert(world.contains_solid_at(center))
	game._projectile_owner = 0
	game._owner_was_cleared = true
	assert(game._gorilla_at_sample(game._visuals.gorilla_collision_bounds(1).get_center()) == 1)
	assert(game._gorilla_at_sample(game._visuals.gorilla_collision_bounds(1).end + Vector2.ONE) == -1)
	game._fire_shot()
	assert(game.phase == GameController.Phase.PROJECTILE)
	var roof := positions[1] + Vector2.DOWN * 17
	assert(world.contains_solid_at(roof))
	var hit_center: Vector2 = visuals.gorilla_collision_bounds(1).get_center()
	game._resolve_gorilla_hit(1)
	assert(not world.contains_solid_at(roof))
	assert(world.contains_solid_at(positions[1] + Vector2.DOWN * 41))
	assert(game.player_one.score == 1 and game.active_player_index == 0)
	assert(game.phase == GameController.Phase.IMPACT_PAUSE)
	assert(game._camera.position.x == game._camera_center_for(hit_center.x))
	assert(visuals._hit_burst.visible and visuals._hit_burst.position == hit_center)
	assert(visuals._gorilla_sprites[0].atlas_coords == Vector2i(2, 0))
	game._process(0.25)
	assert(game.phase == GameController.Phase.IMPACT_PAUSE and game.active_player_index == 0)
	game._process(0.25)
	assert(game.phase == GameController.Phase.VICTORY_DANCE and game.active_player_index == 1)
	assert(not visuals._hit_burst.visible and not visuals._impact_sprite.visible)
	assert(visuals._gorilla_sprites[0].atlas_coords == Vector2i(2, 0))
	game._advance_victory_dance(0.2)
	assert(visuals._gorilla_sprites[0].atlas_coords == Vector2i(3, 0))
	game._start_victory_dance(1)
	for frame: int in [64, 96, 128]:
		assert(visuals._gorilla_sprites[1].atlas_coords == Vector2i(frame / 32, 1))
		game._advance_victory_dance(0.2)
	game.start_match(12345)
	assert(game.player_one.score == 0 and game.active_player_index == 0)
	_check_launch_camera(game)
	for speed: int in [10, 60, 120]:
		game.start_match(12345)
		game.player_one.velocity = speed
		game._fire_shot()
		visuals._banana.position = Vector2(640, -200)
		game._advance_projectile(0.15)
		var turns: int = {10: 0, 60: 1, 120: 2}[speed]
		assert(is_equal_approx(visuals._banana.rotation, turns * PI / 2.0))
	var original_appearance: Resource = visuals._banana.appearance
	var tuned_appearance: Resource = original_appearance.duplicate()
	tuned_appearance.reference_speed = 120.0
	tuned_appearance.minimum_rate = 0.25
	tuned_appearance.maximum_rate = 2.0
	visuals._banana.appearance = tuned_appearance
	game.start_match(12345)
	game.player_one.velocity = 60
	game._fire_shot()
	visuals._banana.position = Vector2(640, -200)
	game._advance_projectile(0.25)
	assert(is_equal_approx(visuals._banana.rotation, PI / 2.0))
	visuals._banana.appearance = original_appearance
	game.start_match(12345)
	game.round_count = 8
	var tracks := {}
	var colors := {}
	for step: int in range(8):
		var expected := (game._starting_phase + step) % 4
		assert((game.get_node("ThemeController") as ThemeController).phase == expected)
		var band := (game.get_node("ThemeController") as ThemeController).window_color()
		assert(scene.get_node("Background").color == band and backdrop.bg_color == band)
		var source := 1 if expected == 3 else 0
		assert(visuals._sun.get_cell_source_id(Vector2i.ZERO) == source and visuals._sun.get_cell_atlas_coords(Vector2i.ZERO) == Vector2i.ZERO)
		game._check_sun_sample(visuals._sun.position + Vector2(24, 24))
		assert(visuals._sun.get_cell_source_id(Vector2i.ZERO) == source and visuals._sun.get_cell_atlas_coords(Vector2i.ZERO) == Vector2i(1, 0))
		game._reset_sun_after_shot()
		assert(visuals._sun.get_cell_source_id(Vector2i.ZERO) == source and visuals._sun.get_cell_atlas_coords(Vector2i.ZERO) == Vector2i.ZERO)
		colors[world.building_fills.modulate] = true
		var title: AudioStream = game._last_tracks[expected]
		assert(music.playing and title in game.audio_config.phase_playlists[expected].tracks)
		assert(tracks.get(expected) != title)
		tracks[expected] = title
		game.phase = GameController.Phase.ROUND_PAUSE
		game._phase_timer = 0.0
		game._process(0.1)
	assert(colors.size() == 4 and game.phase == GameController.Phase.MATCH_OVER)
	music.seek(music.stream.get_length() - 0.25)
	await get_tree().create_timer(0.7).timeout
	assert(music.playing and music.get_playback_position() < music.stream.get_length() - 0.25, "music must continue across the loop boundary")
	print("8-bit prototype checks passed")
	scene.queue_free()
