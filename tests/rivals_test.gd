extends GdUnitTestSuite

const ModePaths := preload("res://tests/mode_paths.gd")


func test_loser_starts_and_replays_repeat_the_cities(path: String, test_parameters := [["CGA"], ["EGA"], ["8bit"]]) -> void:
	var controller := _open(path)
	controller.gameplay_values().round_count = 2
	controller.start_match(18)
	var first_roofs := controller.building_generator.generated_buildings.duplicate(true)
	finish_round(controller, 1, 1)
	assert(controller.active_player_index == 1, path)
	var second_roofs := controller.building_generator.generated_buildings.duplicate(true)
	finish_round(controller, 0, 1)
	assert(controller._round.match_loser() == 0, path)
	press(controller, KEY_T)
	assert(controller.active_player_index == 0 and controller.building_generator.generated_buildings == first_roofs, path)
	finish_round(controller, 0, 1)
	assert(controller.active_player_index == 0 and controller.building_generator.generated_buildings == second_roofs, path)
	finish_round(controller, 1, 0)
	press(controller, KEY_T)
	assert(controller.phase == controller.Phase.MATCH_OVER and not controller.replay_available, path)
	press(controller, KEY_R)
	press(controller, KEY_Y)
	assert(controller.active_player_index == 1 and controller.match_seed != 18 and controller.replay_available, path)


func test_16bit_hud_and_camera_follow_the_game(path: String, test_parameters := [["16bit"], ["neon"], ["glassgarden"], ["ember"], ["polar"]]) -> void:
	var controller := _open(path)
	assert(controller.building_generator is GridSkyline and controller.environment.hud != null, path)
	assert(controller._camera.zoom.is_equal_approx(Vector2.ONE * controller.gameplay_values().camera_zoom), path)
	controller.start_match(0)
	var hud = controller.environment.hud
	assert(hud.info.get_parent() == controller.get_node("InterfaceController/WindowHUD"), path)
	assert(hud.margins.z_index == 100, path)
	for zoom in [1.0, 2.0]:
		controller.set_camera_zoom(zoom)
		for edge in [0.0, 1280.0]:
			controller._set_camera_target(edge)
			controller.environment.update_camera_view()
			assert(hud.camera_center.is_equal_approx(controller._camera.position + controller._camera.offset), path)
			assert(hud.half_view.is_equal_approx(controller._camera_half_view()), path)
			press(controller, KEY_H)
			assert(_help(controller).visible, path)
			press(controller, KEY_H)
			assert(not _help(controller).visible, path)
	controller.set_camera_zoom(2.0)
	assert(controller._camera.limit_top == 0)
	controller.camera_follow_y = true
	controller.player_one.angle_degrees = 85
	controller.player_one.velocity = 110
	controller._fire_shot()
	for step in 30:
		controller._advance_projectile(1.0 / 60.0)
		assert(controller._camera.position.y >= controller._camera_half_view().y, path)
	assert(controller.phase == GameController.Phase.PROJECTILE, path)
	assert(not _help(controller).visible and hud.last[0] != "", path)
	assert(controller._camera.position.y < 480.0 - controller._camera_half_view().y, path)


func test_16bit_replay_is_offered_once(path: String, test_parameters := [["16bit"], ["neon"], ["glassgarden"], ["ember"], ["polar"]]) -> void:
	var controller := _open(path)
	var hud = controller.environment.hud
	controller.gameplay_values().round_count = 2
	controller.start_match(18)
	var first_roofs := controller.building_generator.generated_buildings.duplicate(true)
	finish_round(controller, 1, 1)
	assert(controller.active_player_index == 1, path)
	finish_round(controller, 0, 1)
	assert(controller.phase == GameController.Phase.MATCH_OVER, path)
	assert(controller._round.match_loser() == 0, path)
	assert(controller.get_node("InterfaceController")._replay_label.visible and controller.get_node("InterfaceController")._replay_label.text.contains("[T]"), path)
	press(controller, KEY_T)
	assert(controller.active_player_index == 0 and controller.building_generator.generated_buildings == first_roofs, path)
	assert(hud.last == ["", ""], path)
	finish_round(controller, 1, 0)
	finish_round(controller, 0, 1)
	assert(controller.get_node("InterfaceController")._replay_label.visible and not controller.get_node("InterfaceController")._replay_label.text.contains("[T]") and controller.get_node("InterfaceController")._replay_label.text.contains("[R]"), path)
	press(controller, KEY_T)
	assert(controller.phase == GameController.Phase.MATCH_OVER, path)


