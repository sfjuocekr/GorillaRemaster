extends GdUnitTestSuite

const GORILLA_CGA: Texture2D = preload("res://modes/classic/cga/art/gorilla-cga-sheet.png")
const GORILLA_EGA: Texture2D = preload("res://modes/classic/ega/art/gorilla-ega-sheet.png")
const EGA := "res://modes/classic/ega/prototype_EGA.tscn"
const CGA := "res://modes/classic/cga/night/prototype_CGA_night.tscn"


func test_settings_apply_before_the_match_starts() -> void:
	var scene: Node = load("res://modes/classic/ega/prototype_EGA.tscn").instantiate()
	var game: GameController = scene.get_node("GameController")
	game.aim_values().aim_min = 20.0
	game.aim_values().aim_max = 70.0
	game.aim_values().aim_default = 30.0
	game.aim_values().velocity_min = 25.0
	game.aim_values().velocity_max = 80.0
	game.aim_values().velocity_default = 40.0
	game.gameplay_values().banana_frame_duration = 0.3
	game.gameplay_values().idle_frame_duration = 0.7
	game.impact_values().step_duration = 0.2
	get_tree().root.add_child(scene)
	assert(game.player_one.angle_degrees == 30.0 and game.player_two.velocity == 40.0)
	game.player_one.angle_degrees = 20.0
	_tap(game, _key_press(KEY_RIGHT))
	assert(game.player_one.angle_degrees == 20.0)
	game.player_one.velocity = 80.0
	_tap(game, _key_press(KEY_UP))
	assert(game.player_one.velocity == 80.0)
	assert(game._visuals.banana_frame_duration == 0.3)
	assert(game._visuals.idle_frame_duration == 0.7)
	assert(game._visuals.impact_step_duration == 0.2)
	game.start_match(123)
	assert(game.player_one.angle_degrees == 30.0 and game.player_one.velocity == 40.0)
	scene.free()


func test_gorilla_sheets_are_mirrored_with_still_legs() -> void:
	for sheet: Texture2D in [GORILLA_CGA, GORILLA_EGA]:
		var image := sheet.get_image()
		# Ignore RGB padding added by the importer under transparent pixels.
		for y: int in range(image.get_height()):
			for x: int in range(image.get_width()):
				if image.get_pixel(x, y).a == 0.0:
					image.set_pixel(x, y, Color.TRANSPARENT)
		var leg_y := 28 if sheet == GORILLA_CGA else 23
		for pose: int in range(3):
			var cell := image.get_region(Rect2i(pose * 32, 0, 32, 32))
			var legs := Rect2i(0, leg_y, 32, 32 - leg_y)
			assert(not (cell.get_region(legs).get_data() != image.get_region(legs).get_data()))
			cell.flip_x()
			assert(not (cell.get_data() != image.get_region(Rect2i(pose * 32, 32, 32, 32)).get_data()))


func test_ega_gorilla_returns_to_idle_after_a_miss() -> void:
	var controller := _open(EGA)
	_check_ega_player_one_idle(controller, "initial match setup")
	_check_ega_idle_after_missed_shot(controller)


func test_ega_scene_is_wired_up() -> void:
	var controller := _open(EGA)
	var prototype: Node = controller.get_parent()
	var viewport_container: SubViewportContainer = prototype.get_node("GameViewportContainer")
	var viewport: SubViewport = viewport_container.get_node("GameViewport")
	var world: Node2D = viewport.get_node("GameWorld")
	var generator := world as BuildingSkylineGenerator
	assert(controller._visuals.get_parent() == world and controller._visuals.name == "RuntimeGameVisuals")
	assert(controller._visuals.position == Vector2.ZERO)
	assert(controller._visuals.get_node("BuildingImpact").z_index == 7)
	assert(world.get_node("DayNight").z_index == -1)
	assert(controller._visuals.get_node("Player1Gorilla").z_index == 4)
	assert(controller._visuals.get_node("BananaProjectile").z_index == 6)
	assert(viewport_container.size == Vector2(640.0, 350.0))
	assert(viewport.size == Vector2i(640, 350))
	assert(controller.get_parent() == prototype)
	assert(controller.get_parent() != viewport)
	assert(controller.get_node("InterfaceController") is InterfaceController)
	assert(not viewport_container.is_ancestor_of(controller))
	assert(prototype.find_children("*", "Camera2D", true, false).size() == 1)
	assert(world.get_parent() == viewport)
	assert(controller.building_generator == generator)
	assert(controller.world_root == world)
	assert(controller.phase == GameController.Phase.AIMING)
	assert(controller.active_player_index == 0)
	assert(controller.player_one != controller.player_two)
	assert(controller.gorilla_positions.size() == 2)
	assert(generator.generated_buildings.size() >= 4)
	assert(generator.random_seed == controller.match_seed)


func test_tosses_face_the_right_way(path: String, test_parameters := [[EGA], [CGA]]) -> void:
	_check_toss_orientation(_open(path))


func test_sun_is_drawn_and_reacts(path: String, texture: String, middle: float, test_parameters := [
	[EGA, "res://modes/classic/ega/art/sun-ega-sheet.png", 320.0],
	[CGA, "res://modes/classic/cga/art/sun-cga-sheet.png", 160.0],
]) -> void:
	var controller := _open(path)
	controller.start_match()
	_check_sun_rendering(controller, load(texture), middle)


func test_restart_asks_first_and_resets_the_match() -> void:
	var controller := _open(EGA)
	var generator := controller.building_generator
	var previous_seed: int = controller.match_seed
	for iteration: int in range(3):
		controller.start_match()
		assert(controller.match_seed != previous_seed)
		assert(generator.random_seed == controller.match_seed)
		previous_seed = controller.match_seed
	var restart: InputEventKey = InputEventKey.new()
	restart.pressed = true
	restart.keycode = KEY_R
	controller.phase = GameController.Phase.MATCH_OVER
	controller._unhandled_input(restart)
	assert(controller.confirmation == GameController.Confirmation.RESTART)
	assert(controller.match_seed == previous_seed)
	restart.keycode = KEY_Y
	controller._unhandled_input(restart)
	assert(controller.match_seed != previous_seed)
	assert(generator.random_seed == controller.match_seed and controller.round_number == 1)
	controller.player_one.score = 2
	controller.player_two.score = 1
	controller.player_one.angle_degrees = 20.0
	controller.player_two.velocity = 100.0
	controller.round_number = 3
	previous_seed = controller.match_seed
	restart.keycode = KEY_R
	controller._unhandled_input(restart)
	restart.keycode = KEY_Y
	controller._unhandled_input(restart)
	assert(controller.match_seed != previous_seed and controller.round_number == 1)
	assert(controller.player_one.score == 0 and controller.player_two.score == 0)
	assert(controller.player_one.angle_degrees == 45.0 and controller.player_two.angle_degrees == 45.0)
	assert(controller.player_one.velocity == 60.0 and controller.player_two.velocity == 60.0)


