extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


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


func _check_wind_trajectory(controller: GameController, gravity_scale: float) -> void:
	controller.start_match()
	var original_wind: int = controller.wind
	var original_gravity: float = controller.gravity
	controller.gravity = 10.0
	for test_wind: int in [-10, 0, 10]:
		controller.wind = test_wind
		controller._fire_shot()
		var start: Vector2 = Vector2(controller._screen_size.x / 2.0, -1000.0)
		var initial_velocity: Vector2 = Vector2(12.0, -8.0)
		controller._banana.position = start
		controller._projectile_velocity = initial_velocity
		controller._advance_projectile(0.5)
		var expected_velocity: Vector2 = initial_velocity + Vector2(float(test_wind) / 10.0, 10.0 * gravity_scale) * 0.5
		assert(controller.phase == GameController.Phase.PROJECTILE)
		assert(controller._projectile_velocity.is_equal_approx(expected_velocity))
		assert(controller._banana.position.is_equal_approx(start + expected_velocity * 0.5))
	controller.gravity = original_gravity
	controller.wind = original_wind
	controller.start_match()


func _check_descending_roof_impact(controller: GameController) -> void:
	controller.start_match()
	var generator: BuildingSkylineGenerator = controller.building_generator
	var bounds: Rect2i = generator.generated_buildings[generator.generated_buildings.size() / 2]
	var x: int = bounds.position.x + bounds.size.x / 2
	var roof: int = bounds.position.y
	var impact: Vector2 = Vector2(x + 0.5, roof + 0.5)
	var before: Image = generator.destruction_image.duplicate()
	var previous_gravity: float = controller.gravity
	controller.gravity = 0.0
	controller._fire_shot()
	controller._banana.position = Vector2(x + 0.5, roof - 2.5)
	controller._projectile_velocity = Vector2(0, 40)
	controller._advance_projectile(0.1)
	controller.gravity = previous_gravity
	assert(controller.phase == GameController.Phase.TURN_PAUSE)
	assert(controller._impact_effect.visible)
	assert(controller._impact_effect.position + controller._impact_effect.size * 0.5 == impact)
	assert(controller._impact_material.get_shader_parameter("radius") == controller._screen_size.y / 50.0)
	assert(controller._impact_effect.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST)
	var radius: float = controller._explosion_radius
	for y: int in range(before.get_height()):
		for column: int in range(before.get_width()):
			var pixel_center: Vector2 = Vector2(column + 0.5, y + 0.5)
			var expected: Color = Color(0, 0, 0, 0) if pixel_center.distance_squared_to(impact) <= radius * radius else before.get_pixel(column, y)
			assert(generator.destruction_image.get_pixel(column, y) == expected)
	var below: Vector2 = impact + Vector2(0, floori(radius) + 1)
	assert(before.get_pixelv(Vector2i(below)).r > 0.5)
	assert(generator.contains_solid_at(below))
	controller._process(0.45)
	assert(controller.phase == GameController.Phase.AIMING and controller._impact_effect.visible)
	controller._process(2.0)
	assert(not controller._impact_effect.visible and controller._impact_steps == 0)
	controller._start_impact(impact)
	assert(controller._impact_effect.visible and controller._impact_material.get_shader_parameter("erased_steps") == 0)
	controller.start_match()
	assert(not controller._impact_effect.visible)


func _check_side_impacts(controller: GameController) -> void:
	var original_gravity: float = controller.gravity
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
		controller.gravity = 0.0
		controller.wind = 0
		controller._fire_shot()
		controller._banana.position = start
		controller._projectile_velocity = Vector2(direction * 40.0, 0)
		controller._advance_projectile(0.2)
		assert(controller.phase == GameController.Phase.TURN_PAUSE)
		assert(controller.active_player_index == 1 - owner)
		assert(controller._impact_effect.position + controller._impact_effect.size * 0.5 == impact)
		for row: int in range(size.y):
			for column: int in range(size.x):
				var pixel_center: Vector2 = Vector2(column + 0.5, row + 0.5)
				var erased: bool = pixel_center.distance_squared_to(impact) <= controller._explosion_radius * controller._explosion_radius
				var expected: Color = Color(0, 0, 0, 0) if erased else before.get_pixel(column, row)
				assert(generator.destruction_image.get_pixel(column, row) == expected)
	controller.gravity = original_gravity
	controller.start_match()


