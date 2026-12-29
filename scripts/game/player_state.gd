class_name PlayerState
extends Resource

## Independent hot-seat settings and score for one player.
@export var player_name: String = "Player"
@export_range(5.0, 85.0, 1.0) var angle_degrees: float = 45.0
@export_range(10.0, 120.0, 1.0) var velocity: float = 60.0
@export_range(0, 999) var score: int = 0


func reset_score() -> void:
	score = 0