func test_confirmation_freezes_the_match() -> void:
	var controller := _open(EGA)
	var restart := _key_press(KEY_E)
	for saved_phase: GameController.Phase in [GameController.Phase.AIMING, GameController.Phase.PROJECTILE, GameController.Phase.TURN_PAUSE, GameController.Phase.VICTORY_DANCE, GameController.Phase.ROUND_PAUSE, GameController.Phase.MATCH_OVER]:
		controller.phase = saved_phase
		controller._round.phase_timer = 0.37
		var position_before: Vector2 = controller._visuals._banana.position
		var elapsed_before: float = controller._projectile_elapsed
		var angle_before: float = controller.player_one.angle_degrees
		restart.keycode = KEY_E
		controller._unhandled_input(restart)
		assert(controller.confirmation == GameController.Confirmation.EXIT)
		restart.keycode = KEY_RIGHT
		controller._unhandled_input(restart)
		restart.keycode = KEY_SPACE
		controller._unhandled_input(restart)
		controller._process(2.0)
		assert(controller.phase == saved_phase and controller._round.phase_timer == 0.37)
		assert(controller._visuals._banana.position == position_before and controller._projectile_elapsed == elapsed_before)
		assert(controller.player_one.angle_degrees == angle_before)
		restart.keycode = KEY_N
		controller._unhandled_input(restart)
		assert(controller.confirmation == GameController.Confirmation.NONE and controller.phase == saved_phase and controller._round.phase_timer == 0.37)


func test_exit_asks_first() -> void:
	var controller := _open(EGA)
	var restart := _key_press(KEY_E)
	controller.exit_requested.disconnect(controller._return_to_menu)
	controller.exit_requested.connect(_on_exit_requested)
	restart.keycode = KEY_E
	controller._unhandled_input(restart)
	restart.keycode = KEY_Y
	controller._unhandled_input(restart)
	assert(exit_count == 1 and controller.confirmation == GameController.Confirmation.NONE)


func test_rounds_follow_the_match_seed() -> void:
	var controller := _open(EGA)
	var generator := controller.building_generator
	controller.start_match()
	var match_seed: int = controller.match_seed
	controller.round_number = 2
	controller._begin_round()
	assert(controller.match_seed == match_seed)
	assert(generator.random_seed == (match_seed + 7919) % 2147483647)
	var round_layout: Array[Dictionary] = [_snapshot(generator.building_fills), _snapshot(generator.outlines), _snapshot(generator.windows)]
	var round_wind: int = controller.wind
	controller._begin_round()
	assert(controller.match_seed == match_seed and controller.wind == round_wind)
	assert(round_layout == [_snapshot(generator.building_fills), _snapshot(generator.outlines), _snapshot(generator.windows)])
	assert(controller.wind == generator.wind and controller.wind >= -15 and controller.wind <= 15)
	assert(controller.gorilla_positions.size() == 2)


func test_aim_keys_change_only_the_active_player() -> void:
	var controller := _open(EGA)
	var player_two_angle: float = controller.player_two.angle_degrees
	controller.player_one.angle_degrees += 1.0
	assert(controller.player_two.angle_degrees == player_two_angle)
	controller.player_one.angle_degrees -= 1.0
	var angle_input: InputEventKey = InputEventKey.new()
	angle_input.pressed = true
	for player_index: int in range(2):
		controller.active_player_index = player_index
		var active: PlayerState = controller._player(player_index)
		var inactive: PlayerState = controller._player(1 - player_index)
		active.angle_degrees = 45.0
		var inactive_angle: float = inactive.angle_degrees
		angle_input.keycode = KEY_LEFT
		_tap(controller, angle_input)
		assert(active.angle_degrees == (46.0 if player_index == 0 else 44.0))
		angle_input.keycode = KEY_RIGHT
		_tap(controller, angle_input)
		assert(active.angle_degrees == 45.0 and inactive.angle_degrees == inactive_angle)
		active.angle_degrees = 85.0
		angle_input.keycode = KEY_LEFT if player_index == 0 else KEY_RIGHT
		_tap(controller, angle_input)
		assert(active.angle_degrees == 85.0)
		active.angle_degrees = 5.0
		angle_input.keycode = KEY_RIGHT if player_index == 0 else KEY_LEFT
		_tap(controller, angle_input)
		assert(active.angle_degrees == 5.0)
		active.angle_degrees = 45.0
		var velocity: float = active.velocity
		angle_input.keycode = KEY_UP
		_tap(controller, angle_input)
		assert(active.velocity == velocity + 1.0)
		angle_input.keycode = KEY_DOWN
		_tap(controller, angle_input)
		assert(active.velocity == velocity)
	controller.active_player_index = 0
	assert(PlayerState.new().angle_degrees == 45.0 and PlayerState.new().velocity == 60.0)


