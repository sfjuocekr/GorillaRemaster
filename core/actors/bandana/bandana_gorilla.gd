extends "res://core/actors/gorilla/gorilla_actor.gd"

## An animated gorilla that breathes while idle and wears a bandana.

const ATLAS_POSES := [0, 2, 3, 4]
const GAMEPLAY := preload("res://core/config/gameplay_defaults.gd")

var clip_column: int:
	set(value):
		_set_column(value)

var _idle_elapsed := 0.0
## Timing of the bandana animation, read from the gameplay resource.
var _timing: GameplayDefaults = GAMEPLAY.new()


func configure(player: int) -> void:
	bandana = $Bandana
	bandana.setup(player)
	super(player)


func place(center: Vector2) -> void:
	_idle_elapsed = 0.0
	super(center)


func throw_origin() -> Vector2:
	_sample_clip("throw", 0.0)
	return position + $ThrowOrigins.get_child(atlas_coords.x).position


func show_victory(step: int) -> void:
	_sample_clip("victory", float(step % 3) * _timing.bandana_pose_spacing + 0.001)


func set_pose(pose: int) -> void:
	_set_column(ATLAS_POSES[pose])


func advance_idle(delta: float, duration: float) -> void:
	_idle_elapsed = fposmod(_idle_elapsed + delta, duration * 2.0)
	if visible:
		_sample_clip("idle", float(floori(_idle_elapsed / duration)) * _timing.bandana_idle_half_cycle + 0.001)


func _set_column(column: int) -> void:
	super(column)
	bandana.set_pose(column)


func _sample_clip(clip: StringName, time: float) -> void:
	var animation: Animation = $AnimationPlayer.get_animation(clip)
	var key := animation.track_find_key(0, time, Animation.FIND_MODE_NEAREST)
	clip_column = animation.track_get_key_value(0, key)
