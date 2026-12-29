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
		controller._visuals._banana.position = start
		controller._projectile_velocity = initial_velocity
		controller._advance_projectile(0.5)
		var expected_velocity: Vector2 = initial_velocity + Vector2(float(test_wind) / 10.0, 10.0 * gravity_scale) * 0.5
		if not (controller.phase == GameController.Phase.PROJECTILE):
			_fail_check()
			return
		if not (controller._projectile_velocity.is_equal_approx(expected_velocity)):
			_fail_check()
			return
		if not (controller._visuals._banana.position.is_equal_approx(start + expected_velocity * 0.5)):
			_fail_check()
			return
	controller.gravity = original_gravity
	controller.wind = original_wind
	controller.start_match()


func _check_crater_pixels(before: Image, after: Image, size: Vector2i, impact: Vector2, radius: float) -> bool:
	for row: int in range(size.y):
		for column: int in range(size.x):
			var pixel_center: Vector2 = Vector2(column + 0.5, row + 0.5)
			var erased: bool = pixel_center.distance_squared_to(impact) <= radius * radius
			var expected: Color = Color(0, 0, 0, 0) if erased else before.get_pixel(column, row)
			if not (after.get_pixel(column, row) == expected):
				_fail_check()
				return false
	return true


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
	controller._visuals._banana.position = Vector2(x + 0.5, roof - 2.5)
	controller._projectile_velocity = Vector2(0, 40)
	controller._advance_projectile(0.1)
	controller.gravity = previous_gravity
	if not (controller.phase == GameController.Phase.TURN_PAUSE):
		_fail_check()
		return
	if not (controller._visuals._impact_effect.visible):
		_fail_check()
		return
	if not (controller._visuals._impact_effect.position + controller._visuals._impact_effect.size * 0.5 == impact):
		_fail_check()
		return
	if not (controller._visuals._impact_material.get_shader_parameter("radius") == controller._screen_size.y / 50.0):
		_fail_check()
		return
	if not (controller._visuals._impact_effect.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST):
		_fail_check()
		return
	var radius: float = controller._explosion_radius
	if not _check_crater_pixels(before, generator.destruction_image, before.get_size(), impact, radius):
		return
	var below: Vector2 = impact + Vector2(0, floori(radius) + 1)
	if not (before.get_pixelv(Vector2i(below)).r > 0.5):
		_fail_check()
		return
	if not (generator.contains_solid_at(below)):
		_fail_check()
		return
	controller._process(0.45)
	if not (controller.phase == GameController.Phase.AIMING and controller._visuals._impact_effect.visible):
		_fail_check()
		return
	controller._process(2.0)
	if not (not controller._visuals._impact_effect.visible and controller._visuals._impact_steps == 0):
		_fail_check()
		return
	controller._visuals._start_impact(impact)
	if not (controller._visuals._impact_effect.visible and controller._visuals._impact_material.get_shader_parameter("erased_steps") == 0):
		_fail_check()
		return
	controller.start_match()
	if not (not controller._visuals._impact_effect.visible):
		_fail_check()
		return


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
		if not (generator.first_solid_on_segment(start, finish) == impact):
			_fail_check()
			return
		controller.active_player_index = owner
		controller.gravity = 0.0
		controller.wind = 0
		controller._fire_shot()
		controller._visuals._banana.position = start
		controller._projectile_velocity = Vector2(direction * 40.0, 0)
		controller._advance_projectile(0.2)
		if not (controller.phase == GameController.Phase.TURN_PAUSE):
			_fail_check()
			return
		if not (controller.active_player_index == 1 - owner):
			_fail_check()
			return
		if not (controller._visuals._impact_effect.position + controller._visuals._impact_effect.size * 0.5 == impact):
			_fail_check()
			return
		if not _check_crater_pixels(before, generator.destruction_image, size, impact, controller._explosion_radius):
			return
	controller.gravity = original_gravity
	controller.start_match()


func _check_orientation(controller: GameController, player_two_toss: bool = false) -> void:
	var expected_flip: bool = controller.building_generator.source_mode != 0 or controller._visuals._gorilla_sprites[0].frame != 0
	if not (controller._visuals._gorilla_sprites[0].flip_h == expected_flip):
		_fail_check()
		return
	if not (controller._visuals._gorilla_sprites[1].flip_h == player_two_toss):
		_fail_check()
		return