func test_held_aim_keys_repeat() -> void:
	var controller := _open(EGA)
	for player_index: int in range(2):
		controller.start_match()
		controller.active_player_index = player_index
		var state: PlayerState = controller._player(player_index)
		var key: InputEventKey = InputEventKey.new()
		key.pressed = true
		for arrow: Key in [KEY_LEFT, KEY_RIGHT, KEY_DOWN]:
			var before_angle: float = state.angle_degrees
			var before_velocity: float = state.velocity
			key.keycode = arrow
			controller._unhandled_input(key)
			controller._process(0.25)
			if arrow == KEY_DOWN:
				assert(state.velocity == before_velocity - 1.0)
			else:
				var direction: float = 1.0 if (arrow == KEY_LEFT) == (player_index == 0) else -1.0
				assert(state.angle_degrees == before_angle + direction)
			key.pressed = false
			controller._input(key)
			key.pressed = true
		state.velocity = 60.0
		key.keycode = KEY_UP
		controller._unhandled_input(key)
		assert(state.velocity == 61.0)
		key.echo = true
		controller._unhandled_input(key)
		key.echo = false
		controller._unhandled_input(key)
		assert(state.velocity == 61.0)
		controller._process(0.499)
		assert(state.velocity == 61.0)
		controller._process(0.002)
		assert(state.velocity == 62.0)
		controller._process(0.125)
		assert(state.velocity == 63.0)
		controller._process(0.5)
		assert(state.velocity == 67.0)
		key.pressed = false
		controller._input(key)
		controller._process(0.5)
		assert(state.velocity == 67.0)
		key.pressed = true
		controller._unhandled_input(key)
		controller._process(0.499)
		assert(state.velocity == 68.0)
		controller._fire_shot()
		controller._round.resolve_miss()
		controller._process(0.5)
		assert(state.velocity == 68.0 and controller.phase == GameController.Phase.AIMING)
		controller._process(0.5)
		assert(state.velocity == 68.0)
	controller.player_one.angle_degrees = 31.0
	controller.player_two.angle_degrees = 72.0
	controller.player_one.velocity = 35.0
	controller.player_two.velocity = 90.0
	controller._begin_round()
	assert(controller.player_one.angle_degrees == 45.0 and controller.player_two.angle_degrees == 45.0)
	assert(controller.player_one.velocity == 60.0 and controller.player_two.velocity == 60.0)
	controller.start_match()
	assert(controller.player_one.angle_degrees == 45.0 and controller.player_two.angle_degrees == 45.0)
	assert(controller.player_one.velocity == 60.0 and controller.player_two.velocity == 60.0)


func test_shots_are_refused_outside_aiming() -> void:
	var controller := _open(EGA)
	for player_index: int in range(2):
		controller.start_match(123)
		controller.active_player_index = player_index
		var state: PlayerState = controller._player(player_index)
		var angle: float = state.angle_degrees
		for blocked_phase: GameController.Phase in [GameController.Phase.PROJECTILE, GameController.Phase.IMPACT_PAUSE, GameController.Phase.TURN_PAUSE, GameController.Phase.VICTORY_DANCE, GameController.Phase.ROUND_PAUSE, GameController.Phase.MATCH_OVER]:
			controller.phase = blocked_phase
			controller._unhandled_input(_key_press(KEY_LEFT))
			controller._unhandled_input(_key_press(KEY_SPACE))
			controller._aim.shot_requested.emit(player_index)
			assert(not (controller.phase != blocked_phase or state.angle_degrees != angle))
		controller.phase = GameController.Phase.AIMING
		controller._aim.shot_requested.emit(1 - player_index)
		assert(not (controller.phase != GameController.Phase.AIMING))
		controller.confirmation = GameController.Confirmation.RESTART
		controller._aim.shot_requested.emit(player_index)
		assert(not (controller.phase != GameController.Phase.AIMING))
		controller.confirmation = GameController.Confirmation.NONE
		controller._unhandled_input(_key_press(KEY_SPACE))
		assert(not (controller.phase != GameController.Phase.PROJECTILE or controller._round.shooter != player_index))
	controller.start_match(123)


func test_wind_and_gravity_bend_the_flight(path: String, test_parameters := [[EGA], [CGA]]) -> void:
	var controller := _open(path)
	_check_wind_trajectory(controller)


func test_ega_banana_spins_through_its_frames() -> void:
	var controller := _open(EGA)
	controller.start_match()
	assert(is_equal_approx(controller.gameplay_values().banana_speed, 1.0))
	controller._fire_shot()
	assert(controller._visuals._banana.frame == 0 and is_zero_approx(controller._visuals._banana.rotation))
	controller._advance_projectile(0.11)
	assert(controller._visuals._banana.frame == 1)
	controller._advance_projectile(0.10)
	assert(controller._visuals._banana.frame == 3)
	controller._advance_projectile(0.10)
	assert(controller._visuals._banana.frame == 2)
	controller._advance_projectile(0.10)
	assert(controller._visuals._banana.frame == 0)


func test_banana_speed_scales_time() -> void:
	var controller := _open(EGA)
	controller.start_match()
	controller._fire_shot()
	controller._visuals._banana.position = Vector2(320.0, -1000.0)
	var launch_position: Vector2 = controller._visuals._banana.position
	var launch_velocity: Vector2 = controller._projectile_velocity
	controller._advance_projectile(0.02)
	var expected_position: Vector2 = controller._visuals._banana.position
	var expected_velocity: Vector2 = controller._projectile_velocity
	controller.gameplay_values().banana_speed = 2.0
	controller._fire_shot()
	controller._visuals._banana.position = launch_position
	controller._projectile_velocity = launch_velocity
	controller._advance_projectile(0.01)
	assert(controller._visuals._banana.position.is_equal_approx(expected_position))
	assert(controller._projectile_velocity.is_equal_approx(expected_velocity))
	assert(is_equal_approx(controller._projectile_elapsed, 0.04))


func test_ega_flight_ends_and_passes_the_turn() -> void:
	var controller := _open(EGA)
	controller.gameplay_values().banana_speed = 1.0
	controller.start_match(18)
	controller._fire_shot()
	assert(controller.phase == GameController.Phase.PROJECTILE)
	assert(controller.world_root.get_node("RuntimeGameVisuals/BananaProjectile").visible)
	var flight_steps: int = 0
	while controller.phase == GameController.Phase.PROJECTILE and flight_steps < 1200:
		controller._advance_projectile(1.0 / 60.0)
		flight_steps += 1
	if controller.phase == GameController.Phase.IMPACT_PAUSE:
		controller._process(controller.impact_values().hold)
	assert(flight_steps < 1200)
	assert(controller.active_player_index == 1)


func test_winner_dances(path: String, shooter: int, victim: int, test_parameters := [[EGA, 1, 0], [EGA, 0, 0], [CGA, 1, 0], [CGA, 0, 0]]) -> void:
	var controller := _open(path)
	_check_victory(controller, shooter, victim)