func test_16bit_flies_exactly_like_8bit(seed_value: int, test_parameters := [[18], [123456], [0]]) -> void:
	var game := _open("16bit")
	var base := _open("8bit")
	game.start_match(seed_value)
	base.start_match(seed_value)
	assert(game.building_generator.generated_buildings == base.building_generator.generated_buildings)
	assert(game.wind == base.wind and game.gorilla_positions == base.gorilla_positions)
	for index in 2:
		assert(game._visuals.gorilla_collision_bounds(index) == base._visuals.gorilla_collision_bounds(index))
	for outfit in 3:
		for target in [game, base]:
			target.start_match(seed_value)
			target.player_one.angle_degrees = 45
			target.player_one.velocity = 45
		var band = game._visuals.bandanas[0]
		band.style = 0 if outfit == 0 else 1
		band.short_knot = outfit == 2
		game._fire_shot()
		base._fire_shot()
		var case_id := "seed %d outfit %d angle 45 velocity 45" % [seed_value, outfit]
		for step in 1200:
			game._advance_projectile(1.0 / 60)
			base._advance_projectile(1.0 / 60)
			assert(game.phase == base.phase, case_id)
			assert(game._visuals._banana.position == base._visuals._banana.position, case_id)
			if game.phase != GameController.Phase.PROJECTILE:
				break
		assert(game.phase == GameController.Phase.IMPACT_PAUSE, case_id)
		assert(game.player_one.score == base.player_one.score and game.player_two.score == base.player_two.score, case_id)
		var center: Vector2 = game._visuals.impact.position
		assert(game._visuals.impact.visible and center == base._visuals.impact.position, case_id)
		assert(not game.building_generator.contains_solid_at(center), case_id)
		assert(absf(center.x - game._camera.position.x) <= game._camera_half_view().x, case_id)


func test_camera_stops_at_the_city_edges() -> void:
	var game := _open("16bit")
	for edge in [0.0, 1280.0]:
		game._set_camera_target(edge)
		assert(is_equal_approx(absf(game._camera.position.x - edge), game._camera_half_view().x))


func test_zoom_can_be_set_before_the_scene_opens() -> void:
	# Pre-ready zoom overrides and live framing use the same camera calculation.
	var preset: Node = auto_free(load(ModePaths.scene("16bit")).instantiate())
	preset.get_node("GameController").set_camera_zoom(1.25)
	get_tree().root.add_child(preset)
	assert(preset.get_node("GameController")._camera.zoom.is_equal_approx(Vector2.ONE * 1.25))


func test_zoom_keeps_the_city_framed() -> void:
	var game := _open("16bit")
	game.start_match(18)
	game.wind = 3
	for zoom in [1.0, 1.25, 1.5, 2.0]:
		game.set_camera_zoom(zoom)
		var half: Vector2 = Vector2(1280, 720) / zoom / 2.0
		assert(game._camera_half_view().is_equal_approx(half))
		assert(game._camera.limit_top == 0 if zoom >= 1.5 else game._camera.limit_top < 0)
		assert(is_equal_approx(game._camera.position.y, game._camera_center_y_for(game._camera_target.y)))
		if zoom < 1.5:
			assert(is_equal_approx(game._camera.position.y, 240.0))
		assert(is_equal_approx(game._visuals.wind_indicator.shaft.polygon[0].y, game._camera.position.y + half.y - 8.0))
	game.set_camera_zoom(2.0)
	game._set_camera_target(600, 400)
	assert(is_equal_approx(game._camera.position.y, 480.0 - game._camera_half_view().y))
	game._set_camera_target(600, 100)
	assert(game._camera.position.y < 480.0 - game._camera_half_view().y)
	game._camera.zoom = Vector2.ONE
	game._process(0.0)
	assert(game._camera.zoom.is_equal_approx(Vector2.ONE * game.gameplay_values().camera_zoom))
	assert(is_equal_approx(game._camera.position.y, game._camera_center_y_for(100)))
	game.gorilla_positions[game.active_player_index].y = 120.0
	game._focus_active_player()
	assert(is_equal_approx(game._camera.position.y - game._camera_half_view().y, 88.0))