func _check_sun_rendering(controller: GameController, expected_texture: Texture2D, expected_position: Vector2) -> Vector2:
	var sun: Sprite2D = controller._visuals._sun
	if not (sun.texture == expected_texture):
		_fail_check()
		return Vector2.ZERO
	if not (sun.position == expected_position):
		_fail_check()
		return Vector2.ZERO
	if not (sun.scale == Vector2.ONE and sun.get_transform().get_scale() == Vector2.ONE):
		_fail_check()
		return Vector2.ZERO
	if not (sun.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST):
		_fail_check()
		return Vector2.ZERO
	if not (sun.offset == Vector2(0.5, 0.5)):
		_fail_check()
		return Vector2.ZERO
	if not ((sun.position + sun.offset - GameController.SUN_FRAME_SIZE * 0.5).floor() == sun.position + sun.offset - GameController.SUN_FRAME_SIZE * 0.5):
		_fail_check()
		return Vector2.ZERO
	if not (sun.hframes == 2 and sun.vframes == 1):
		_fail_check()
		return Vector2.ZERO
	if not (Vector2(sun.texture.get_size()) / Vector2(sun.hframes, sun.vframes) == GameController.SUN_FRAME_SIZE):
		_fail_check()
		return Vector2.ZERO
	if not (sun.frame == 0):
		_fail_check()
		return Vector2.ZERO
	var image: Image = sun.texture.get_image()
	for frame_index: int in range(sun.hframes):
		for y: int in range(int(GameController.SUN_FRAME_SIZE.y)):
			for x: int in range(int(GameController.SUN_FRAME_SIZE.x) / 2):
				var frame_left: int = frame_index * int(GameController.SUN_FRAME_SIZE.x)
				if not (image.get_pixel(frame_left + x, y).is_equal_approx(image.get_pixel(frame_left + int(GameController.SUN_FRAME_SIZE.x) - 1 - x, y))):
					_fail_check()
					return Vector2.ZERO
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
	if not (found):
		_fail_check()
		return Vector2.ZERO
	controller._fire_shot()
	controller._check_sun_sample(sample)
	if not (sun.frame == 1 and not controller._visuals._banana.visible):
		_fail_check()
		return Vector2.ZERO
	controller._check_sun_sample(sun.position + Vector2(30.0, 0.0))
	if not (sun.frame == 1 and controller._visuals._banana.visible):
		_fail_check()
		return Vector2.ZERO
	controller._reset_sun_after_shot()
	if not (sun.frame == 0):
		_fail_check()
		return Vector2.ZERO
	controller.start_match()
	return sample


func _check_gorilla_pose_stability(controller: GameController, positions: Array[Vector2], offsets: Array[Vector2]) -> bool:
	for index: int in range(2):
		if not (controller.gorilla_positions[index] == positions[index]):
			_fail_check()
			return false
		if not (controller._visuals._gorilla_sprites[index].position == positions[index]):
			_fail_check()
			return false
		if not (controller._visuals._gorilla_sprites[index].offset == offsets[index]):
			_fail_check()
			return false
	return true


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
				var sprite: Sprite2D = controller._visuals._gorilla_sprites[index]
				var expected_texture: Texture2D = GameVisuals.GORILLA_CGA_TEXTURE if controller._is_cga else GameVisuals.GORILLA_EGA_TEXTURE
				if not (sprite.texture == expected_texture):
					_fail_check()
					return
				if not (sprite.hframes == 3 and sprite.vframes == 1):
					_fail_check()
					return
				if not (Vector2(sprite.texture.get_size()) / Vector2(sprite.hframes, sprite.vframes) == GameController.GORILLA_FRAME_SIZE):
					_fail_check()
					return
				if not (sprite.scale == Vector2.ONE and sprite.get_transform().get_scale() == Vector2.ONE):
					_fail_check()
					return
				if not (sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST):
					_fail_check()
					return
				if not (sprite.position == positions[index]):
					_fail_check()
					return
				var origin: Vector2 = sprite.position + sprite.offset - GameController.GORILLA_FRAME_SIZE * 0.5
				if not (origin == origin.round()):
					_fail_check()
					return
				if not (absf(sprite.offset.x) == (0.5 if spacing == 21 else 0.0)):
					_fail_check()
					return
				offsets.append(sprite.offset)
			controller.active_player_index = player
			controller._fire_shot()
			if not (controller._visuals._gorilla_sprites[player].frame == (2 if player == 0 else 1)):
				_fail_check()
				return
			_check_orientation(controller, player == 1)
			if not _check_gorilla_pose_stability(controller, positions, offsets):
				return
			controller._handoff_turn()
			_check_orientation(controller)
			if not _check_gorilla_pose_stability(controller, positions, offsets):
				return
		controller.start_match()
		_check_orientation(controller)
		if not (controller._visuals._gorilla_sprites[player].frame == 0):
			_fail_check()
			return
		controller.active_player_index = player
		controller._fire_shot()
		if not (controller._visuals._gorilla_sprites[player].frame == (2 if player == 0 else 1)):
			_fail_check()
			return
		_check_orientation(controller, player == 1)
		controller._handoff_turn()
		if not (controller._visuals._gorilla_sprites[player].frame == 0):
			_fail_check()
			return
		_check_orientation(controller)


func _detect_and_resolve_gorilla(controller: GameController, point: Vector2) -> bool:
	var index: int = controller._gorilla_at_sample(point)
	if index < 0:
		return false
	controller._resolve_gorilla_hit(index)
	return true