func test_new_match_stops_the_victory() -> void:
	var controller := _open(EGA)
	controller.start_match()
	victory_events.clear()
	controller._fire_shot()
	assert(_detect_and_resolve_gorilla(controller, controller._visuals.gorilla_collision_bounds(1).get_center()))
	controller.start_match()
	assert(controller.phase == GameController.Phase.AIMING and controller._round.victory_winner == -1)
	assert(not controller._audio.get_cue_player(AudioKeys.GAMEPLAY_VICTORY_A).playing and not controller._audio.get_cue_player(AudioKeys.GAMEPLAY_VICTORY_B).playing)
	controller._process(2.0)
	assert(victory_events.is_empty() and not controller._visuals._hit_burst.visible and controller.player_one.score == 0)


func test_miss_passes_the_turn_without_a_victory() -> void:
	var controller := _open(EGA)
	controller.start_match()
	victory_events.clear()
	controller._fire_shot()
	controller._visuals._banana.position = Vector2(-20.0, -1000.0)
	controller._projectile_velocity = Vector2.ZERO
	controller._advance_projectile(0.01)
	assert(controller.phase == GameController.Phase.TURN_PAUSE and victory_events.is_empty())


func test_falling_banana_hits_the_roof(path: String, test_parameters := [[EGA], [CGA]]) -> void:
	_check_descending_roof_impact(_open(path))


func test_banana_hits_building_sides(path: String, test_parameters := [[EGA], [CGA]]) -> void:
	_check_side_impacts(_open(path))


func test_hits_score_for_the_right_player(path: String, test_parameters := [[EGA], [CGA]]) -> void:
	_check_projectile_resolution(_open(path))


func test_first_thing_on_the_path_is_hit(path: String, test_parameters := [[EGA], [CGA]]) -> void:
	_check_projectile_sample_order(_open(path))


func test_building_hit_passes_the_turn() -> void:
	var controller := _open(EGA)
	var generator := controller.building_generator
	controller.start_match()
	controller._fire_shot()
	var impact_building: Rect2i = generator.generated_buildings[0]
	controller._visuals._banana.position = Vector2(impact_building.position) + Vector2(impact_building.size) * 0.5
	controller._projectile_velocity = Vector2.ZERO
	controller._advance_projectile(0.001)
	if controller.phase == GameController.Phase.IMPACT_PAUSE:
		controller._round.advance(controller.impact_values().hold)
	assert(controller.phase == GameController.Phase.TURN_PAUSE and victory_events.is_empty())


func test_crater_lasts_until_the_next_round() -> void:
	var controller := _open(EGA)
	var generator := controller.building_generator
	controller.start_match()
	var test_building: Rect2i = generator.generated_buildings[0]
	var center: Vector2 = Vector2(test_building.position) + Vector2(test_building.size) * 0.5
	assert(generator.contains_solid_at(center))
	var cells_before: Array[Dictionary] = [_snapshot(generator.building_fills), _snapshot(generator.outlines), _snapshot(generator.windows)]
	assert(controller._explosion_radius == 10.5)
	controller._clear_crater(center)
	assert(not generator.contains_solid_at(center))
	assert(cells_before == [_snapshot(generator.building_fills), _snapshot(generator.outlines), _snapshot(generator.windows)])
	controller._begin_round()
	assert(generator.contains_solid_at(center))


func test_new_match_starts_from_zero() -> void:
	var controller := _open(EGA)
	controller.player_one.score = 2
	controller.round_number = 3
	controller.active_player_index = 1
	controller.start_match()
	assert(controller.player_one.score == 0 and controller.player_two.score == 0)
	assert(controller.round_number == 1 and controller.active_player_index == 0)


func test_cga_scene_is_wired_up() -> void:
	var controller := _open(CGA)
	var prototype: Node = controller.get_parent()
	var viewport_container: SubViewportContainer = prototype.get_node("GameViewportContainer")
	var viewport: SubViewport = viewport_container.get_node("GameViewport")
	var world: Node2D = viewport.get_node("GameWorld")
	var generator := world as BuildingSkylineGenerator
	assert(controller._visuals.get_parent() == world and controller._visuals.name == "RuntimeGameVisuals")
	assert(controller._visuals.position == Vector2.ZERO)
	assert(viewport_container.size == Vector2(320.0, 200.0))
	assert(viewport.size == Vector2i(320, 200))
	assert(controller.building_generator == generator)
	assert(generator is ClassicSkyline)
	assert(generator.building_fills.tile_set.tile_size == Vector2i(4, 5))
	assert(generator.outlines.z_index == 0)
	assert(generator.building_fills.z_index == 1)
	assert(generator.windows.z_index == 2)
	assert(generator.generated_buildings.size() >= 4)
	assert(controller._screen_size == Vector2(320.0, 200.0))
	assert(controller._explosion_radius == 5.25)
	assert(controller._visuals._sun.texture == load("res://modes/classic/cga/art/sun-cga-sheet.png"))
	assert(controller._visuals._gorilla_sprites[0].texture == load("res://modes/classic/cga/art/gorilla-cga-sheet.png"))
	assert(controller._visuals._banana.texture == load("res://modes/classic/cga/art/banana-cga-sheet.png"))
	assert(controller.gorilla_positions.size() == 2)


func test_cga_sun_reacts_for_the_whole_shot() -> void:
	var controller := _open(CGA)
	controller.start_match()
	var sun_sample: Vector2 = _check_sun_rendering(controller, load("res://modes/classic/cga/art/sun-cga-sheet.png"), 160.0)
	controller._fire_shot()
	controller._check_sun_sample(sun_sample)
	assert(controller.phase == GameController.Phase.PROJECTILE)
	assert(controller._visuals._sun._reacting and not controller._visuals._banana.visible)
	controller._check_sun_sample(controller._visuals._sun.position + Vector2(60.0, 24.0))
	assert(controller._visuals._sun._reacting and controller._visuals._banana.visible)
	# The original reaction lasts for the whole shot, even after leaving the sun.
	controller._visuals._banana.position = Vector2(160.0, -1000.0)
	controller._projectile_velocity = Vector2.ZERO
	controller._projectile_elapsed = 15.9
	for step: int in range(20):
		controller._advance_projectile(0.1)
		assert(controller.phase == GameController.Phase.PROJECTILE)
		assert(controller._visuals._sun._reacting)
	assert(controller._projectile_elapsed > 16.0)
	controller._visuals._banana.position = Vector2(-13.0, -1000.0)
	controller._advance_projectile(0.01)
	assert(controller.phase == GameController.Phase.TURN_PAUSE)
	assert(not controller._visuals._sun._reacting and not controller._visuals._banana.visible)