func test_low_shot_keeps_the_foreground_in_view() -> void:
	var game := _open("16bit")
	game.set_camera_zoom(2.0)
	# A real low shot retains the foreground while it remains below the dead zone.
	game.start_match(0)
	game.player_one.angle_degrees = 5
	game.player_one.velocity = 45
	game._fire_shot()
	for step in 20:
		if game.phase != GameController.Phase.PROJECTILE:
			break
		game._advance_projectile(1.0 / 60.0)
		if game.phase == GameController.Phase.PROJECTILE and game._visuals._banana.position.y >= 480.0 - 2.0 * game._camera_half_view().y * (1.0 - game.CAMERA_TOP_FRACTION):
			assert(is_equal_approx(game._camera.position.y, 480.0 - game._camera_half_view().y))


func test_high_shot_pans_up_and_returns() -> void:
	var game := _open("16bit")
	game.set_camera_zoom(2.0)
	# A real high shot pans up and returns as the banana descends.
	game.start_match(0)
	game.camera_follow_y = true
	game.player_one.angle_degrees = 85
	game.player_one.velocity = 80
	game._fire_shot()
	var bottom: float = 480.0 - game._camera_half_view().y
	var highest_camera: float = bottom
	var saw_descent := false
	for step in 1200:
		if game.phase != GameController.Phase.PROJECTILE:
			break
		game._advance_projectile(1.0 / 60.0)
		if game.phase != GameController.Phase.PROJECTILE:
			break
		highest_camera = minf(highest_camera, game._camera.position.y)
		assert(game._camera.position.y >= game._camera_half_view().y)
		assert(game._camera.position.y <= bottom)
		if game._projectile_velocity.y > 0 and game._camera.position.y > highest_camera + 2.0:
			saw_descent = true
		if step == 20:
			game.set_camera_zoom(1.25)
			assert(is_equal_approx(game._camera.position.y, 240.0))
			game.set_camera_zoom(2.0)
			assert(is_equal_approx(game._camera.position.y, game._camera_center_y_for(game._visuals._banana.position.y)))
	assert(highest_camera < bottom and saw_descent)


func test_camera_can_stay_on_the_aim_view() -> void:
	var game := _open("16bit")
	game.set_camera_zoom(2.0)
	# Low targets preserve the foreground; disabling Y keeps the aim framing.
	game.start_match(0)
	game.camera_follow_y = false
	game.camera_follow_x = false
	game.player_one.angle_degrees = 85
	game.player_one.velocity = 80
	game._fire_shot()
	var locked_y: float = game._camera.position.y
	var locked_x: float = game._camera.position.x
	for step in 30:
		game._advance_projectile(1.0 / 60.0)
	assert(is_equal_approx(game._camera.position.y, locked_y))
	assert(is_equal_approx(game._camera.position.x, locked_x))


func test_impacts_are_framed_and_shake() -> void:
	var game := _open("16bit")
	game.set_camera_zoom(2.0)
	var district = game.environment
	var bottom: float = 480.0 - game._camera_half_view().y
	game.start_match(0)
	game.camera_follow_y = false
	game.camera_follow_x = false
	game.player_one.angle_degrees = 85
	game.player_one.velocity = 80
	game._fire_shot()
	game.camera_follow_x = true
	game.camera_follow_y = true
	game._round.begin_impact_pause(Vector2(900, 50), RoundController.ImpactResolution.MISS)
	assert(game._camera.position.y < bottom)
	assert(is_equal_approx(game._camera.position.y - game._camera_half_view().y, 18.0))
	game._round.begin_impact_pause(Vector2(900, 10), RoundController.ImpactResolution.MISS)
	assert(is_equal_approx(game._camera.position.y, game._camera_half_view().y))
	game._round.begin_impact_pause(Vector2(900, 50), RoundController.ImpactResolution.MISS)
	game.set_camera_zoom(1.25)
	assert(is_equal_approx(game._camera.position.y, 240.0))
	game.set_camera_zoom(2.0)
	assert(is_equal_approx(game._camera.position.y, game._camera_center_y_for(18)))
	game._camera.impact_shake_y_enabled = true
	game._round.impact_elapsed = 1.0 / 48.0
	game._round.shake_camera()
	var visible_bottom: float = game._camera.position.y + game._camera.offset.y + game._camera_half_view().y
	assert(is_equal_approx(game._visuals.wind_indicator.shaft.polygon[0].y, visible_bottom - 8.0))
	assert(game._camera.offset == Vector2(2, 2))
	district.motion = false
	game._round.shake_camera()
	assert(game._camera.offset == Vector2.ZERO)
	assert(is_equal_approx(game._visuals.wind_indicator.shaft.polygon[0].y, game._camera.position.y + game._camera_half_view().y - 8.0))
	district.motion = true


