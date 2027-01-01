extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var scene: Node = load("res://modes/16bit/glassgarden/prototype_glassgarden.tscn").instantiate()
	root.add_child(scene)
	var game: GameController = scene.get_node("GameController")
	game.start_match(18)
	var match_view = game.environment
	var starting_score := game.player_one.score
	var start: Vector2 = match_view.bell - Vector2(20, 0)
	var finish: Vector2 = match_view.bell + Vector2(20, 0)
	game._fire_shot()
	var velocity := game._projectile_velocity
	assert(not velocity.is_zero_approx())
	assert(match_view.hud.last[game.active_player_index] != "")
	match_view.check_bell(start, finish)
	assert(match_view.bell_hit and match_view.scenery.reaction > 0)
	match_view.chime_time = 0.3
	match_view.scenery.reaction = 0.0
	match_view.check_bell(start, finish)
	assert(is_equal_approx(match_view.chime_time, 0.3) and is_zero_approx(match_view.scenery.reaction))
	assert(game.player_one.score == starting_score and game._projectile_velocity == velocity)
	var event := InputEventAction.new()
	event.action = "season"
	event.pressed = true
	var season: int = match_view.season
	assert(not match_view.handle(event) and match_view.season == season)
	game.start_match(18, true)
	assert(not match_view.bell_hit and match_view.chime_time >= 0.6)
	assert(match_view.trail.is_empty() and match_view.hud.last == ["", ""])
	game._fire_shot()
	match_view.check_bell(start, finish)
	assert(match_view.bell_hit and match_view.scenery.reaction > 0)
	scene.free()
	print("Match component bell, replay, history and aiming checks passed")
	quit()