func _check_projectile_resolution(controller: GameController) -> void:
	var original_gravity: float = controller.gravity
	for owner: int in [0, 1]:
		for victim: int in [0, 1]:
			controller.start_match()
			controller.active_player_index = owner
			controller._fire_shot()
			controller.wind = 0
			controller.gravity = 0.0
			var origin: Vector2 = controller.gorilla_positions[owner]
			controller._visuals._banana.position = origin
			controller._projectile_velocity = Vector2.ZERO
			controller._advance_projectile(0.01)
			if not (controller.phase == GameController.Phase.PROJECTILE and not controller._owner_was_cleared):
				_fail_check()
				return
			controller._visuals._banana.position = Vector2(controller._screen_size.x / 2.0, -1000.0)
			controller._advance_projectile(0.01)
			if not (controller._owner_was_cleared):
				_fail_check()
				return
			controller._visuals._banana.position = controller.gorilla_positions[victim]
			controller._advance_projectile(0.01)
			var winner: int = 1 - owner if victim == owner else owner
			if not (controller.phase == GameController.Phase.VICTORY_DANCE):
				_fail_check()
				return
			if not (controller._player(winner).score == 1 and controller._player(1 - winner).score == 0):
				_fail_check()
				return
			if not (not controller._visuals._banana.visible and not controller._visuals._gorilla_sprites[victim].visible):
				_fail_check()
				return
			if not (controller.active_player_index == 1 - owner):
				_fail_check()
				return
	controller.start_match()
	controller._fire_shot()
	controller._visuals._banana.position = Vector2(-20.0, -1000.0)
	controller._projectile_velocity = Vector2.ZERO
	controller._advance_projectile(0.01)
	if not (controller.phase == GameController.Phase.TURN_PAUSE and controller.active_player_index == 1):
		_fail_check()
		return
	if not (controller.player_one.score == 0 and controller.player_two.score == 0 and not controller._visuals._banana.visible):
		_fail_check()
		return
	controller.gravity = original_gravity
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
	controller.gorilla_positions[1] = Vector2(84.5, 100.5)
	var collision: GameController.ProjectileCollision = controller._sample_projectile_segment(start, finish)
	if not (collision.gorilla_index == 1 and collision.building_impact == null):
		_fail_check()
		return
	if not (controller.phase == GameController.Phase.PROJECTILE and controller.player_one.score == 0):
		_fail_check()
		return
	if not (controller._visuals._banana.visible and controller._visuals._gorilla_sprites[1].visible):
		_fail_check()
		return
	# An earlier building sample stops the segment before a later gorilla sample.
	controller.gorilla_positions[1] = Vector2(100.5, 100.5)
	if not (controller._gorilla_at_sample(Vector2(84.5, 100.5)) == -1 and controller._gorilla_at_sample(finish) == 1):
		_fail_check()
		return
	collision = controller._sample_projectile_segment(start, finish)
	if not (collision.gorilla_index == -1 and collision.building_impact == Vector2(84.5, 100.5)):
		_fail_check()
		return
	if not (image.get_pixel(84, 100).r > 0.5 and controller.phase == GameController.Phase.PROJECTILE):
		_fail_check()
		return
	controller.start_match()


func _check_victory(controller: GameController, owner: int, victim: int) -> void:
	controller.start_match()
	_check_orientation(controller)
	victory_events.clear()
	controller.active_player_index = owner
	controller._fire_shot()
	controller._owner_was_cleared = true
	if not (_detect_and_resolve_gorilla(controller, controller.gorilla_positions[victim])):
		_fail_check()
		return
	var winner: int = 1 - owner if victim == owner else owner
	if not (controller._player(winner).score == 1 and controller._player(1 - winner).score == 0):
		_fail_check()
		return
	if not (controller.active_player_index == 1 - owner):
		_fail_check()
		return
	if not (not controller._visuals._gorilla_sprites[victim].visible and controller._visuals._gorilla_sprites[winner].visible):
		_fail_check()
		return
	if not (controller.phase == GameController.Phase.VICTORY_DANCE):
		_fail_check()
		return
	if not (controller._audio._entries[1138].player.stream == load("res://assets/gorilla-bas-extract/audio/play-1138.wav")):
		_fail_check()
		return
	var angle: float = controller._player(controller.active_player_index).angle_degrees
	var input: InputEventKey = InputEventKey.new()
	input.pressed = true
	input.keycode = KEY_RIGHT
	controller._unhandled_input(input)
	if not (controller._player(controller.active_player_index).angle_degrees == angle):
		_fail_check()
		return
	for step: int in range(8):
		if not (victory_events.size() == step + 1):
			_fail_check()
			return
		if not (victory_events[step] == Vector2i(winner, step)):
			_fail_check()
			return
		if not (controller._visuals._gorilla_sprites[winner].frame == 1 + step % 2):
			_fail_check()
			return
		_check_orientation(controller)
		controller._process(0.19)
		if not (controller.phase == GameController.Phase.VICTORY_DANCE):
			_fail_check()
			return
		if not (victory_events.size() == step + 1):
			_fail_check()
			return
		controller._process(0.011)
	if not (victory_events.size() == 8):
		_fail_check()
		return
	if not (controller.phase == GameController.Phase.ROUND_PAUSE):
		_fail_check()
		return
	if not (controller._visuals._gorilla_sprites[winner].frame == 2):
		_fail_check()
		return
	_check_orientation(controller)
	controller._process(1.4)
	if not (controller.round_number == 2 and controller.phase == GameController.Phase.AIMING):
		_fail_check()
		return
	_check_orientation(controller)


