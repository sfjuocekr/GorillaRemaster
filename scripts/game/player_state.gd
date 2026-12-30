class_name PlayerState
extends Resource

const Defaults = preload("res://scripts/game/config/game_defaults.gd")

## Independent hot-seat settings and score for one player.
@export var player_name: String = "Player"
@export var angle_degrees: float = Defaults.AIM_DEFAULT
@export var velocity: float = Defaults.VELOCITY_DEFAULT
@export_range(0, 999) var score: int = 0


func reset_score() -> void:
	score = 0
