class_name RoundController
extends RefCounted

## Rules of a match after a shot has landed: impact pause, scoring, whose turn it is,
## victory dance, next round and rematch. Owns the state of those steps.
##
## GameController calls start_match(), advance(), score_hit(), begin_impact_pause() and
## resolve_miss(). Work outside these rules is announced through the signals below,
## which GameController answers before the next line here runs.

## A seed is chosen and the scores are about to be reset.
signal match_started
## The match seed, round number and starting player are set; build the city.
signal round_started
## The banana is gone without hitting anyone.
signal shot_ended
## GameController.active_player_index has changed.
signal turn_changed
## The camera moved outside the flight of a banana.
signal camera_moved
## Something the HUD or a snapshot shows has changed.
signal state_changed
signal victory_pose_started(winner_index: int, step: int)

const GameplayCamera = preload("res://core/camera/gameplay_camera.gd")

enum ImpactResolution { NONE, MISS, GORILLA_HIT }

## Seconds left in the current pause or victory pose.
var phase_timer: float = 0.0
## Player who threw the banana in flight, or the last one.
var shooter: int = 0
## Gorilla hit in the last finished round.
var last_round_loser: int = 0
## Player who opens the match.
var first_player: int = 0
## Winner of the current round, or -1 before the first hit of a match.
var victory_winner: int = -1
var victory_step: int = 0
## What follows when the impact pause ends.
var impact_resolution := ImpactResolution.NONE
## Point the camera holds during and after an impact.
var impact_focus := Vector2.ZERO
var impact_elapsed: float = 0.0
## Picks seeds for matches that were not given one.
var match_rng := RandomNumberGenerator.new()

var _game: GameController
var _visuals: GameVisuals
var _camera: GameplayCamera


func setup(game: GameController, visuals: GameVisuals, camera: GameplayCamera) -> void:
	_game = game
	_visuals = visuals
	_camera = camera
	match_rng.randomize()


## Starts a match. A negative seed picks a new one; same_roofs marks the one allowed replay.
func start_match(seed_override: int = -1, same_roofs: bool = false) -> void:
	if _game.phase == GameController.Phase.MATCH_OVER:
		first_player = match_loser()
	_game.replay_available = not same_roofs
	_game.confirmation = GameController.Confirmation.NONE
	var next_seed: int = seed_override
	if next_seed < 0:
		next_seed = match_rng.randi_range(0, 2147483646)
		while next_seed == _game.match_seed:
			next_seed = match_rng.randi_range(0, 2147483646)
	_game.match_seed = next_seed
	match_started.emit()
	victory_winner = -1
	impact_resolution = ImpactResolution.NONE
	impact_elapsed = 0.0
	_camera.offset = Vector2.ZERO
	_game.player_one.reset_score()
	_game.player_two.reset_score()
	_game.round_number = 1
	_game.active_player_index = first_player
	round_started.emit()


## Runs the pauses and the victory dance. Does nothing while aiming or in flight.
func advance(delta: float) -> void:
	match _game.phase:
		GameController.Phase.VICTORY_DANCE:
			_advance_victory_dance(delta)
		GameController.Phase.IMPACT_PAUSE:
			_advance_impact_pause(delta)
		GameController.Phase.TURN_PAUSE, GameController.Phase.ROUND_PAUSE:
			_advance_pause(delta)


## The player with the lowest score, or the last one hit when the match is a draw.
func match_loser() -> int:
	if _game.player_one.score == _game.player_two.score:
		return last_round_loser
	return 0 if _game.player_one.score < _game.player_two.score else 1


## Scores a hit on a gorilla and returns the winner. Hitting yourself scores for the other.
func score_hit(index: int) -> int:
	var winner: int = 1 - index if index == shooter else shooter
	(_game.player_one if winner == 0 else _game.player_two).score += 1
	last_round_loser = index
	return winner


func begin_impact_pause(center: Vector2, resolution: ImpactResolution, winner: int = -1) -> void:
	_game.environment.impact(center)
	impact_resolution = resolution
	if winner >= 0:
		victory_winner = winner
	impact_elapsed = 0.0
	phase_timer = _game.impact_values().hold
	_game.phase = GameController.Phase.IMPACT_PAUSE
	_camera.stop_tracking()
	impact_focus = Vector2(center.x, center.y - _camera.subject_headroom)
	_aim_camera(impact_focus)
	shake_camera()


## Applies the shake that belongs to the elapsed impact time.
func shake_camera() -> void:
	_camera.apply_impact_shake(impact_elapsed, phase_timer / _game.impact_values().hold, _game.environment.shakes_camera())
	camera_moved.emit()


## Ends a shot that hit nobody and gives the turn to the other player.
func resolve_miss() -> void:
	shot_ended.emit()
	hand_off_turn()
	_game.phase = GameController.Phase.TURN_PAUSE
	phase_timer = _game.gameplay_values().turn_pause
	state_changed.emit()


## Gives the turn to next_player, or to the opponent of the shooter.
func hand_off_turn(next_player: int = -1) -> void:
	_visuals.set_gorilla_pose(shooter, 0)
	_game.active_player_index = next_player if next_player >= 0 else 1 - shooter
	turn_changed.emit()


func start_victory_dance(winner: int) -> void:
	_game.phase = GameController.Phase.VICTORY_DANCE
	victory_winner = winner
	victory_step = 0
	phase_timer = _game.gameplay_values().victory_pose_duration
	_show_victory_pose()


func _advance_pause(delta: float) -> void:
	phase_timer -= delta
	if phase_timer > 0.0:
		return
	if _game.phase == GameController.Phase.TURN_PAUSE:
		_game.phase = GameController.Phase.AIMING
	elif _game.round_number >= _game.gameplay_values().round_count:
		_game.phase = GameController.Phase.MATCH_OVER
	else:
		_game.round_number += 1
		round_started.emit()
	state_changed.emit()


func _advance_impact_pause(delta: float) -> void:
	phase_timer -= delta
	impact_elapsed += delta
	if impact_resolution == ImpactResolution.GORILLA_HIT:
		_visuals.update_hit_burst(1.0 - phase_timer / _game.impact_values().hold)
	shake_camera()
	if phase_timer > 0.0:
		return
	var resolution := impact_resolution
	impact_resolution = ImpactResolution.NONE
	_camera.offset = Vector2.ZERO
	_aim_camera(impact_focus)
	if resolution == ImpactResolution.MISS:
		resolve_miss()
	elif resolution == ImpactResolution.GORILLA_HIT:
		hand_off_turn(last_round_loser)
		start_victory_dance(victory_winner)
		state_changed.emit()


func _advance_victory_dance(delta: float) -> void:
	phase_timer -= delta
	while phase_timer <= 0.0 and _game.phase == GameController.Phase.VICTORY_DANCE:
		victory_step += 1
		var settings := _game.gameplay_values()
		if victory_step >= settings.victory_pose_count:
			_game.phase = GameController.Phase.ROUND_PAUSE
			phase_timer += settings.round_pause
			state_changed.emit()
		else:
			phase_timer += settings.victory_pose_duration
			_show_victory_pose()


func _show_victory_pose() -> void:
	_visuals.show_victory(victory_winner, victory_step)
	_game.environment.victory_pose(victory_step)
	victory_pose_started.emit(victory_winner, victory_step)


func _aim_camera(point: Vector2) -> void:
	_camera.aim(point.x, point.y)
	camera_moved.emit()