func _tap(controller: GameController, key: InputEventKey) -> void:
	controller._unhandled_input(key)
	var release: InputEventKey = InputEventKey.new()
	release.keycode = key.keycode
	controller._input(release)


var _failed: bool = false


func _fail_check() -> void:
	_failed = true
	push_error("Game controller check failed; see stack trace for the failing condition.")
	quit(1)


func _run() -> void:
	_check_ega_setup_and_scenarios()
	if _failed:
		return
	_check_cga_scenarios()
	if _failed:
		return
	print("Game controller checks passed")
	quit(0)


func _check_ega_setup_and_scenarios() -> void:

	var scene: PackedScene = load("res://scenes/prototype/prototype_EGA.tscn")
	var prototype: Node = scene.instantiate()
	root.add_child(prototype)
	var viewport_container: SubViewportContainer = prototype.get_node("GameViewportContainer")
	var viewport: SubViewport = prototype.get_node("GameViewportContainer/GameViewport")
	var world: Node2D = viewport.get_node("GameWorld")
	var controller: GameController = prototype.get_node("GameController")
	var generator: BuildingSkylineGenerator = world as BuildingSkylineGenerator
	if not (controller._visuals.get_parent() == world and controller._visuals.name == "RuntimeGameVisuals"):
		_fail_check()
		return
	if not (controller._visuals.position == Vector2.ZERO):
		_fail_check()
		return
	if not (controller._visuals.get_node("BuildingImpact").z_index == 7):
		_fail_check()
		return
	if not (controller._visuals.get_node("Sun").z_index == 3):
		_fail_check()
		return
	if not (controller._visuals.get_node("Player1Gorilla").z_index == 4):
		_fail_check()
		return
	if not (controller._visuals.get_node("BananaProjectile").z_index == 6):
		_fail_check()
		return
	controller.victory_pose_started.connect(_on_victory_pose)
	_check_toss_orientation(controller)
	controller.start_match()
	_check_sun_rendering(controller, load("res://assets/gorilla-bas-extract/textures/sun-ega-sheet.png"), Vector2(320.0, 25.0))
	if not (viewport_container.size == Vector2(640.0, 350.0)):
		_fail_check()
		return
	if not (viewport.size == Vector2i(640, 350)):
		_fail_check()
		return
	if not (controller.get_parent() == prototype):
		_fail_check()
		return
	if not (controller.get_parent() != viewport):
		_fail_check()
		return
	if not (controller.get_node("InterfaceController") is InterfaceController):
		_fail_check()
		return
	if not (not viewport_container.is_ancestor_of(controller)):
		_fail_check()
		return
	if not (prototype.find_children("*", "Camera2D", true, false).is_empty()):
		_fail_check()
		return
	if not (world.get_parent() == viewport):
		_fail_check()
		return
	if not (controller.building_generator == generator):
		_fail_check()
		return
	if not (controller.world_root == world):
		_fail_check()
		return
	if not (controller.phase == GameController.Phase.AIMING):
		_fail_check()
		return
	if not (controller.active_player_index == 0):
		_fail_check()
		return
	if not (controller.player_one != controller.player_two):
		_fail_check()
		return
	if not (controller.gorilla_positions.size() == 2):
		_fail_check()
		return
	if not (generator.generated_buildings.size() >= 4):
		_fail_check()
		return
	if not (generator.random_seed == controller.match_seed):
		_fail_check()
		return

	_check_restart_confirmation(controller, generator)
	if _failed:
		return
	_check_input_repeat(controller)
	if _failed:
		return
	_check_projectile_behavior(controller, generator)
	if _failed:
		return
	var ega_visuals: GameVisuals = controller._visuals
	prototype.free()
	if not (not is_instance_valid(ega_visuals)):
		_fail_check()
		return


