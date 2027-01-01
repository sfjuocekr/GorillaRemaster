extends Sprite2D

## Building impact that plays four frames from a sprite atlas.

const FRAMES := 4

var _elapsed := 0.0


func start(center: Vector2) -> void:
	_elapsed = 0.0
	position = center.round()
	$AnimationPlayer.play("burst")
	$AnimationPlayer.pause()
	$AnimationPlayer.seek(0.0, true)
	show()


func advance(delta: float, step_duration: float) -> void:
	_elapsed += delta
	var step := floori(_elapsed / step_duration)
	if step >= FRAMES:
		hide()
	else:
		$AnimationPlayer.seek(float(step) / FRAMES, true)


func reset() -> void:
	_elapsed = 0.0
	hide()