func test_cga_sun_recovers_after_a_hit() -> void:
	var controller := _open(CGA)
	controller.start_match()
	var sun_sample: Vector2 = _check_sun_rendering(controller, load("res://modes/classic/cga/art/sun-cga-sheet.png"), 160.0)
	controller._fire_shot()
	controller._check_sun_sample(sun_sample)
	assert(controller._visuals._sun._reacting)
	assert(_detect_and_resolve_gorilla(controller, controller._visuals.gorilla_collision_bounds(1).get_center()))
	controller._process(0.5)
	assert(not controller._visuals._sun._reacting and controller.phase == GameController.Phase.VICTORY_DANCE)


func test_cga_miss_ends_the_flight() -> void:
	var controller := _open(CGA)
	controller.start_match()
	controller._fire_shot()
	assert(controller._visuals._banana.frame == 4)
	controller._advance_projectile(0.11)
	assert(controller._visuals._banana.frame == 5 and is_zero_approx(controller._visuals._banana.rotation))
	# Make the miss independent of skyline layout and the default trajectory.
	controller._visuals._banana.position = Vector2(160.0, -1000.0)
	controller._projectile_velocity = Vector2(40.0, 0.0)
	controller.wind = 0
	controller.gameplay_values().gravity = 0.0
	var flight_steps: int = 0
	while controller.phase == GameController.Phase.PROJECTILE and flight_steps < 1200:
		controller._advance_projectile(1.0 / 60.0)
		flight_steps += 1
	assert(flight_steps < 1200)
	assert(controller.active_player_index == 1)


func test_visuals_are_freed_with_the_match(path: String, test_parameters := [[EGA], [CGA]]) -> void:
	var controller := _open(path)
	var visuals: GameVisuals = controller._visuals
	controller.get_parent().free()
	assert(not is_instance_valid(visuals))


## Opens a mode for one test; gdUnit4 frees it afterwards.
func _open(path: String) -> GameController:
	victory_events.clear()
	exit_count = 0
	var prototype: Node = auto_free(load(path).instantiate())
	get_tree().root.add_child(prototype)
	var controller: GameController = prototype.get_node("GameController")
	controller.victory_pose_started.connect(_on_victory_pose)
	return controller


func _snapshot(layer: TileMapLayer) -> Dictionary:
	var result: Dictionary = {}
	for child: Node in layer.get_children():
		var map: TileMapLayer = child as TileMapLayer
		if map == null:
			continue
		var cells: Dictionary = {}
		for cell: Vector2i in map.get_used_cells():
			cells[cell] = map.get_cell_atlas_coords(cell)
		result[map.name] = {"position": map.position, "scale": map.scale, "cells": cells}
	return result


var victory_events: Array[Vector2i] = []
var exit_count: int = 0


func _on_exit_requested() -> void:
	exit_count += 1


func _on_victory_pose(winner: int, step: int) -> void:
	victory_events.append(Vector2i(winner, step))


func _is_cga(controller: GameController) -> bool:
	return controller._visuals._gorilla_sprites[0].texture == GORILLA_CGA


func _is_night(controller: GameController) -> bool:
	return (controller.building_generator as ClassicSkyline).tile_row == 1


func _check_wind_trajectory(controller: GameController) -> void:
	controller.start_match()
	var original_wind: int = controller.wind
	var original_gravity: float = controller.gameplay_values().gravity
	controller.gameplay_values().gravity = 10.0
	for player_index: int in [0, 1]:
		controller.active_player_index = player_index
		var player: PlayerState = controller.player_one if player_index == 0 else controller.player_two
		player.angle_degrees = 30.0
		player.velocity = 60.0
		controller._fire_shot()
		var direction := 1.0 if player_index == 0 else -1.0
		var expected_launch := Vector2(direction * cos(PI / 6.0), -sin(PI / 6.0)) * 60.0
		assert(controller._projectile_velocity.is_equal_approx(expected_launch))
	controller.active_player_index = 0
	for test_wind: int in [-10, 0, 10]:
		controller.wind = test_wind
		controller._fire_shot()
		var start: Vector2 = Vector2(controller._screen_size.x / 2.0, -1000.0)
		var initial_velocity: Vector2 = Vector2(12.0, -8.0)
		controller._visuals._banana.position = start
		controller._projectile_velocity = initial_velocity
		controller._advance_projectile(0.5)
		var elapsed := 0.5 * (1 if _is_cga(controller) else 2)
		var acceleration := Vector2(float(test_wind) / 5.0, 10.0)
		var expected_velocity := initial_velocity + acceleration * elapsed
		var expected_position := start + initial_velocity * elapsed + 0.5 * acceleration * elapsed * elapsed
		assert(controller.phase == GameController.Phase.PROJECTILE)
		assert(controller._projectile_velocity.is_equal_approx(expected_velocity))
		assert(controller._visuals._banana.position.is_equal_approx(expected_position))
	controller.gameplay_values().gravity = original_gravity
	controller.wind = original_wind
	controller.start_match()


func _check_crater_pixels(before: Image, after: Image, size: Vector2i, impact: Vector2, radius: float) -> bool:
	for row: int in range(size.y):
		for column: int in range(size.x):
			var pixel_center: Vector2 = Vector2(column + 0.5, row + 0.5)
			var erased: bool = pixel_center.distance_squared_to(impact) <= radius * radius
			var expected: Color = Color(0, 0, 0, 0) if erased else before.get_pixel(column, row)
			assert(after.get_pixel(column, row) == expected)
	return true