func _check_restart_confirmation(controller: GameController, generator: BuildingSkylineGenerator) -> void:

	var previous_seed: int = controller.match_seed
	for iteration: int in range(3):
		controller.start_match()
		if not (controller.match_seed != previous_seed):
			_fail_check()
			return
		if not (generator.random_seed == controller.match_seed):
			_fail_check()
			return
		previous_seed = controller.match_seed
	var restart: InputEventKey = InputEventKey.new()
	restart.pressed = true
	restart.keycode = KEY_R
	controller.phase = GameController.Phase.MATCH_OVER
	controller._unhandled_input(restart)
	if not (controller.confirmation == GameController.Confirmation.RESTART):
		_fail_check()
		return
	if not (controller.match_seed == previous_seed):
		_fail_check()
		return
	restart.keycode = KEY_Y
	controller._unhandled_input(restart)
	if not (controller.match_seed != previous_seed):
		_fail_check()
		return
	if not (generator.random_seed == controller.match_seed and controller.round_number == 1):
		_fail_check()
		return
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
	if not (controller.match_seed != previous_seed and controller.round_number == 1):
		_fail_check()
		return
	if not (controller.player_one.score == 0 and controller.player_two.score == 0):
		_fail_check()
		return
	if not (controller.player_one.angle_degrees == 45.0 and controller.player_two.angle_degrees == 45.0):
		_fail_check()
		return
	if not (controller.player_one.velocity == 60.0 and controller.player_two.velocity == 60.0):
		_fail_check()
		return
	for saved_phase: GameController.Phase in [GameController.Phase.AIMING, GameController.Phase.PROJECTILE, GameController.Phase.TURN_PAUSE, GameController.Phase.VICTORY_DANCE, GameController.Phase.ROUND_PAUSE, GameController.Phase.MATCH_OVER]:
		controller.phase = saved_phase
		controller._phase_timer = 0.37
		var position_before: Vector2 = controller._visuals._banana.position
		var elapsed_before: float = controller._projectile_elapsed
		var angle_before: float = controller.player_one.angle_degrees
		restart.keycode = KEY_E
		controller._unhandled_input(restart)
		if not (controller.confirmation == GameController.Confirmation.EXIT):
			_fail_check()
			return
		restart.keycode = KEY_RIGHT
		controller._unhandled_input(restart)
		restart.keycode = KEY_SPACE
		controller._unhandled_input(restart)
		controller._process(2.0)
		if not (controller.phase == saved_phase and controller._phase_timer == 0.37):
			_fail_check()
			return
		if not (controller._visuals._banana.position == position_before and controller._projectile_elapsed == elapsed_before):
			_fail_check()
			return
		if not (controller.player_one.angle_degrees == angle_before):
			_fail_check()
			return
		restart.keycode = KEY_N
		controller._unhandled_input(restart)
		if not (controller.confirmation == GameController.Confirmation.NONE and controller.phase == saved_phase and controller._phase_timer == 0.37):
			_fail_check()
			return
	controller.exit_requested.disconnect(controller._return_to_menu)
	controller.exit_requested.connect(_on_exit_requested)
	restart.keycode = KEY_E
	controller._unhandled_input(restart)
	restart.keycode = KEY_Y
	controller._unhandled_input(restart)
	if not (exit_count == 1 and controller.confirmation == GameController.Confirmation.NONE):
		_fail_check()
		return
	controller.start_match()
	var match_seed: int = controller.match_seed
	controller.round_number = 2
	controller._begin_round()
	if not (controller.match_seed == match_seed):
		_fail_check()
		return
	if not (generator.random_seed == (match_seed + 7919) % 2147483647):
		_fail_check()
		return
	var round_layout: Array[Dictionary] = [_snapshot(generator.building_fills), _snapshot(generator.outlines), _snapshot(generator.windows)]
	var round_wind: int = controller.wind
	controller._begin_round()
	if not (controller.match_seed == match_seed and controller.wind == round_wind):
		_fail_check()
		return
	if not (round_layout == [_snapshot(generator.building_fills), _snapshot(generator.outlines), _snapshot(generator.windows)]):
		_fail_check()
		return
	if not (controller.wind == generator.wind and controller.wind >= -15 and controller.wind <= 15):
		_fail_check()
		return
	if not (controller.gorilla_positions.size() == 2):
		_fail_check()
		return


