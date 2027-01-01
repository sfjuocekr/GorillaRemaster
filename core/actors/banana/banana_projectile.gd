extends Sprite2D

## Spins either through sheet frames or by turning one atlas sprite.
@export_enum("sheet_spin", "atlas_spin") var spin_clip: String = "sheet_spin"
## Sheet frame where the spin starts.
@export var first_frame: int = 0
## Faster throws spin faster, within the limits of the appearance.
@export var spin_follows_speed := false
@export var appearance: Resource = preload("res://core/actors/banana/banana_appearance.tres")

var spin_frame: int = 0:
	set(value):
		spin_frame = value
		frame = first_frame + value

@onready var _animation: AnimationPlayer = $AnimationPlayer

var velocity := Vector2.ZERO
var elapsed := 0.0
var _spin_elapsed := 0.0
var _spin_rate := 1.0


func configure() -> void:
	frame = first_frame
	_animation.play(spin_clip)
	_animation.pause()
	_animation.seek(0.0, true)


func launch(origin: Vector2, angle_degrees: float, speed: float, direction: float) -> void:
	var angle := deg_to_rad(angle_degrees)
	velocity = Vector2(direction * cos(angle), -sin(angle)) * speed
	elapsed = 0.0
	_spin_elapsed = 0.0
	_spin_rate = clampf(speed / appearance.reference_speed, appearance.minimum_rate, appearance.maximum_rate) if spin_follows_speed else 1.0
	position = origin
	rotation = 0.0
	_animation.seek(0.0, true)
	show()


func advance_spin(delta: float, duration: float) -> void:
	_spin_elapsed += delta * _spin_rate
	animate_spin(_spin_elapsed, duration)


func animate_spin(time: float, duration: float) -> void:
	var step := int(time / duration) % 4
	_animation.seek(float(step), true)


# The match resolves swept collisions before committing this position.
func integrate(delta: float, acceleration: Vector2) -> Vector2:
	var candidate := position + velocity * delta + 0.5 * acceleration * delta * delta
	velocity += acceleration * delta
	elapsed += delta
	return candidate