func _check_descending_roof_impact(controller: GameController) -> void:
	controller.start_match()
	var generator: BuildingSkylineGenerator = controller.building_generator
	var bounds: Rect2i = generator.generated_buildings[generator.generated_buildings.size() / 2]
	var x: int = bounds.position.x + bounds.size.x / 2
	var roof: int = bounds.position.y
	var impact: Vector2 = Vector2(x + 0.5, roof + 0.5)
	var before: Image = generator.destruction_image.duplicate()
	var previous_gravity: float = controller.gameplay_values().gravity
	controller.gameplay_values().gravity = 0.0
	controller._fire_shot()
	controller._visuals._banana.position = Vector2(x + 0.5, roof - 2.5)
	controller._projectile_velocity = Vector2(0, 40)
	controller._advance_projectile(0.1)
	controller._round.advance(controller.impact_values().hold)
	controller.gameplay_values().gravity = previous_gravity
	assert(controller.phase == GameController.Phase.TURN_PAUSE)
	assert(controller._visuals.impact.visible)
	assert(controller._visuals.impact.position + controller._visuals.impact.size * 0.5 == impact)
	assert(controller._visuals.impact.material.get_shader_parameter("radius") == controller._screen_size.y / 50.0)
	assert(controller._visuals.impact.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST)
	var radius: float = controller._explosion_radius
	if not _check_crater_pixels(before, generator.destruction_image, before.get_size(), impact, radius):
		return
	var below: Vector2 = impact + Vector2(0, floori(radius) + 1)
	assert(before.get_pixelv(Vector2i(below)).r > 0.5)
	assert(generator.contains_solid_at(below))
	controller._process(0.45)
	assert(controller.phase == GameController.Phase.AIMING and controller._visuals.impact.visible)
	controller._process(2.0)
	assert(not controller._visuals.impact.visible and controller._visuals.impact.steps == 0)
	controller._visuals._start_impact(impact)
	assert(controller._visuals.impact.visible and controller._visuals.impact.material.get_shader_parameter("erased_steps") == 0)
	controller.start_match()
	assert(not controller._visuals.impact.visible)


func _check_side_impacts(controller: GameController) -> void:
	var original_gravity: float = controller.gameplay_values().gravity
	for owner: int in [0, 1]:
		controller.start_match()
		var generator: BuildingSkylineGenerator = controller.building_generator
		var size: Vector2i = generator.destruction_image.get_size()
		var building: Rect2i = Rect2i(size.x / 2 - 20, size.y / 2 + 20, 40, 30)
		generator.destruction_image.fill(Color(0, 0, 0, 1))
		generator.destruction_image.fill_rect(building, Color(1, 0, 0, 1))
		generator.destruction_texture.update(generator.destruction_image)
		var before: Image = generator.destruction_image.duplicate()
		var y: float = building.position.y + 15.5
		var edge: float = float(building.position.x if owner == 0 else building.end.x)
		var direction: float = 1.0 if owner == 0 else -1.0
		var start: Vector2 = Vector2(edge - direction * 4.5, y)
		var finish: Vector2 = Vector2(edge + direction * 3.5, y)
		var impact: Vector2 = Vector2(edge + (0.5 if owner == 0 else -0.5), y)
		assert(generator.first_solid_on_segment(start, finish) == impact)
		controller.active_player_index = owner
		controller.gameplay_values().gravity = 0.0
		controller.wind = 0
		controller._fire_shot()
		controller._visuals._banana.position = start
		controller._projectile_velocity = Vector2(direction * 40.0, 0)
		controller._advance_projectile(0.2)
		controller._round.advance(controller.impact_values().hold)
		assert(controller.phase == GameController.Phase.TURN_PAUSE)
		assert(controller.active_player_index == 1 - owner)
		assert(controller._visuals.impact.position + controller._visuals.impact.size * 0.5 == impact)
		if not _check_crater_pixels(before, generator.destruction_image, size, impact, controller._explosion_radius):
			return
	controller.gameplay_values().gravity = original_gravity
	controller.start_match()


func _check_orientation(controller: GameController) -> void:
	for index: int in range(2):
		var sprite: GameVisuals.GorillaActor = controller._visuals._gorilla_sprites[index]
		assert(not (sprite.atlas_coords.y != index + (2 if _is_night(controller) else 0)))


func _check_ega_player_one_idle(controller: GameController, stage: String) -> void:
	var sprite: GameVisuals.GorillaActor = controller._visuals._gorilla_sprites[0]
	if (sprite.tile_set.get_source(0) as TileSetAtlasSource).texture != GORILLA_EGA or sprite.atlas_coords != Vector2i.ZERO or not sprite.visible:
		assert(false, "EGA Player 1 idle should be right-facing and visible after %s." % stage)


func _check_ega_idle_after_missed_shot(controller: GameController) -> void:
	controller._fire_shot()
	assert(not (controller.phase != GameController.Phase.PROJECTILE or controller._visuals._gorilla_sprites[0].atlas_coords.x != 1))
	# Resolve an out-of-bounds shot through the normal projectile path.
	controller._visuals._banana.position = Vector2(-13.0, -100.0)
	controller._projectile_velocity = Vector2.ZERO
	controller._advance_projectile(0.0)
	assert(not (controller.phase != GameController.Phase.TURN_PAUSE or controller.active_player_index != 1))
	_check_ega_player_one_idle(controller, "a missed shot")
	controller._process(0.5)
	assert(not (controller.phase != GameController.Phase.AIMING))
	_check_ega_player_one_idle(controller, "returning to aiming")


func _check_sun_rendering(controller: GameController, expected_texture: Texture2D, expected_x: float) -> Vector2:
	var sun: DayNight = controller._visuals._sun
	assert(sun.texture == expected_texture and sun.region_rect.size == Vector2(48, 48))
	(controller.get_node("InterfaceController") as InterfaceController)._position_sun(0.0, 1)
	assert(sun.position.x == expected_x and sun.position.y >= 8.0)
	assert(sun.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST)
	var image := expected_texture.get_image()
	var sample := Vector2.ZERO
	for frame_index: int in range(2):
		controller._visuals.set_sun_reacting(frame_index == 1)
		assert(sun._reacting == bool(frame_index))
		for y: int in range(48):
			for x: int in range(48):
				var pixel := image.get_pixel(x + frame_index * 48, y + 48 * int(_is_night(controller)))
				if not _is_night(controller) and pixel.a == 0:
					pixel = image.get_pixel(x + 96, y)
				var point := sun.position + Vector2(x - 23.5, y - 23.5)
				assert(controller._visuals._point_is_sun_color(point) == (pixel.a > 0.5 and pixel.is_equal_approx(sun.appearance.solid_color)))
				if frame_index == 0 and pixel.is_equal_approx(sun.appearance.solid_color):
					sample = point
	controller._visuals.set_sun_reacting(false)
	controller._fire_shot()
	controller._check_sun_sample(sample)
	assert(sun._reacting and not controller._visuals._banana.visible)
	controller._check_sun_sample(sun.position + Vector2(60, 24))
	assert(controller._visuals._banana.visible)
	controller._reset_sun_after_shot()
	controller.start_match()
	return sample