func _check_input_repeat(controller: GameController) -> void:

	var player_two_angle: float = controller.player_two.angle_degrees
	controller.player_one.angle_degrees += 1.0
	if not (controller.player_two.angle_degrees == player_two_angle):
		_fail_check()
		return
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
		if not (active.angle_degrees == (46.0 if player_index == 0 else 44.0)):
			_fail_check()
			return
		angle_input.keycode = KEY_RIGHT
		_tap(controller, angle_input)
		if not (active.angle_degrees == 45.0 and inactive.angle_degrees == inactive_angle):
			_fail_check()
			return
		active.angle_degrees = 85.0
		angle_input.keycode = KEY_LEFT if player_index == 0 else KEY_RIGHT
		_tap(controller, angle_input)
		if not (active.angle_degrees == 85.0):
			_fail_check()
			return
		active.angle_degrees = 5.0
		angle_input.keycode = KEY_RIGHT if player_index == 0 else KEY_LEFT
		_tap(controller, angle_input)
		if not (active.angle_degrees == 5.0):
			_fail_check()
			return
		active.angle_degrees = 45.0
		var velocity: float = active.velocity
		angle_input.keycode = KEY_UP
		_tap(controller, angle_input)
		if not (active.velocity == velocity + 1.0):
			_fail_check()
			return
		angle_input.keycode = KEY_DOWN
		_tap(controller, angle_input)
		if not (active.velocity == velocity):
			_fail_check()
			return
	controller.active_player_index = 0
	if not (PlayerState.new().angle_degrees == 45.0 and PlayerState.new().velocity == 60.0):
		_fail_check()
		return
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
				if not (state.velocity == before_velocity - 1.0):
					_fail_check()
					return
			else:
				var direction: float = 1.0 if (arrow == KEY_LEFT) == (player_index == 0) else -1.0
				if not (state.angle_degrees == before_angle + direction):
					_fail_check()
					return
			key.pressed = false
			controller._input(key)
			key.pressed = true
		state.velocity = 60.0
		key.keycode = KEY_UP
		controller._unhandled_input(key)
		if not (state.velocity == 61.0):
			_fail_check()
			return
		key.echo = true
		controller._unhandled_input(key)
		key.echo = false
		controller._unhandled_input(key)
		if not (state.velocity == 61.0):
			_fail_check()
			return
		controller._process(0.499)
		if not (state.velocity == 61.0):
			_fail_check()
			return
		controller._process(0.002)
		if not (state.velocity == 62.0):
			_fail_check()
			return
		controller._process(0.125)
		if not (state.velocity == 63.0):
			_fail_check()
			return
		controller._process(0.5)
		if not (state.velocity == 67.0):
			_fail_check()
			return
		key.pressed = false
		controller._input(key)
		controller._process(0.5)
		if not (state.velocity == 67.0):
			_fail_check()
			return
		key.pressed = true
		controller._unhandled_input(key)
		controller._process(0.499)
		if not (state.velocity == 68.0):
			_fail_check()
			return
		controller._fire_shot()
		controller._resolve_miss()
		controller._process(0.5)
		if not (state.velocity == 68.0 and controller.phase == GameController.Phase.AIMING):
			_fail_check()
			return
		controller._process(0.5)
		if not (state.velocity == 68.0):
			_fail_check()
			return
	controller.player_one.angle_degrees = 31.0
	controller.player_two.angle_degrees = 72.0
	controller.player_one.velocity = 35.0
	controller.player_two.velocity = 90.0
	controller._begin_round()
	if not (controller.player_one.angle_degrees == 31.0 and controller.player_two.angle_degrees == 72.0):
		_fail_check()
		return
	if not (controller.player_one.velocity == 35.0 and controller.player_two.velocity == 90.0):
		_fail_check()
		return
	controller.start_match()
	if not (controller.player_one.angle_degrees == 45.0 and controller.player_two.angle_degrees == 45.0):
		_fail_check()
		return
	if not (controller.player_one.velocity == 60.0 and controller.player_two.velocity == 60.0):
		_fail_check()
		return


