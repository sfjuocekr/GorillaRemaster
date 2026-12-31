class_name GameplayDefaults
extends Resource

const Defaults = preload("res://scripts/game/config/game_defaults.gd")
@export var round_count: int = Defaults.ROUND_COUNT
@export var gravity: float = Defaults.GRAVITY
@export var banana_speed: float = 1.0
@export var victory_pose_duration: float = 0.2
@export var victory_pose_count: int = 8
@export var turn_pause: float = 0.45
@export var round_pause: float = 1.35
@export var banana_frame_duration: float = 0.1
@export var idle_frame_duration: float = 0.5
@export var window_light_interval: float = 5.0
