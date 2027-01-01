extends ColorRect

signal pose_changed(pose_index: int)

@export_range(0.0, 10.0, 0.1) var initial_rest := 1.0
@export_range(0.0, 5.0, 0.1) var melody_rest := 0.3
@export_range(0.0, 5.0, 0.1) var dance_rest := 0.1

var pose_index := 0:
	set(value):
		pose_index = value
		pose_changed.emit(value)


func show_pose(index: int) -> void:
	$AnimationPlayer.play("poses")
	$AnimationPlayer.pause()
	$AnimationPlayer.seek(float(index % 2), true)