func _check_projectile_behavior(controller: GameController, generator: BuildingSkylineGenerator) -> void:

	_check_wind_trajectory(controller, 1.0)
	if not (is_equal_approx(controller.banana_speed, 1.0)):
		_fail_check()
		return
	controller._fire_shot()
	if not (controller._visuals._banana.frame == 0 and is_zero_approx(controller._visuals._banana.rotation)):
		_fail_check()
		return
	controller._advance_projectile(0.11)
	if not (controller._visuals._banana.frame == 1):
		_fail_check()
		return
	controller._advance_projectile(0.10)
	if not (controller._visuals._banana.frame == 3):
		_fail_check()
		return
	controller._advance_projectile(0.10)
	if not (controller._visuals._banana.frame == 2):
		_fail_check()
		return
	controller._advance_projectile(0.10)
	if not (controller._visuals._banana.frame == 0):
		_fail_check()
		return
	controller.start_match()
	controller._fire_shot()
	controller._visuals._banana.position = Vector2(320.0, -1000.0)
	var launch_position: Vector2 = controller._visuals._banana.position
	var launch_velocity: Vector2 = controller._projectile_velocity
	controller._advance_projectile(0.02)
	var expected_position: Vector2 = controller._visuals._banana.position
	var expected_velocity: Vector2 = controller._projectile_velocity
	controller.banana_speed = 2.0
	controller._fire_shot()
	controller._visuals._banana.position = launch_position
	controller._projectile_velocity = launch_velocity
	controller._advance_projectile(0.01)
	if not (controller._visuals._banana.position.is_equal_approx(expected_position)):
		_fail_check()
		return
	if not (controller._projectile_velocity.is_equal_approx(expected_velocity)):
		_fail_check()
		return
	if not (is_equal_approx(controller._projectile_elapsed, 0.02)):
		_fail_check()
		return
	controller.banana_speed = 1.0
	controller.start_match()
	controller._fire_shot()
	if not (controller.phase == GameController.Phase.PROJECTILE):
		_fail_check()
		return
	if not (controller.world_root.get_node("RuntimeGameVisuals/BananaProjectile").visible):
		_fail_check()
		return
	var flight_steps: int = 0
	while controller.phase == GameController.Phase.PROJECTILE and flight_steps < 1200:
		controller._advance_projectile(1.0 / 60.0)
		flight_steps += 1
	if not (flight_steps < 1200):
		_fail_check()
		return
	if not (controller.active_player_index == 1):
		_fail_check()
		return
	_check_victory(controller, 1, 0)
	_check_victory(controller, 0, 0)
	controller.start_match()
	victory_events.clear()
	controller._fire_shot()
	if not (_detect_and_resolve_gorilla(controller, controller.gorilla_positions[1])):
		_fail_check()
		return
	controller.start_match()
	if not (controller.phase == GameController.Phase.AIMING and controller._victory_winner == -1):
		_fail_check()
		return
	if not (not controller._audio._entries[1138].player.playing and not controller._audio._entries[1141].player.playing):
		_fail_check()
		return
	controller._process(2.0)
	if not (victory_events.size() == 1 and controller.player_one.score == 0):
		_fail_check()
		return
	controller.start_match()
	victory_events.clear()
	controller._fire_shot()
	controller._visuals._banana.position = Vector2(-20.0, -1000.0)
	controller._projectile_velocity = Vector2.ZERO
	controller._advance_projectile(0.01)
	if not (controller.phase == GameController.Phase.TURN_PAUSE and victory_events.is_empty()):
		_fail_check()
		return
	controller.start_match()
	controller._fire_shot()
	_check_descending_roof_impact(controller)
	_check_side_impacts(controller)
	_check_projectile_resolution(controller)
	_check_projectile_sample_order(controller)
	controller._fire_shot()
	var impact_building: Rect2i = generator.generated_buildings[0]
	controller._visuals._banana.position = Vector2(impact_building.position) + Vector2(impact_building.size) * 0.5
	controller._projectile_velocity = Vector2.ZERO
	controller._advance_projectile(0.001)
	if not (controller.phase == GameController.Phase.TURN_PAUSE and victory_events.is_empty()):
		_fail_check()
		return

	controller.start_match()
	var test_building: Rect2i = generator.generated_buildings[0]
	var center: Vector2 = Vector2(test_building.position) + Vector2(test_building.size) * 0.5
	if not (generator.contains_solid_at(center)):
		_fail_check()
		return
	var cells_before: Array[Dictionary] = [_snapshot(generator.building_fills), _snapshot(generator.outlines), _snapshot(generator.windows)]
	if not (controller._explosion_radius == 10.5):
		_fail_check()
		return
	controller._clear_crater(center)
	if not (not generator.contains_solid_at(center)):
		_fail_check()
		return
	if not (cells_before == [_snapshot(generator.building_fills), _snapshot(generator.outlines), _snapshot(generator.windows)]):
		_fail_check()
		return
	controller._begin_round()
	if not (generator.contains_solid_at(center)):
		_fail_check()
		return

	controller.start_match()
	if not (controller.player_one.score == 0 and controller.player_two.score == 0):
		_fail_check()
		return
	if not (controller.round_number == 1 and controller.active_player_index == 0):
		_fail_check()
		return

