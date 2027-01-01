extends RefCounted

signal shot_requested(player_index: int)
signal aim_changed

const ACTIONS := ["aim_left", "aim_right", "power_down", "power_up"]
var _held: Dictionary = {}


func release(event: InputEvent) -> void:
	if event is InputEventKey and not event.pressed:
		for action: String in ACTIONS:
			if event.is_action_released(action):
				_held.erase(action)


func clear() -> void:
	_held.clear()


func handle(event: InputEvent, game: GameController) -> bool:
	for action: String in ACTIONS:
		if event.is_action_pressed(action):
			if not _held.has(action):
				_held[action] = game.aim_values().repeat_initial_delay
				_adjust(action, game)
			return true
	if event.is_action_pressed("fire"):
		shot_requested.emit(game.active_player_index)
		return true
	return false


func advance(delta: float, game: GameController) -> void:
	for action: String in _held.keys():
		var remaining: float = _held[action] - delta
		while remaining <= 0.0:
			_adjust(action, game)
			remaining += game.aim_values().repeat_interval
		_held[action] = remaining


func _adjust(action: String, game: GameController) -> void:
	var state: PlayerState = game._player(game.active_player_index)
	var aim := game.aim_values()
	match action:
		"aim_left":
			state.angle_degrees = clampf(state.angle_degrees + (1.0 if game.active_player_index == 0 else -1.0), aim.aim_min, aim.aim_max)
		"aim_right":
			state.angle_degrees = clampf(state.angle_degrees + (-1.0 if game.active_player_index == 0 else 1.0), aim.aim_min, aim.aim_max)
		"power_down":
			state.velocity = clampf(state.velocity - 1.0, aim.velocity_min, aim.velocity_max)
		"power_up":
			state.velocity = clampf(state.velocity + 1.0, aim.velocity_min, aim.velocity_max)
	aim_changed.emit()