func _check_gorilla_pose_stability(controller: GameController, positions: Array[Vector2], offsets: Array[Vector2]) -> bool:
	for index: int in range(2):
		assert(controller.gorilla_positions[index] == positions[index])
		assert(controller._visuals._gorilla_sprites[index].position == (positions[index] - controller._visuals.gorilla_frame_size() * 0.5).round())
		assert(controller._visuals._gorilla_sprites[index].position - positions[index] + controller._visuals.gorilla_frame_size() * 0.5 == offsets[index])
	return true


func _check_extracted_gorilla_cells(controller: GameController) -> void:
	var image: Image = (GORILLA_CGA if _is_cga(controller) else GORILLA_EGA).get_image()
	assert(image.get_size() == Vector2i(96, 128))
	for frame: int in range(3):
		var feet: bool = false
		for y: int in range(32):
			for x: int in range(32):
				var pixel: Color = image.get_pixel(frame * 32 + x, y)
				var mirrored: Color = image.get_pixel(frame * 32 + 31 - x, y + 32)
				var night := image.get_pixel(frame * 32 + x, y + 64)
				assert(pixel.a == night.a)
				if night.a > 0.0:
					assert(night == Color("00aa00" if _is_cga(controller) else "aa5500"))
				assert(pixel.a == mirrored.a and (pixel.a == 0.0 or pixel == mirrored))
				if y == 31 and pixel.a > 0.0:
					feet = true
		assert(feet)
	var hand_pixel := Vector2i(10, 16) if _is_cga(controller) else Vector2i(6, 2)
	assert(image.get_pixel(32 + hand_pixel.x, hand_pixel.y).a > 0.0)
	var building := Rect2i(0, 100, 40, 100)
	var center: Vector2 = controller._gorilla_position_for_building(building, Rect2i(40, 100, 40, 100))
	assert(center.y + controller._visuals.gorilla_frame_size().y * 0.5 == float(building.position.y))


func _check_toss_orientation(controller: GameController) -> void:
	_check_extracted_gorilla_cells(controller)
	for player: int in range(2):
		controller.start_match()
		# Force fractional and integral centers independently of the random skyline.
		for spacing: int in [21, 20]:
			for index: int in range(controller.building_generator.generated_buildings.size()):
				controller.building_generator.generated_buildings[index].position.x = index * spacing
			controller._place_gorillas()
			var positions: Array[Vector2] = controller.gorilla_positions.duplicate()
			var offsets: Array[Vector2] = []
			for index: int in range(2):
				var sprite: GameVisuals.GorillaActor = controller._visuals._gorilla_sprites[index]
				var expected_texture: Texture2D = GORILLA_CGA if _is_cga(controller) else GORILLA_EGA
				assert((sprite.tile_set.get_source(0) as TileSetAtlasSource).texture == expected_texture and sprite.tile_set.tile_size == Vector2i(32, 32))
				var origin: Vector2 = sprite.position
				assert(origin == origin.round() and sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST)
				var offset: Vector2 = origin - positions[index] + controller._visuals.gorilla_frame_size() * 0.5
				assert(absf(offset.x) == (0.5 if spacing == 21 else 0.0))
				offsets.append(offset)
			controller.active_player_index = player
			controller._fire_shot()
			var hand := Vector2(10.5, 16.5) if _is_cga(controller) else Vector2(6.5, 2.5)
			if player == 1:
				hand.x = 32 - hand.x
			var origin := positions[player] + offsets[player] - controller._visuals.gorilla_frame_size() * 0.5
			assert(not (controller._visuals._banana.position != origin + hand))
			assert(controller._visuals._gorilla_sprites[player].atlas_coords.x == 1)
			_check_orientation(controller)
			if not _check_gorilla_pose_stability(controller, positions, offsets):
				return
			controller._round.hand_off_turn()
			_check_orientation(controller)
			if not _check_gorilla_pose_stability(controller, positions, offsets):
				return
		controller.start_match()
		_check_orientation(controller)
		assert(controller._visuals._gorilla_sprites[player].atlas_coords.x == 0)
		controller.active_player_index = player
		controller._fire_shot()
		assert(controller._visuals._gorilla_sprites[player].atlas_coords.x == 1)
		_check_orientation(controller)
		controller._round.hand_off_turn()
		assert(controller._visuals._gorilla_sprites[player].atlas_coords.x == 0)
		_check_orientation(controller)


func _detect_and_resolve_gorilla(controller: GameController, point: Vector2) -> bool:
	var index: int = controller._gorilla_at_sample(point)
	if index < 0:
		return false
	controller._resolve_gorilla_hit(index)
	return true