func _check_cga_scenarios() -> void:

	var cga_prototype: Node = load("res://scenes/prototype/prototype_CGA.tscn").instantiate()
	root.add_child(cga_prototype)
	var cga_container: SubViewportContainer = cga_prototype.get_node("GameViewportContainer")
	var cga_viewport: SubViewport = cga_prototype.get_node("GameViewportContainer/GameViewport")
	var cga_world: Node2D = cga_viewport.get_node("GameWorld")
	var cga_generator: BuildingSkylineGenerator = cga_world as BuildingSkylineGenerator
	var cga_controller: GameController = cga_prototype.get_node("GameController")
	if not (cga_controller._visuals.get_parent() == cga_world and cga_controller._visuals.name == "RuntimeGameVisuals"):
		_fail_check()
		return
	if not (cga_controller._visuals.position == Vector2.ZERO):
		_fail_check()
		return
	cga_controller.victory_pose_started.connect(_on_victory_pose)
	_check_toss_orientation(cga_controller)
	_check_victory(cga_controller, 1, 0)
	_check_victory(cga_controller, 0, 0)
	cga_controller.start_match()
	if not (cga_container.size == Vector2(320.0, 200.0)):
		_fail_check()
		return
	if not (cga_viewport.size == Vector2i(320, 200)):
		_fail_check()
		return
	if not (cga_controller.building_generator == cga_generator):
		_fail_check()
		return
	if not (cga_generator.source_mode == 0):
		_fail_check()
		return
	if not (cga_generator.building_fills.tile_set.tile_size == Vector2i(4, 5)):
		_fail_check()
		return
	if not (cga_generator.outlines.z_index == 0):
		_fail_check()
		return
	if not (cga_generator.building_fills.z_index == 1):
		_fail_check()
		return
	if not (cga_generator.windows.z_index == 2):
		_fail_check()
		return
	if not (cga_generator.generated_buildings.size() >= 4):
		_fail_check()
		return
	if not (cga_controller._screen_size == Vector2(320.0, 200.0)):
		_fail_check()
		return
	if not (cga_controller._explosion_radius == 5.25):
		_fail_check()
		return
	_check_wind_trajectory(cga_controller, 200.0 / 350.0)
	_check_descending_roof_impact(cga_controller)
	_check_side_impacts(cga_controller)
	_check_projectile_resolution(cga_controller)
	_check_projectile_sample_order(cga_controller)
	if not (cga_controller._visuals._sun.texture == load("res://assets/gorilla-bas-extract/textures/sun-cga-sheet.png")):
		_fail_check()
		return
	var cga_sun_sample: Vector2 = _check_sun_rendering(cga_controller, load("res://assets/gorilla-bas-extract/textures/sun-cga-sheet.png"), Vector2(160.0, 13.0))
	if _failed:
		return
	if not (cga_controller._visuals._gorilla_texture == load("res://assets/gorilla-bas-extract/textures/gorilla-cga-sheet.png")):
		_fail_check()
		return
	if not (cga_controller._visuals._banana_texture == load("res://assets/gorilla-bas-extract/textures/banana-cga-sheet.png")):
		_fail_check()
		return
	if not (cga_controller.gorilla_positions.size() == 2):
		_fail_check()
		return
	cga_controller._fire_shot()
	cga_controller._check_sun_sample(cga_sun_sample)
	if not (cga_controller.phase == GameController.Phase.PROJECTILE):
		_fail_check()
		return
	if not (cga_controller._visuals._sun.frame == 1 and not cga_controller._visuals._banana.visible):
		_fail_check()
		return
	cga_controller._check_sun_sample(cga_controller._visuals._sun.position + Vector2(30.0, 0.0))
	if not (cga_controller._visuals._sun.frame == 1 and cga_controller._visuals._banana.visible):
		_fail_check()
		return
	# The original reaction lasts for the whole shot, even after leaving the sun.
	cga_controller._visuals._banana.position = Vector2(160.0, -1000.0)
	cga_controller._projectile_velocity = Vector2.ZERO
	cga_controller._projectile_elapsed = 15.9
	for step: int in range(20):
		cga_controller._advance_projectile(0.1)
		if not (cga_controller.phase == GameController.Phase.PROJECTILE):
			_fail_check()
			return
		if not (cga_controller._visuals._sun.frame == 1):
			_fail_check()
			return
	if not (cga_controller._projectile_elapsed > 16.0):
		_fail_check()
		return
	cga_controller._visuals._banana.position = Vector2(-13.0, -1000.0)
	cga_controller._advance_projectile(0.01)
	if not (cga_controller.phase == GameController.Phase.TURN_PAUSE):
		_fail_check()
		return
	if not (cga_controller._visuals._sun.frame == 0 and not cga_controller._visuals._banana.visible):
		_fail_check()
		return
	cga_controller.start_match()
	cga_controller._fire_shot()
	cga_controller._check_sun_sample(cga_sun_sample)
	if not (cga_controller._visuals._sun.frame == 1):
		_fail_check()
		return
	if not (_detect_and_resolve_gorilla(cga_controller, cga_controller.gorilla_positions[1])):
		_fail_check()
		return
	if not (cga_controller._visuals._sun.frame == 0 and cga_controller.phase == GameController.Phase.VICTORY_DANCE):
		_fail_check()
		return
	cga_controller.start_match()
	cga_controller._fire_shot()
	if not (cga_controller._visuals._banana.frame == 0):
		_fail_check()
		return
	cga_controller._advance_projectile(0.11)
	if not (cga_controller._visuals._banana.frame == 1 and is_zero_approx(cga_controller._visuals._banana.rotation)):
		_fail_check()
		return
	var cga_flight_steps: int = 0
	while cga_controller.phase == GameController.Phase.PROJECTILE and cga_flight_steps < 1200:
		cga_controller._advance_projectile(1.0 / 60.0)
		cga_flight_steps += 1
	if not (cga_flight_steps < 1200):
		_fail_check()
		return
	if not (cga_controller.active_player_index == 1):
		_fail_check()
		return
	var cga_visuals: GameVisuals = cga_controller._visuals
	cga_prototype.free()
	if not (not is_instance_valid(cga_visuals)):
		_fail_check()
		return
