extends Node

const GAMEPLAY := preload("res://core/config/gameplay_defaults.gd")

signal snapshot_changed(revision: int)

const SNAPSHOT_VERSION := 2

# JSON-safe canonical match state for save/transport adapters.
var pending_match_setup := false
var initial_seed := 1
var round_count: int = GAMEPLAY.new().round_count
var gravity: float = GAMEPLAY.new().gravity
var player_names: Array = ["Player 1", "Player 2"]
var revision: int = 0
var snapshot_data: Dictionary = {}


func configure_match(seed_value: int, rounds: int, gravity_value: float, names: Array) -> void:
	initial_seed = seed_value
	round_count = rounds
	gravity = gravity_value
	assert(names.size() == 2)
	player_names = [str(names[0]), str(names[1])]
	pending_match_setup = true


func capture(game: GameController) -> void:
	var projectile_position := Vector2.ZERO
	if is_instance_valid(game._visuals) and is_instance_valid(game._visuals._banana):
		projectile_position = game._visuals._banana.position
	snapshot_data = {
		"version": SNAPSHOT_VERSION,
		"match_seed": game.match_seed,
		"round_number": game.round_number,
		"round_count": game.gameplay_values().round_count,
		"phase": int(game.phase),
		"active_player_index": game.active_player_index,
		"wind": game.wind,
		"gravity": game.gameplay_values().gravity,
		"players": [
			_player_data(game.player_one),
			_player_data(game.player_two),
		],
		"projectile": {
			"owner": game._round.shooter,
			"position": [projectile_position.x, projectile_position.y],
			"velocity": [game._projectile_velocity.x, game._projectile_velocity.y],
			"elapsed": game._projectile_elapsed,
		},
		"victory": {"winner": game._round.victory_winner, "step": game._round.victory_step},
		"ambient_phase": game.environment.ambient_phase(),
	}
	revision += 1
	snapshot_changed.emit(revision)


func apply_snapshot(value: Dictionary) -> bool:
	if int(value.get("version", -1)) != SNAPSHOT_VERSION:
		return false
	if not value.has_all(["match_seed", "round_number", "round_count", "phase", "active_player_index", "wind", "gravity", "players", "projectile", "victory", "ambient_phase"]):
		return false
	if not value.players is Array or value.players.size() != 2 or not value.projectile is Dictionary or not value.victory is Dictionary:
		return false
	snapshot_data = value.duplicate(true)
	revision += 1
	snapshot_changed.emit(revision)
	return true


func _player_data(player: PlayerState) -> Dictionary:
	return {
		"name": player.player_name,
		"angle_degrees": player.angle_degrees,
		"velocity": player.velocity,
		"score": player.score,
	}
