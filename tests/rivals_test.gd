extends SceneTree

const SCENE := preload("res://modes/16bit/rooftop_rivals/prototype_16bit.tscn")
const BASE := preload("res://modes/8bit/prototype_8bit.tscn")


func _initialize() -> void:
	call_deferred("_run")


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


func _run() -> void:
	for path in ["prototype_CGA", "prototype_EGA", "prototype_8bit"]:
		var level: Node = load(preload("res://tests/mode_paths.gd").scene(path)).instantiate()
		root.add_child(level)
		var controller: GameController = level.get_node("GameController")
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
		level.free()
	for path in ["prototype_16bit", "prototype_neon", "prototype_glassgarden", "prototype_ember", "prototype_polar"]:
		var level: Node = load(preload("res://tests/mode_paths.gd").scene(path)).instantiate()
		root.add_child(level)
		var controller: GameController = level.get_node("GameController")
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
		level.free()
	var scene := SCENE.instantiate()
	root.add_child(scene)
	var game: GameController = scene.get_node("GameController")
	var district = game.environment
	var original := BASE.instantiate()
	root.add_child(original)
	var base: GameController = original.get_node("GameController")
	for seed_value in [18, 123456, 0]:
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
			print(case_id, " impact ", center)
	for edge in [0.0, 1280.0]:
		game._set_camera_target(edge)
		assert(is_equal_approx(absf(game._camera.position.x - edge), game._camera_half_view().x))
	# Pre-ready zoom overrides and live framing use the same camera calculation.
	var preset := SCENE.instantiate()
	preset.get_node("GameController").set_camera_zoom(1.25)
	root.add_child(preset)
	assert(preset.get_node("GameController")._camera.zoom.is_equal_approx(Vector2.ONE * 1.25))
	preset.free()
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
	game._round.advance(game.impact_values().hold + 0.1)
	game._camera.impact_shake_y_enabled = false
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
	game._camera.blend_radius = 12.0
	game._camera.vertical_blend_duration = 0.1
	game.camera_follow_x = true
	game.camera_follow_y = true
	original.free()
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
	# A drawn match uses the final round loser for the next match.
	game.gameplay_values().round_count = 2
	finish_round(game, 1, 0)
	finish_round(game, 0, 1)
	assert(game.player_one.score == game.player_two.score)
	press(game, KEY_T)
	assert(game.active_player_index == 0)
	scene.free()
	print("Rivals mode, three seeds, four districts, controls and rematch passed")
	quit()