func test_camera_settings_apply_immediately() -> void:
	var game := _open("16bit")
	game.set_camera_zoom(2.0)
	game.start_match(0)
	# Camera presets are editable, including immediate transitions at zero blend.
	game._camera.subject_headroom = 40.0
	game.gorilla_positions[game.active_player_index].y = 120.0
	game._focus_active_player()
	assert(is_equal_approx(game._camera.position.y - game._camera_half_view().y, 80.0))
	game._camera.subject_headroom = 32.0
	game._camera.blend_radius = 0.0
	game._camera.vertical_blend_duration = 0.0
	game._camera.begin_flight()
	game._camera.follow(Vector2(650, 50), 1.0, 0.1, true, true)
	assert(is_equal_approx(game._camera.position.x, game._camera.center_x(650)))
	assert(is_equal_approx(game._camera.position.y, game._camera.center_y(50)))


func test_seasons_change_the_look_but_not_the_city() -> void:
	var game := _open("16bit")
	game.set_camera_zoom(2.0)
	var district = game.environment
	game.start_match(18)
	var city := game.building_generator
	var roofs := city.generated_buildings.duplicate()
	var point := Vector2(roofs[2].get_center())
	city.clear_radius(point,10.5)
	for i in 4:
		assert(district.season == i)
		assert(district.scenery.layers[0].texture.resource_path.ends_with("sky%d.png" % i))
		assert(game._visuals._sun._night == AmbientPhase.is_night(i))
		assert(not city.contains_solid_at(point))
		assert(game._audio.get_node("Music").playing)
		press(game,KEY_S)
	assert(city.generated_buildings == roofs)


func test_help_and_effect_keys() -> void:
	var game := _open("16bit")
	game.set_camera_zoom(2.0)
	var district = game.environment
	game.start_match(18)
	press(game,KEY_H)
	assert(_help(game).visible)
	press(game,KEY_M)
	press(game,KEY_N)
	press(game,KEY_F)
	press(game,KEY_P)
	assert(not game._audio.sound_enabled and not district.particles and not district.motion and game._audio.get_node("Music").volume_db < -50)
	game._set_camera_target(800)
	district._process(.01)
	assert(district.scenery.layers[3].position.x == roundf(game._camera.position.x - game._camera_half_view().x))
	press(game,KEY_P)
	district._process(.01)
	var left := roundf(game._camera.position.x - game._camera_half_view().x)
	assert(district.scenery.layers[3].position.x == left - roundf(left * 0.6))
	press(game,KEY_SPACE)
	assert(not _help(game).visible and district.hud.last[0].contains("45"))
	press(game,KEY_S)
	assert(district.season == 0)


func test_bell_win_and_replay() -> void:
	var game := _open("16bit")
	game.set_camera_zoom(2.0)
	var district = game.environment
	game.start_match(18)
	var city := game.building_generator
	var roofs := city.generated_buildings.duplicate()
	var point := Vector2(roofs[2].get_center())
	city.clear_radius(point, 10.5)
	press(game, KEY_F)
	assert(not district.particles)
	press(game, KEY_SPACE)
	game._visuals._banana.position = district.bell - Vector2(24,0)
	game._projectile_velocity = Vector2(96,0)
	game._step_projectile(.5)
	assert(district.bell_hit and game.player_one.score == 0)
	game.gameplay_values().round_count = 1
	game._resolve_gorilla_hit(1)
	assert(game.player_one.score == 1 and district.burst_time == 0)
	game._process(game.impact_values().hold + .05)
	game._process(5)
	game._process(game.gameplay_values().round_pause + .05)
	assert(game.phase == GameController.Phase.MATCH_OVER)
	press(game,KEY_T)
	assert(game.phase == GameController.Phase.AIMING and game.active_player_index == 1)
	assert(game.player_one.score == 0 and city.generated_buildings == roofs)
	assert(city.contains_solid_at(point))
	press(game, KEY_SPACE)
	for step in 1800:
		game._process(1.0/60)
		if game.phase == game.Phase.AIMING or game.phase == game.Phase.MATCH_OVER:
			break
	assert(game.phase == game.Phase.AIMING or game.phase == game.Phase.MATCH_OVER)


