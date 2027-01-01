extends ColorRect

## BASIC's explosion: circles drawn outward, then erased again in the sky color.

@export var radius: float = 7.0
## Radius step between two circles.
@export var increment: float = 0.5
## Height of a circle relative to its width.
@export var aspect: float = 35.0 / 48.0
@export var explosion_color: Color = Color("ff0055")
@export var sky_color: Color = Color("0000aa")

var steps: int = 0
var _elapsed := 0.0


func _ready() -> void:
	size = Vector2.ONE * (radius * 2.0 + 1.0)
	material.set_shader_parameter("radius", radius)
	material.set_shader_parameter("increment", increment)
	material.set_shader_parameter("aspect", aspect)
	material.set_shader_parameter("explosion_color", explosion_color)
	material.set_shader_parameter("background_color", sky_color)


func start(center: Vector2) -> void:
	steps = floori(radius / increment) + 1
	_elapsed = 0.0
	position = center.floor() - Vector2.ONE * radius
	material.set_shader_parameter("erased_steps", 0)
	show()


func advance(delta: float, step_duration: float) -> void:
	_elapsed += delta
	var erased := floori(_elapsed / step_duration)
	if erased > steps:
		reset()
	else:
		material.set_shader_parameter("erased_steps", erased)


func reset() -> void:
	hide()
	material.set_shader_parameter("erased_steps", 0)
	_elapsed = 0.0
	steps = 0