func _check_orientation(controller: GameController, player_two_toss: bool = false) -> void:
	var expected_flip: bool = controller.building_generator.source_mode != 0 or controller._gorilla_sprites[0].frame != 0
	assert(controller._gorilla_sprites[0].flip_h == expected_flip)
	assert(controller._gorilla_sprites[1].flip_h == player_two_toss)


func _check_sun_rendering(controller: GameController, expected_texture: Texture2D, expected_position: Vector2) -> void:
	var sun: Sprite2D = controller._sun
	assert(sun.texture == expected_texture)
	assert(sun.position == expected_position)
	assert(sun.scale == Vector2.ONE and sun.get_transform().get_scale() == Vector2.ONE)
	assert(sun.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST)
	assert(sun.offset == Vector2(0.5, 0.5))
	assert((sun.position + sun.offset - GameController.SUN_FRAME_SIZE * 0.5).floor() == sun.position + sun.offset - GameController.SUN_FRAME_SIZE * 0.5)
	assert(sun.hframes == 2 and sun.vframes == 1)
	assert(Vector2(sun.texture.get_size()) / Vector2(sun.hframes, sun.vframes) == GameController.SUN_FRAME_SIZE)
	assert(sun.frame == 0)
	var image: Image = sun.texture.get_image()
	for frame_index: int in range(sun.hframes):
		for y: int in range(int(GameController.SUN_FRAME_SIZE.y)):
			for x: int in range(int(GameController.SUN_FRAME_SIZE.x) / 2):
				var frame_left: int = frame_index * int(GameController.SUN_FRAME_SIZE.x)
				assert(image.get_pixel(frame_left + x, y).is_equal_approx(image.get_pixel(frame_left + int(GameController.SUN_FRAME_SIZE.x) - 1 - x, y)))
	var sample: Vector2 = Vector2.ZERO
	var found: bool = false
	for y: int in range(int(GameController.SUN_FRAME_SIZE.y)):
		for x: int in range(int(GameController.SUN_FRAME_SIZE.x)):
			if image.get_pixel(x, y).is_equal_approx(controller._sun_color):
				sample = sun.position + sun.offset + Vector2(x, y) - GameController.SUN_FRAME_SIZE * 0.5 + Vector2.ONE * 0.5
				found = true
				break
		if found:
			break
	assert(found)
	controller._fire_shot()
	controller._check_sun_sample(sample)
	assert(sun.frame == 1 and not controller._banana.visible)
	controller._check_sun_sample(sun.position + Vector2(30.0, 0.0))
	assert(sun.frame == 1 and controller._banana.visible)
	controller._reset_sun_after_shot()
	assert(sun.frame == 0)
	controller.start_match()


