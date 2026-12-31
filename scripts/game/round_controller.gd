extends RefCounted

signal victory_pose_started(winner_index: int, step: int)

var game: GameController


func advance(delta: float) -> void:
	if game.phase == GameController.Phase.VICTORY_DANCE:
		_advance_victory_dance(delta)
	elif game.phase == GameController.Phase.IMPACT_PAUSE:
		_advance_impact_pause(delta)
	elif game.phase == GameController.Phase.TURN_PAUSE or game.phase == GameController.Phase.ROUND_PAUSE:
		game._phase_timer -= delta
		if game._phase_timer <= 0.0:
			if game.phase == GameController.Phase.ROUND_PAUSE:
				if game.round_number >= game.round_count:
					game.phase = GameController.Phase.MATCH_OVER
				else:
					game.round_number += 1
					game._begin_round()
			else:
				game.phase = GameController.Phase.AIMING
			game._update_hud()


func score_hit(index: int) -> int:
	var winner: int = 1 - index if index == game._projectile_owner else game._projectile_owner
	game._player(winner).score += 1
	game.last_round_loser = index
	return winner


func start_match(seed_override: int = -1, same_roofs: bool = false) -> void:
	if game.phase == GameController.Phase.MATCH_OVER:
		game.first_player = match_loser()
	game.replay_available = not same_roofs
	game.confirmation = GameController.Confirmation.NONE
	var next_seed: int = seed_override
	if next_seed < 0:
		next_seed = game._match_rng.randi_range(0, 2147483646)
		while next_seed == game.match_seed:
			next_seed = game._match_rng.randi_range(0, 2147483646)
	game.match_seed = next_seed
	if game._is_8bit:
		game._starting_phase = game._theme_rng.randi_range(0, game.audio_config.phase_playlists.size() - 1)
	if is_instance_valid(game._audio):
		game._audio.stop_all()
	game._victory_winner = -1
	game._impact_resolution = GameController.ImpactResolution.NONE
	game._impact_elapsed = 0.0
	if is_instance_valid(game._camera):
		game._camera.offset = Vector2.ZERO
	if game.player_one == null:
		game.player_one = PlayerState.new()
	if game.player_two == null:
		game.player_two = PlayerState.new()
	game.player_one.reset_score()
	game.player_two.reset_score()
	game.round_number = 1
	game.active_player_index = game.first_player
	game._begin_round()


func match_loser() -> int:
	if game.player_one.score == game.player_two.score:
		return game.last_round_loser
	return 0 if game.player_one.score < game.player_two.score else 1


func _begin_impact_pause(center: Vector2, resolution: GameController.ImpactResolution, winner: int = -1) -> void:
	if game.environment:
		game.environment.impact(center)
	game._impact_resolution = resolution
	if winner >= 0:
		game._victory_winner = winner
	game._impact_camera_x = center.x
	game._impact_elapsed = 0.0
	game._phase_timer = game.impact_hold
	game.phase = GameController.Phase.IMPACT_PAUSE
	game._camera.stop_tracking()
	game._impact_camera_y = center.y - game._camera.subject_headroom if game.sixteen_bit else game._screen_size.y * 0.5
	game._set_camera_target(center.x, game._impact_camera_y)
	game._apply_impact_camera_shake()


func _advance_impact_pause(delta: float) -> void:
	game._phase_timer -= delta
	game._impact_elapsed += delta
	if game._impact_resolution == GameController.ImpactResolution.GORILLA_HIT:
		game._visuals.update_hit_burst(1.0 - game._phase_timer / game.impact_hold)
	game._apply_impact_camera_shake()
	if game._phase_timer > 0.0:
		return
	var resolution: GameController.ImpactResolution = game._impact_resolution
	game._impact_resolution = GameController.ImpactResolution.NONE
	game._camera.offset = Vector2.ZERO
	game._set_camera_target(game._impact_camera_x, game._impact_camera_y)
	if resolution == GameController.ImpactResolution.MISS:
		_resolve_miss()
	elif resolution == GameController.ImpactResolution.GORILLA_HIT:
		_handoff_turn(game.last_round_loser)
		_start_victory_dance(game._victory_winner)
		game._update_hud()


func _start_victory_dance(winner: int) -> void:
	game.phase = GameController.Phase.VICTORY_DANCE
	game._victory_winner = winner
	game._victory_step = 0
	game._phase_timer = game.victory_pose_duration
	_show_victory_pose()


func _show_victory_pose() -> void:
	game._visuals._gorilla_sprites[game._victory_winner].show_victory(game._victory_step)
	if game.environment:
		if game._victory_step == 0:
			game.environment.cue("victory")
	else:
		game._audio.play_cue(1138 if game._victory_step % 2 == 0 else 1141)
	victory_pose_started.emit(game._victory_winner, game._victory_step)


func _advance_victory_dance(delta: float) -> void:
	game._phase_timer -= delta
	while game._phase_timer <= 0.0 and game.phase == GameController.Phase.VICTORY_DANCE:
		game._victory_step += 1
		if game._victory_step >= game.victory_pose_count:
			game.phase = GameController.Phase.ROUND_PAUSE
			game._phase_timer += game.round_pause
			game._update_hud()
		else:
			game._phase_timer += game.victory_pose_duration
			_show_victory_pose()


func _resolve_miss() -> void:
	game._reset_sun_after_shot()
	game._visuals.set_projectile_visible(false)
	_handoff_turn()
	game.phase = GameController.Phase.TURN_PAUSE
	game._phase_timer = game.turn_pause
	game._update_hud()


func _handoff_turn(next_player: int = -1) -> void:
	game._visuals._set_gorilla_frame(game._projectile_owner, 0)
	game.active_player_index = next_player if next_player >= 0 else 1 - game._projectile_owner
	game._focus_active_player()


