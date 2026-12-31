extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	assert(load(ProjectSettings.get_setting("application/run/main_scene")) == load("res://scenes/prototype/prototype_gorilla_game.tscn"))
	for mode in ["CGA", "CGA_RGB"]:
		_check_mode(mode)
	print("Both CGA prototype checks passed")
	quit()


func _check_mode(mode: String) -> void:
	var prototype: Node = (load("res://scenes/prototype/modes/prototype_%s.tscn" % mode) as PackedScene).instantiate()
	root.add_child(prototype)
	var viewport: SubViewport = prototype.get_node("GameViewportContainer/GameViewport")
	var world: BuildingSkylineGenerator = viewport.get_node("GameWorld")
	var controller: GameController = prototype.get_node("GameController")
	_check_scene_wiring(prototype, viewport, world, controller)
	controller.start_match(12345)
	var buildings: Array[Rect2i] = world.generated_buildings.duplicate()
	var wind: int = controller.wind
	var positions: Array[Vector2] = controller.gorilla_positions.duplicate()
	_check_match_setup(world, controller, buildings, wind, positions)
	_check_projectile(controller)
	var center: Vector2 = _check_crater(world, controller)
	_check_scoring(controller)
	_check_reset(world, controller, buildings, center)
	prototype.free()



func _check_scene_wiring(prototype: Node, viewport: SubViewport, world: BuildingSkylineGenerator, controller: GameController) -> void:
	assert(viewport.size == Vector2i(320, 200))
	assert(controller.get_parent() == prototype and controller.world_root == world)
	assert(controller.get_node("InterfaceController") is InterfaceController)
	assert(not prototype.get_node("GameViewportContainer").is_ancestor_of(controller))
	assert(controller.building_generator == world and world.source_mode == 0)
	assert(world.get_parent() == viewport)
	assert(prototype.find_children("*", "Camera2D", true, false).size() == 1)
	for layer: TileMapLayer in [world.building_fills, world.outlines, world.windows]:
		assert(layer.tile_set.tile_size == Vector2i(4, 5))
		assert(world.is_ancestor_of(layer))
		assert(not layer.get_children().is_empty())
		for child: Node in layer.get_children():
			assert(child is TileMapLayer and child.get_parent() == layer)
	assert(world.building_fills.tile_set.resource_path == "res://assets/gorilla-bas-extract/tilemaps/skyline-cga.tres")
	assert(controller._visuals.get_parent() == world)
	assert((controller._visuals._gorilla_sprites[0].tile_set.get_source(0) as TileSetAtlasSource).texture == load("res://assets/gorilla-bas-extract/textures/gorilla-cga-sheet.png"))
	assert(controller._visuals._banana.texture == load("res://assets/gorilla-bas-extract/textures/banana-cga-sheet.png"))
	assert((controller._visuals._sun.tile_set.get_source(0) as TileSetAtlasSource).texture == load("res://assets/gorilla-bas-extract/textures/sun-cga-sheet.png"))
	assert(controller._screen_size == Vector2(320, 200))


func _check_match_setup(world: BuildingSkylineGenerator, controller: GameController, buildings: Array[Rect2i], wind: int, positions: Array[Vector2]) -> void:
	controller.start_match(controller.match_seed)
	assert(world.generated_buildings == buildings and controller.wind == wind)
	assert(controller.gorilla_positions == positions and world.wind == wind)
	assert(controller.player_one != controller.player_two)
	var angle: float = controller.player_two.angle_degrees
	var velocity: float = controller.player_two.velocity
	controller.player_one.angle_degrees += 5.0
	controller.player_one.velocity += 4.0
	assert(controller.player_two.angle_degrees == angle and controller.player_two.velocity == velocity)


func _check_projectile(controller: GameController) -> void:
	controller._fire_shot()
	var launch: Vector2 = controller._visuals._banana.position
	controller._advance_projectile(0.1)
	assert(controller.phase == GameController.Phase.PROJECTILE and controller._visuals._banana.position != launch)
	var steps: int = 0
	while controller.phase == GameController.Phase.PROJECTILE and steps < 1200:
		controller._advance_projectile(1.0 / 60.0)
		steps += 1
	if controller.phase == GameController.Phase.IMPACT_PAUSE:
		controller._advance_impact_pause(controller.impact_hold)
	assert(steps < 1200 and controller.active_player_index == 1)
	controller._process(0.5)
	assert(controller.phase == GameController.Phase.AIMING)


func _check_crater(world: BuildingSkylineGenerator, controller: GameController) -> Vector2:
	var building: Rect2i = world.generated_buildings[0]
	var center: Vector2 = Vector2(building.position) + Vector2(building.size) * 0.5
	assert(world.contains_solid_at(center))
	controller._clear_crater(center)
	assert(not world.contains_solid_at(center))
	return center


func _check_scoring(controller: GameController) -> void:
	controller._fire_shot()
	controller._resolve_gorilla_hit(0)
	assert(controller.phase == GameController.Phase.IMPACT_PAUSE and controller._visuals._hit_burst.visible)
	controller._process(0.5)
	assert(controller.player_two.score == 1 and controller.active_player_index == 0)
	assert(controller.phase == GameController.Phase.VICTORY_DANCE)
	_advance_victory_animation(controller)
	assert(controller.round_number == 2 and controller.phase == GameController.Phase.AIMING)
	controller.round_count = 2
	controller._fire_shot()
	controller._resolve_gorilla_hit(1)
	controller._process(0.5)
	_advance_victory_animation(controller)
	assert(controller.phase == GameController.Phase.MATCH_OVER)


func _advance_victory_animation(controller: GameController) -> void:
	controller._process(1.61)
	controller._process(1.5)


func _check_reset(world: BuildingSkylineGenerator, controller: GameController, buildings: Array[Rect2i], center: Vector2) -> void:
	controller.start_match(controller.match_seed)
	assert(controller.round_number == 1 and controller.active_player_index == 1)
	assert(controller.player_one.score == 0 and controller.player_two.score == 0)
	assert(world.generated_buildings == buildings and world.contains_solid_at(center))
