class_name PlayerState
extends Resource

const AIM := preload("res://core/config/aim_defaults.gd")

## Independent hot-seat settings and score for one player.
@export var player_name: String = "Player"
@export var angle_degrees: float = AIM.new().aim_default
@export var velocity: float = AIM.new().velocity_default
@export_range(0, 999) var score: int = 0


func reset_score() -> void:
	score = 0