func test_loser_starts_every_round_and_replay_swaps_sides() -> void:
	var game := _open("16bit")
	game.set_camera_zoom(2.0)
	var city := game.building_generator
	# The defeated player starts the next round, including after a self-hit.
	game.gameplay_values().round_count = 3
	game.start_match(123456)
	var sequence: Array = [city.generated_buildings.duplicate(true)]
	finish_round(game, 1, 1)
	assert(game.active_player_index == 1 and game.player_one.score == 1)
	sequence.append(city.generated_buildings.duplicate(true))
	finish_round(game, 1, 0)
	assert(game.active_player_index == 1 and game.player_one.score == 2)
	sequence.append(city.generated_buildings.duplicate(true))
	finish_round(game, 0, 1)
	assert(game.phase == game.Phase.MATCH_OVER and game._round.last_round_loser == 0)
	assert(game.get_node("InterfaceController")._replay_label.visible and game.get_node("InterfaceController")._replay_label.text.contains("[T]"))
	press(game, KEY_T)
	assert(game.active_player_index == 1 and game.match_seed == 123456)
	assert(city.generated_buildings == sequence[0] and not game.replay_available)
	finish_round(game, 0, 1)
	assert(game.active_player_index == 0 and city.generated_buildings == sequence[1])
	finish_round(game, 0, 1)
	assert(game.active_player_index == 0 and city.generated_buildings == sequence[2])
	finish_round(game, 1, 0)
	assert(game.phase == game.Phase.MATCH_OVER)
	assert(game._round.last_round_loser == 1 and game._round.match_loser() == 0)
	assert(game.get_node("InterfaceController")._replay_label.visible and not game.get_node("InterfaceController")._replay_label.text.contains("[T]") and game.get_node("InterfaceController")._replay_label.text.contains("[R]"))
	press(game, KEY_T)
	assert(game.phase == game.Phase.MATCH_OVER and game.match_seed == 123456)
	press(game, KEY_R)
	assert(game.confirmation == game.Confirmation.RESTART)
	press(game, KEY_N)
	assert(game.phase == game.Phase.MATCH_OVER and not game.replay_available)
	press(game, KEY_R)
	press(game, KEY_Y)
	assert(game.phase == game.Phase.AIMING and game.active_player_index == 0)
	assert(game.match_seed != 123456 and game.replay_available)


func test_drawn_match_is_replayed_by_the_last_loser() -> void:
	var game := _open("16bit")
	game.set_camera_zoom(2.0)
	# A drawn match uses the final round loser for the next match.
	game.gameplay_values().round_count = 2
	game.start_match(123456)
	finish_round(game, 1, 0)
	finish_round(game, 0, 1)
	assert(game.player_one.score == game.player_two.score)
	press(game, KEY_T)
	assert(game.active_player_index == 0)


## Opens a mode for one test; gdUnit4 frees it afterwards.
func _open(mode: String) -> GameController:
	var scene: Node = auto_free(load(ModePaths.scene(mode)).instantiate())
	get_tree().root.add_child(scene)
	return scene.get_node("GameController")


func _help(game: GameController) -> Label:
	return game.get_node("InterfaceController")._help_label


func press(game: GameController, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	game._unhandled_input(event)


func finish_round(game: GameController, loser: int, owner: int) -> void:
	game._round.shooter = owner
	game._resolve_gorilla_hit(loser)
	game._process(game.impact_values().hold + .05)
	game._process(5)
	game._process(game.gameplay_values().round_pause + .05)