func _check_toss_orientation(controller: GameController) -> void:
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
				var sprite: Sprite2D = controller._gorilla_sprites[index]
				var expected_texture: Texture2D = GameController.GORILLA_CGA_TEXTURE if controller._is_cga else GameController.GORILLA_EGA_TEXTURE
				assert(sprite.texture == expected_texture)
				assert(sprite.hframes == 3 and sprite.vframes == 1)
				assert(Vector2(sprite.texture.get_size()) / Vector2(sprite.hframes, sprite.vframes) == GameController.GORILLA_FRAME_SIZE)
				assert(sprite.scale == Vector2.ONE and sprite.get_transform().get_scale() == Vector2.ONE)
				assert(sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST)
				assert(sprite.position == positions[index])
				var origin: Vector2 = sprite.position + sprite.offset - GameController.GORILLA_FRAME_SIZE * 0.5
				assert(origin == origin.round())
				assert(absf(sprite.offset.x) == (0.5 if spacing == 21 else 0.0))
				offsets.append(sprite.offset)
			controller.active_player_index = player
			controller._fire_shot()
			assert(controller._gorilla_sprites[player].frame == (2 if player == 0 else 1))
			_check_orientation(controller, player == 1)
			for index: int in range(2):
				assert(controller.gorilla_positions[index] == positions[index])
				assert(controller._gorilla_sprites[index].position == positions[index])
				assert(controller._gorilla_sprites[index].offset == offsets[index])
			controller._handoff_turn()
			_check_orientation(controller)
			for index: int in range(2):
				assert(controller.gorilla_positions[index] == positions[index])
				assert(controller._gorilla_sprites[index].position == positions[index])
				assert(controller._gorilla_sprites[index].offset == offsets[index])
		controller.start_match()
		_check_orientation(controller)
		assert(controller._gorilla_sprites[player].frame == 0)
		controller.active_player_index = player
		controller._fire_shot()
		assert(controller._gorilla_sprites[player].frame == (2 if player == 0 else 1))
		_check_orientation(controller, player == 1)
		controller._handoff_turn()
		assert(controller._gorilla_sprites[player].frame == 0)
		_check_orientation(controller)


func _check_victory(controller: GameController, owner: int, victim: int) -> void:
	controller.start_match()
	_check_orientation(controller)
	victory_events.clear()
	controller.active_player_index = owner
	controller._fire_shot()
	controller._owner_was_cleared = true
	assert(controller._collides_with_gorilla(controller.gorilla_positions[victim]))
	var winner: int = 1 - owner if victim == owner else owner
	assert(controller._player(winner).score == 1 and controller._player(1 - winner).score == 0)
	assert(controller.active_player_index == 1 - owner)
	assert(not controller._gorilla_sprites[victim].visible and controller._gorilla_sprites[winner].visible)
	assert(controller.phase == GameController.Phase.VICTORY_DANCE)
	assert(controller._audio._players[1138].stream == load("res://assets/gorilla-bas-extract/audio/play-1138.wav"))
	var angle: float = controller._player(controller.active_player_index).angle_degrees
	var input: InputEventKey = InputEventKey.new()
	input.pressed = true
	input.keycode = KEY_RIGHT
	controller._unhandled_input(input)
	assert(controller._player(controller.active_player_index).angle_degrees == angle)
	for step: int in range(8):
		assert(victory_events.size() == step + 1)
		assert(victory_events[step] == Vector2i(winner, step))
		assert(controller._gorilla_sprites[winner].frame == 1 + step % 2)
		_check_orientation(controller)
		controller._process(0.19)
		assert(controller.phase == GameController.Phase.VICTORY_DANCE)
		assert(victory_events.size() == step + 1)
		controller._process(0.011)
	assert(victory_events.size() == 8)
	assert(controller.phase == GameController.Phase.ROUND_PAUSE)
	assert(controller._gorilla_sprites[winner].frame == 2)
	_check_orientation(controller)
	controller._process(1.4)
	assert(controller.round_number == 2 and controller.phase == GameController.Phase.AIMING)
	_check_orientation(controller)


func _tap(controller: GameController, key: InputEventKey) -> void:
	controller._unhandled_input(key)
	var release: InputEventKey = InputEventKey.new()
	release.keycode = key.keycode
	controller._input(release)


