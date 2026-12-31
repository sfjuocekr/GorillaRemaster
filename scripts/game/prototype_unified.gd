extends Node

@export var world_profile: WorldProfile


func _enter_tree() -> void:
	if world_profile == null:
		push_error("Launch a configured prototype mode scene.")
		return
	world_profile.apply($GameController)