func _check_projectile_resolution(controller: GameController) -> void:
	var original_gravity: float = controller.gameplay_values().gravity
	for owner: int in [0, 1]:
		for victim: int in [0, 1]:
			controller.start_match()
			controller.active_player_index = owner
			controller._fire_shot()
			controller.wind = 0
			controller.gameplay_values().gravity = 0.0
			var origin: Vector2 = controller._visuals.gorilla_collision_bounds(owner).get_center()
			controller._visuals._banana.position = origin
			controller._projectile_velocity = Vector2.ZERO
			controller._advance_projectile(0.01)
			assert(controller.phase == GameController.Phase.PROJECTILE and not controller._owner_was_cleared)
			controller._visuals._banana.position = Vector2(controller._screen_size.x / 2.0, -1000.0)
			controller._advance_projectile(0.01)
			assert(controller._owner_was_cleared)
			var hit_center: Vector2 = controller._visuals.gorilla_collision_bounds(victim).get_center()
			controller._visuals._banana.position = hit_center
			var roof := controller.gorilla_positions[victim] + Vector2.DOWN * 17.0
			assert(controller.building_generator.contains_solid_at(roof))
			controller._advance_projectile(0.01)
			assert(not controller.building_generator.contains_solid_at(roof))
			assert(controller.phase == GameController.Phase.IMPACT_PAUSE)
			assert(controller._visuals._hit_burst.visible)
			assert(controller._visuals._hit_burst.position == hit_center)
			assert(controller._round.impact_focus.x == hit_center.x)
			assert(controller._camera.position.x == controller._camera_center_for(hit_center.x))
			controller._process(0.25)
			assert(controller._visuals._burst_frame == 5)
			controller._process(0.25)
			assert(not controller._visuals._hit_burst.visible)
			var winner: int = 1 - owner if victim == owner else owner
			assert(controller.phase == GameController.Phase.VICTORY_DANCE)
			assert(controller._player(winner).score == 1 and controller._player(1 - winner).score == 0)
			assert(not controller._visuals._banana.visible and not controller._visuals._gorilla_sprites[victim].visible)
			assert(controller.active_player_index == victim)
	controller.start_match()
	controller._fire_shot()
	controller._visuals._banana.position = Vector2(-20.0, -1000.0)
	controller._projectile_velocity = Vector2.ZERO
	controller._advance_projectile(0.01)
	assert(controller.phase == GameController.Phase.TURN_PAUSE and controller.active_player_index == 1)
	assert(controller.player_one.score == 0 and controller.player_two.score == 0 and not controller._visuals._banana.visible)
	controller.gameplay_values().gravity = original_gravity
	controller.start_match()
	victory_events.clear()


func _check_projectile_sample_order(controller: GameController) -> void:
	controller.start_match()
	controller._fire_shot()
	controller._owner_was_cleared = true
	var image: Image = controller.building_generator.destruction_image
	image.fill(Color(0, 0, 0, 1))
	# Keep the cleared owner away from every sample in both video modes.
	controller.gorilla_positions[0] = Vector2(-100.0, -100.0)
	var start: Vector2 = Vector2(80.5, 100.5)
	var finish: Vector2 = Vector2(100.5, 100.5)
	# The first sample is both inside the gorilla and solid: gorilla wins that sample.
	image.set_pixel(84, 100, Color(1, 0, 0, 1))
	controller.gorilla_positions[1] = Vector2(84.5, 100.5) + Vector2(16, 16) - controller._visuals._gorilla_sprites[1].rest_bounds.get_center()
	controller._visuals.place_gorillas(controller.gorilla_positions)
	var collision: GameController.ProjectileCollision = controller._sample_projectile_segment(start, finish)
	assert(collision.gorilla_index == 1 and collision.building_impact == null)
	assert(controller.phase == GameController.Phase.PROJECTILE and controller.player_one.score == 0)
	assert(controller._visuals._banana.visible and controller._visuals._gorilla_sprites[1].visible)
	# An earlier building sample stops the segment before a later gorilla sample.
	controller.gorilla_positions[1] = Vector2(100.5, 100.5) + Vector2(16, 16) - controller._visuals._gorilla_sprites[1].rest_bounds.get_center()
	controller._visuals.place_gorillas(controller.gorilla_positions)
	assert(controller._gorilla_at_sample(Vector2(84.5, 100.5)) == -1 and controller._gorilla_at_sample(finish) == 1)
	collision = controller._sample_projectile_segment(start, finish)
	assert(collision.gorilla_index == -1 and collision.building_impact == Vector2(84.5, 100.5))
	assert(image.get_pixel(84, 100).r > 0.5 and controller.phase == GameController.Phase.PROJECTILE)
	controller.start_match()


func _check_victory(controller: GameController, owner: int, victim: int) -> void:
	controller.start_match()
	_check_orientation(controller)
	victory_events.clear()
	controller.active_player_index = owner
	controller._fire_shot()
	controller._owner_was_cleared = true
	assert(_detect_and_resolve_gorilla(controller, controller._visuals.gorilla_collision_bounds(victim).get_center()))
	controller._process(0.5)
	var winner: int = 1 - owner if victim == owner else owner
	assert(controller._player(winner).score == 1 and controller._player(1 - winner).score == 0)
	assert(controller.active_player_index == victim)
	assert(not controller._visuals._gorilla_sprites[victim].visible and controller._visuals._gorilla_sprites[winner].visible)
	assert(controller.phase == GameController.Phase.VICTORY_DANCE)
	assert(controller._audio.get_cue_stream(AudioKeys.GAMEPLAY_VICTORY_A) == load("res://modes/classic/soundbank/play-1138.wav"))
	var angle: float = controller._player(controller.active_player_index).angle_degrees
	var input: InputEventKey = InputEventKey.new()
	input.pressed = true
	input.keycode = KEY_RIGHT
	controller._unhandled_input(input)
	assert(controller._player(controller.active_player_index).angle_degrees == angle)
	for step: int in range(8):
		assert(victory_events.size() == step + 1)
		assert(victory_events[step] == Vector2i(winner, step))
		assert(controller._visuals._gorilla_sprites[winner].atlas_coords.x == 1 + step % 2)
		_check_orientation(controller)
		controller._process(0.19)
		assert(controller.phase == GameController.Phase.VICTORY_DANCE)
		assert(victory_events.size() == step + 1)
		controller._process(0.011)
	assert(victory_events.size() == 8)
	assert(controller.phase == GameController.Phase.ROUND_PAUSE)
	assert(controller._visuals._gorilla_sprites[winner].atlas_coords.x == 2)
	_check_orientation(controller)
	controller.player_one.angle_degrees = 32.0
	controller.player_one.velocity = 74.0
	controller.player_two.angle_degrees = 68.0
	controller.player_two.velocity = 51.0
	controller._process(1.4)
	for player: PlayerState in [controller.player_one, controller.player_two]:
		assert(not (player.angle_degrees != 45.0 or player.velocity != 60.0))
	assert(controller.round_number == 2 and controller.phase == GameController.Phase.AIMING)
	_check_orientation(controller)
	if not _is_cga(controller):
		_check_ega_player_one_idle(controller, "the next round")


func _key_press(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event


func _tap(controller: GameController, key: InputEventKey) -> void:
	controller._unhandled_input(key)
	var release: InputEventKey = InputEventKey.new()
	release.keycode = key.keycode
	controller._input(release)