func _run() -> void:
	var scene: PackedScene = load("res://scenes/prototype/prototype_EGA.tscn")
	var prototype: Node = scene.instantiate()
	root.add_child(prototype)
	var viewport_container: SubViewportContainer = prototype.get_node("GameViewportContainer")
	var viewport: SubViewport = prototype.get_node("GameViewportContainer/GameViewport")
	var world: Node2D = viewport.get_node("GameWorld")
	var controller: GameController = prototype.get_node("GameController")
	var generator: BuildingSkylineGenerator = world as BuildingSkylineGenerator
	controller.victory_pose_started.connect(_on_victory_pose)
	_check_toss_orientation(controller)
	controller.start_match()
	_check_sun_rendering(controller, load("res://assets/gorilla-bas-extract/textures/sun-ega-sheet.png"), Vector2(320.0, 25.0))
	assert(viewport_container.size == Vector2(640.0, 350.0))
	assert(viewport.size == Vector2i(640, 350))
	assert(controller.get_parent() == prototype)
	assert(controller.get_parent() != viewport)
	assert(controller.get_node("InterfaceController") is InterfaceController)
	assert(not viewport_container.is_ancestor_of(controller))
	assert(prototype.find_children("*", "Camera2D", true, false).is_empty())
	assert(world.get_parent() == viewport)
	assert(controller.building_generator == generator)
	assert(controller.world_root == world)
	assert(controller.phase == GameController.Phase.AIMING)
	assert(controller.active_player_index == 0)
	assert(controller.player_one != controller.player_two)
	assert(controller.gorilla_positions.size() == 2)
	assert(generator.generated_buildings.size() >= 4)
	assert(generator.random_seed == controller.match_seed)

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
	for saved_phase: GameController.Phase in [GameController.Phase.AIMING, GameController.Phase.PROJECTILE, GameController.Phase.TURN_PAUSE, GameController.Phase.VICTORY_DANCE, GameController.Phase.ROUND_PAUSE, GameController.Phase.MATCH_OVER]:
		controller.phase = saved_phase
		controller._phase_timer = 0.37
		var position_before: Vector2 = controller._banana.position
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
		assert(controller.phase == saved_phase and controller._phase_timer == 0.37)
		assert(controller._banana.position == position_before and controller._projectile_elapsed == elapsed_before)
		assert(controller.player_one.angle_degrees == angle_before)
		restart.keycode = KEY_N
		controller._unhandled_input(restart)
		assert(controller.confirmation == GameController.Confirmation.NONE and controller.phase == saved_phase and controller._phase_timer == 0.37)
	controller.exit_requested.disconnect(controller._return_to_menu)
	controller.exit_requested.connect(_on_exit_requested)
	restart.keycode = KEY_E
	controller._unhandled_input(restart)
	restart.keycode = KEY_Y
	controller._unhandled_input(restart)
	assert(exit_count == 1 and controller.confirmation == GameController.Confirmation.NONE)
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
		controller._resolve_miss()
		controller._process(0.5)
		assert(state.velocity == 68.0 and controller.phase == GameController.Phase.AIMING)
		controller._process(0.5)
		assert(state.velocity == 68.0)
	controller.player_one.angle_degrees = 31.0
	controller.player_two.angle_degrees = 72.0
	controller.player_one.velocity = 35.0
	controller.player_two.velocity = 90.0
	controller._begin_round()
	assert(controller.player_one.angle_degrees == 31.0 and controller.player_two.angle_degrees == 72.0)
	assert(controller.player_one.velocity == 35.0 and controller.player_two.velocity == 90.0)
	controller.start_match()
	assert(controller.player_one.angle_degrees == 45.0 and controller.player_two.angle_degrees == 45.0)
	assert(controller.player_one.velocity == 60.0 and controller.player_two.velocity == 60.0)

	_check_wind_trajectory(controller, 1.0)
	assert(is_equal_approx(controller.banana_speed, 1.0))
	controller._fire_shot()
	assert(controller._banana.frame == 0 and is_zero_approx(controller._banana.rotation))
	controller._advance_projectile(0.11)
	assert(controller._banana.frame == 1)
	controller._advance_projectile(0.10)
	assert(controller._banana.frame == 3)
	controller._advance_projectile(0.10)
	assert(controller._banana.frame == 2)
	controller._advance_projectile(0.10)
	assert(controller._banana.frame == 0)
	controller.start_match()
	controller._fire_shot()
	controller._banana.position = Vector2(320.0, -1000.0)
	var launch_position: Vector2 = controller._banana.position
	var launch_velocity: Vector2 = controller._projectile_velocity
	controller._advance_projectile(0.02)
	var expected_position: Vector2 = controller._banana.position
	var expected_velocity: Vector2 = controller._projectile_velocity
	controller.banana_speed = 2.0
	controller._fire_shot()
	controller._banana.position = launch_position
	controller._projectile_velocity = launch_velocity
	controller._advance_projectile(0.01)
	assert(controller._banana.position.is_equal_approx(expected_position))
	assert(controller._projectile_velocity.is_equal_approx(expected_velocity))
	assert(is_equal_approx(controller._projectile_elapsed, 0.02))
	controller.banana_speed = 1.0
	controller.start_match()
	controller._fire_shot()
	assert(controller.phase == GameController.Phase.PROJECTILE)
	assert(controller.world_root.get_node("RuntimeGameVisuals/BananaProjectile").visible)
	var flight_steps: int = 0
	while controller.phase == GameController.Phase.PROJECTILE and flight_steps < 1200:
		controller._advance_projectile(1.0 / 60.0)
		flight_steps += 1
	assert(flight_steps < 1200)
	assert(controller.active_player_index == 1)
	_check_victory(controller, 1, 0)
	_check_victory(controller, 0, 0)
	controller.start_match()
	victory_events.clear()
	controller._fire_shot()
	assert(controller._collides_with_gorilla(controller.gorilla_positions[1]))
	controller.start_match()
	assert(controller.phase == GameController.Phase.AIMING and controller._victory_winner == -1)
	assert(not controller._audio._players[1138].playing and not controller._audio._players[1141].playing)
	controller._process(2.0)
	assert(victory_events.size() == 1 and controller.player_one.score == 0)
	controller.start_match()
	victory_events.clear()
	controller._fire_shot()
	controller._banana.position = Vector2(-20.0, -1000.0)
	controller._projectile_velocity = Vector2.ZERO
	controller._advance_projectile(0.01)
	assert(controller.phase == GameController.Phase.TURN_PAUSE and victory_events.is_empty())
	controller.start_match()
	controller._fire_shot()
	_check_descending_roof_impact(controller)
	_check_side_impacts(controller)
	controller._fire_shot()
	var impact_building: Rect2i = generator.generated_buildings[0]
	controller._banana.position = Vector2(impact_building.position) + Vector2(impact_building.size) * 0.5
	controller._projectile_velocity = Vector2.ZERO
	controller._advance_projectile(0.001)
	assert(controller.phase == GameController.Phase.TURN_PAUSE and victory_events.is_empty())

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

	controller.start_match()
	assert(controller.player_one.score == 0 and controller.player_two.score == 0)
	assert(controller.round_number == 1 and controller.active_player_index == 0)
	prototype.free()

	var cga_prototype: Node = load("res://scenes/prototype/prototype_CGA.tscn").instantiate()
	root.add_child(cga_prototype)
	var cga_container: SubViewportContainer = cga_prototype.get_node("GameViewportContainer")
	var cga_viewport: SubViewport = cga_prototype.get_node("GameViewportContainer/GameViewport")
	var cga_world: Node2D = cga_viewport.get_node("GameWorld")
	var cga_generator: BuildingSkylineGenerator = cga_world as BuildingSkylineGenerator
	var cga_controller: GameController = cga_prototype.get_node("GameController")
	cga_controller.victory_pose_started.connect(_on_victory_pose)
	_check_toss_orientation(cga_controller)
	_check_victory(cga_controller, 1, 0)
	_check_victory(cga_controller, 0, 0)
	cga_controller.start_match()
	assert(cga_container.size == Vector2(320.0, 200.0))
	assert(cga_viewport.size == Vector2i(320, 200))
	assert(cga_controller.building_generator == cga_generator)
	assert(cga_generator.source_mode == 0)
	assert(cga_generator.building_fills.tile_set.tile_size == Vector2i(4, 5))
	assert(cga_generator.outlines.z_index == 0)
	assert(cga_generator.building_fills.z_index == 1)
	assert(cga_generator.windows.z_index == 2)
	assert(cga_generator.generated_buildings.size() >= 4)
	assert(cga_controller._screen_size == Vector2(320.0, 200.0))
	assert(cga_controller._explosion_radius == 5.25)
	_check_wind_trajectory(cga_controller, 200.0 / 350.0)
	_check_descending_roof_impact(cga_controller)
	_check_side_impacts(cga_controller)
	assert(cga_controller._sun.texture == load("res://assets/gorilla-bas-extract/textures/sun-cga-sheet.png"))
	_check_sun_rendering(cga_controller, load("res://assets/gorilla-bas-extract/textures/sun-cga-sheet.png"), Vector2(160.0, 13.0))
	assert(cga_controller._gorilla_texture == load("res://assets/gorilla-bas-extract/textures/gorilla-cga-sheet.png"))
	assert(cga_controller._banana_texture == load("res://assets/gorilla-bas-extract/textures/banana-cga-sheet.png"))
	assert(cga_controller.gorilla_positions.size() == 2)
	var cga_sun_pixel: Vector2i = Vector2i(-1, -1)
	for y: int in range(int(GameController.SUN_FRAME_SIZE.y)):
		for x: int in range(int(GameController.SUN_FRAME_SIZE.x)):
			if cga_controller._sun_image.get_pixel(x, y).is_equal_approx(cga_controller._sun_color):
				cga_sun_pixel = Vector2i(x, y)
				break
		if cga_sun_pixel.x >= 0:
			break
	assert(cga_sun_pixel.x >= 0)
	var cga_sun_sample: Vector2 = cga_controller._sun.position + cga_controller._sun.offset + Vector2(cga_sun_pixel) - GameController.SUN_FRAME_SIZE * 0.5 + Vector2.ONE * 0.5
	cga_controller._fire_shot()
	cga_controller._check_sun_sample(cga_sun_sample)
	assert(cga_controller.phase == GameController.Phase.PROJECTILE)
	assert(cga_controller._sun.frame == 1 and not cga_controller._banana.visible)
	cga_controller._check_sun_sample(cga_controller._sun.position + Vector2(30.0, 0.0))
	assert(cga_controller._sun.frame == 1 and cga_controller._banana.visible)
	# The original reaction lasts for the whole shot, even after leaving the sun.
	cga_controller._banana.position = Vector2(160.0, -1000.0)
	cga_controller._projectile_velocity = Vector2.ZERO
	cga_controller._projectile_elapsed = 15.9
	for step: int in range(20):
		cga_controller._advance_projectile(0.1)
		assert(cga_controller.phase == GameController.Phase.PROJECTILE)
		assert(cga_controller._sun.frame == 1)
	assert(cga_controller._projectile_elapsed > 16.0)
	cga_controller._banana.position = Vector2(-13.0, -1000.0)
	cga_controller._advance_projectile(0.01)
	assert(cga_controller.phase == GameController.Phase.TURN_PAUSE)
	assert(cga_controller._sun.frame == 0 and not cga_controller._banana.visible)
	cga_controller.start_match()
	cga_controller._fire_shot()
	cga_controller._check_sun_sample(cga_sun_sample)
	assert(cga_controller._sun.frame == 1)
	assert(cga_controller._collides_with_gorilla(cga_controller.gorilla_positions[1]))
	assert(cga_controller._sun.frame == 0 and cga_controller.phase == GameController.Phase.VICTORY_DANCE)
	cga_controller.start_match()
	cga_controller._fire_shot()
	assert(cga_controller._banana.frame == 0)
	cga_controller._advance_projectile(0.11)
	assert(cga_controller._banana.frame == 1 and is_zero_approx(cga_controller._banana.rotation))
	var cga_flight_steps: int = 0
	while cga_controller.phase == GameController.Phase.PROJECTILE and cga_flight_steps < 1200:
		cga_controller._advance_projectile(1.0 / 60.0)
		cga_flight_steps += 1
	assert(cga_flight_steps < 1200)
	assert(cga_controller.active_player_index == 1)
	cga_prototype.free()
	print("Game controller checks passed")
	quit()
