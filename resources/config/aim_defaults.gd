class_name AimDefaults
extends Resource

const Defaults = preload("res://scripts/game/config/game_defaults.gd")
@export var aim_min: float = Defaults.AIM_MIN
@export var aim_max: float = Defaults.AIM_MAX
@export var aim_default: float = Defaults.AIM_DEFAULT
@export var velocity_min: float = Defaults.VELOCITY_MIN
@export var velocity_max: float = Defaults.VELOCITY_MAX
@export var velocity_default: float = Defaults.VELOCITY_DEFAULT
@export var repeat_initial_delay: float = 0.5
@export var repeat_interval: float = 0.125
