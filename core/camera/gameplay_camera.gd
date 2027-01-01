extends Camera2D

const BLEND_RADIUS := 12.0
const VERTICAL_BLEND_DURATION := 0.1
const TOP_FRACTION := 0.18

## Shows as much of the world as the window fits at the current zoom, and scrolls
## vertically. Otherwise the camera frames one fixed screen and only scrolls sideways.
@export var zooms := false

@export_group("Framing")
@export_range(0.0, 256.0, 1.0, "or_greater") var subject_headroom: float = 32.0
@export_range(0.0, 1.0, 0.01) var top_fraction: float = TOP_FRACTION
@export_group("Flight Blend")
@export_range(0.0, 256.0, 1.0, "or_greater") var blend_radius: float = BLEND_RADIUS
@export_range(0.0, 2.0, 0.01, "or_greater") var vertical_blend_duration: float = VERTICAL_BLEND_DURATION
@export_group("Impact Shake")
@export_range(0.0, 32.0, 0.1, "or_greater") var impact_shake_amplitude: float = 2.0
@export_range(0.0, 60.0, 0.1, "or_greater") var impact_shake_frequency: float = 12.0
@export var impact_shake_x_enabled: bool = true
@export var impact_shake_y_enabled: bool = false

var target := Vector2.ZERO
var _screen: Vector2
var _world: Vector2
var _tracking := false
var _launch: Vector2
var _launch_target_y: float
var _follow_elapsed: float
var _blending := false


func configure(screen: Vector2, world: Vector2) -> void:
	_screen = screen
	_world = world
	limit_right = int(world.x)
	limit_bottom = int(world.y)


func apply_zoom(factor: float) -> void:
	zoom = Vector2.ONE * factor
	var margin := maxf(0.0, half_view().y - _world.y * 0.5)
	limit_top = floori(-margin)
	limit_bottom = ceili(_world.y + margin)
	aim(target.x, target.y)
	force_update_scroll()


func half_view() -> Vector2:
	if zooms:
		return Vector2(get_viewport().get_visible_rect().size) / zoom * 0.5
	return _screen * 0.5


func center_x(x: float) -> float:
	var half := half_view().x
	return clampf(x, half, maxf(half, _world.x - half))


func center_y(y: float) -> float:
	var half := half_view().y
	if half * 2.0 >= _world.y:
		return _world.y * 0.5
	var inset := 2.0 * half * top_fraction if _tracking else 0.0
	return clampf(y + half - inset, half, _world.y - half)


func aim(x: float, y: float = INF) -> void:
	target = Vector2(x, y if zooms and y != INF else _screen.y * 0.5)
	position = Vector2(center_x(x), center_y(target.y) if zooms else target.y)


func stop_tracking() -> void:
	_tracking = false
	_blending = false


func begin_flight() -> void:
	_launch = position
	_launch_target_y = target.y
	_follow_elapsed = 0.0
	_blending = true


func follow(point: Vector2, direction: float, elapsed: float, follow_x: bool, follow_y: bool) -> void:
	if point.y == INF:
		point.y = _launch.y
	if _blending and blend_radius > 0.0:
		var distance := direction * (point.x - _launch.x)
		if distance < blend_radius:
			var travel := maxf(0.0, distance + blend_radius)
			point.x = _launch.x + direction * travel * travel / (4.0 * blend_radius)
		else:
			_blending = false
	if not zooms:
		aim(point.x)
		return
	_tracking = follow_y
	var previous_y := position.y
	var delta := maxf(0.0, elapsed - _follow_elapsed)
	_follow_elapsed = elapsed
	aim(point.x if follow_x else _launch.x, point.y if follow_y else _launch_target_y)
	if follow_y and half_view().y * 2.0 < _world.y:
		if vertical_blend_duration > 0.0:
			position.y = lerpf(previous_y, position.y, 1.0 - exp(-delta / vertical_blend_duration))


func apply_impact_shake(elapsed: float, remaining_fraction: float, motion: bool) -> void:
	if not motion:
		offset = Vector2.ZERO
		return
	var shake := roundf(sin(elapsed * TAU * impact_shake_frequency) * impact_shake_amplitude * clampf(remaining_fraction, 0.0, 1.0))
	offset = Vector2(shake if impact_shake_x_enabled else 0.0, shake if impact_shake_y_enabled else 0.0)
