extends SceneTree

const SCENE := preload("res://scenes/prototype/prototype_16bit.tscn")
const BASE := preload("res://scenes/prototype/prototype_8bit.tscn")


func _initialize() -> void:
	call_deferred("_run")


func press(game: GameController, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	game._unhandled_input(event)


func _run() -> void:
	var scene := SCENE.instantiate()
	root.add_child(scene)
	var game: GameController = scene.get_node("GameController")
	var district := game.district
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
		for target in [game,base]:
			target._fire_shot()
		for step in 15:
			game._advance_projectile(1.0/60)
			base._advance_projectile(1.0/60)
			assert(game._visuals._banana.position == base._visuals._banana.position)
	original.free()
	game.start_match(18)
	var city := game.building_generator
	var roofs := city.generated_buildings.duplicate()
	var point := Vector2(roofs[2].get_center())
	city.clear_radius(point,10.5)
	for i in 4:
		assert(district.season == i)
		assert(district.layers[0].texture.resource_path.ends_with("sky%d.png" % i))
		assert(game._visuals._sun_source == int(i == 3))
		assert(not city.contains_solid_at(point))
		assert(district.music.playing)
		press(game,KEY_S)
	assert(city.generated_buildings == roofs)
	press(game,KEY_H)
	assert(district.help.visible)
	press(game,KEY_M)
	press(game,KEY_N)
	press(game,KEY_F)
	press(game,KEY_P)
	assert(not district.sound and not district.particles and not district.motion and district.music.volume_db < -50)
	game._set_camera_target(800)
	district._process(.01)
	assert(district.layers[3].position.x == 373)
	press(game,KEY_P)
	district._process(.01)
	assert(district.layers[3].position.x == 149)
	press(game,KEY_SPACE)
	assert(not district.help.visible and district.last[0].contains("45"))
	press(game,KEY_S)
	assert(district.season == 0)
	game._visuals._banana.position = district.bell - Vector2(24,0)
	game._projectile_velocity = Vector2(96,0)
	game._step_projectile(.5)
	assert(district.bell_hit and game.player_one.score == 0)
	game.round_count = 1
	game._resolve_gorilla_hit(1)
	assert(game.player_one.score == 1 and district.burst_time == 0)
	game._process(game.impact_hold + .05)
	game._process(5)
	game._process(game.round_pause + .05)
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
	scene.free()
	print("Rivals mode, three seeds, four districts, controls and rematch passed")
	quit()
