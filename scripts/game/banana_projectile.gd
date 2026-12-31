extends Sprite2D

@export var appearance: Resource = preload("res://resources/appearance/banana_appearance.tres")

var spin_frame: int = 0:
	set(value):
		spin_frame = value
		frame = _first_frame + value

@onready var _animation: AnimationPlayer = $AnimationPlayer

var velocity := Vector2.ZERO
var elapsed := 0.0
var _spin_elapsed := 0.0
var _spin_rate := 1.0
var _first_frame := 0


func configure(sheet: Texture2D, cga: bool, night: bool, atlas: bool) -> void:
	texture = sheet
	region_enabled = atlas
	if atlas:
		region_rect = Rect2(120, 0, 8, 8)
	else:
		hframes = 4
		vframes = 2 if cga else 1
	_first_frame = 4 if cga and night else 0
	frame = _first_frame
	_animation.play("atlas_spin" if atlas else "sheet_spin")
	_animation.pause()
	_animation.seek(0.0, true)


func launch(origin: Vector2, angle_degrees: float, speed: float, direction: float, gravity_scale: float) -> void:
	var angle := deg_to_rad(angle_degrees)
	velocity = Vector2(direction * cos(angle), -sin(angle) * gravity_scale) * speed
	elapsed = 0.0
	_spin_elapsed = 0.0
	_spin_rate = clampf(speed / appearance.reference_speed, appearance.minimum_rate, appearance.maximum_rate) if region_enabled else 1.0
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
