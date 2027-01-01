class_name GameVisuals
extends Node2D

## Runtime actors and effects of one match. Each mode's visuals scene supplies the
## gorillas and the building impact, and styles the shared banana, burst and wind arrow.

const Bandana := preload("res://core/actors/bandana/bandana.gd")
const GorillaActor = preload("res://core/actors/gorilla/gorilla_actor.gd")
const BananaProjectile = preload("res://core/actors/banana/banana_projectile.gd")
const HitBurst = preload("res://core/actors/effects/gorilla_hit_burst.gd")

## Shown where a banana hits a building. Needs start(), advance() and reset().
@export var impact: CanvasItem

var impact_step_duration: float = 0.05
var banana_frame_duration: float = 0.1
var idle_frame_duration: float = 0.5
## Gameplay values of the match, handed to the gorillas by configure().
var timing := GameplayDefaults.new()
## One per gorilla that wears a bandana, in player order.
var bandanas: Array[Bandana] = []
var world_root: Node2D
var _gorilla_sprites: Array[GorillaActor] = []
var _burst_frame: int = 0
var _sun: DayNight
@onready var wind_indicator: WindIndicator = $WindIndicator
@onready var _banana: BananaProjectile = $BananaProjectile
@onready var _hit_burst: HitBurst = $GorillaHitBurst


func configure(parent: Node2D, screen_size: Vector2, sun_center_x: float) -> void:
	world_root = parent
	_sun = world_root.get_node("DayNight") as DayNight
	_sun.configure(sun_center_x)
	_gorilla_sprites = [$Player1Gorilla, $Player2Gorilla]
	bandanas.clear()
	for index in _gorilla_sprites.size():
		var gorilla := _gorilla_sprites[index]
		gorilla.timing = timing
		gorilla.configure(index)
		if gorilla.bandana:
			bandanas.append(gorilla.bandana)
	_banana.configure()
	_hit_burst.get_node("AnimationPlayer").play("burst")
	_hit_burst.get_node("AnimationPlayer").pause()
	wind_indicator.configure(screen_size)


func gorilla_frame_size() -> Vector2:
	return _gorilla_sprites[0].frame_size()


func gorilla_collision_bounds(index: int) -> Rect2:
	return _gorilla_sprites[index].collision_bounds()


func place_gorillas(positions: Array[Vector2]) -> void:
	for index in _gorilla_sprites.size():
		_gorilla_sprites[index].place(positions[index])


func start_projectile(player_index: int, angle: float = 0.0, speed: float = 0.0) -> void:
	_gorilla_sprites[1 - player_index].set_pose(0)
	var origin := _gorilla_sprites[player_index].throw_origin()
	_banana.launch(origin, angle, speed, 1.0 if player_index == 0 else -1.0)


func set_projectile_visible(show_projectile: bool) -> void:
	_banana.visible = show_projectile


func set_sun_reacting(reacting: bool) -> void:
	_sun.set_reacting(reacting)


func set_sun_night(night: bool) -> void:
	_sun.set_night(night)


func hide_gorilla(index: int) -> void:
	_gorilla_sprites[index].hide()


func advance_idle(delta: float) -> void:
	for gorilla in _gorilla_sprites:
		gorilla.advance_idle(delta, idle_frame_duration)


func hit_burst_radius() -> float:
	return _hit_burst.radius


func start_hit_burst(center: Vector2) -> void:
	_reset_impact()
	_hit_burst.position = center
	_burst_frame = 0
	_hit_burst.show()
	_hit_burst.get_node("AnimationPlayer").seek(float(_burst_frame) / 10.0, true)


func update_hit_burst(progress: float) -> void:
	var next_frame := floori(progress * 10.0)
	if next_frame >= 10:
		_hit_burst.hide()
	elif next_frame != _burst_frame:
		_burst_frame = next_frame
		_hit_burst.get_node("AnimationPlayer").seek(float(_burst_frame) / 10.0, true)


func _start_impact(center: Vector2) -> void:
	impact.start(center)


func _advance_impact(delta: float) -> void:
	if impact.visible:
		impact.advance(delta, impact_step_duration)


func _reset_impact() -> void:
	_hit_burst.hide()
	impact.reset()


func _point_is_sun_color(point: Vector2) -> bool:
	return is_instance_valid(_sun) and _sun.contains_color(world_root.to_global(point))


func set_gorilla_pose(index: int, pose: int) -> void:
	_gorilla_sprites[index].set_pose(pose)


func show_victory(index: int, step: int) -> void:
	_gorilla_sprites[index].show_victory(step)
