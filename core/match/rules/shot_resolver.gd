extends Node

# Collision sampling is kept separate from flight integration and match effects.

## Result of sampling one projectile segment: the gorilla hit, or the building impact point.
class ProjectileCollision:
	## Index of the gorilla hit by the segment, or -1 when none was hit.
	var gorilla_index: int = -1
	## Impact point on a building, or null when the segment hit no building.
	var building_impact: Variant = null

var owner_was_cleared := false
var _sun_hit_this_shot := false
var _shot_in_sun := false
var _visuals: GameVisuals
var _buildings: BuildingSkylineGenerator


func configure(visuals: GameVisuals, buildings: BuildingSkylineGenerator) -> void:
	_visuals = visuals
	_buildings = buildings


func projectile_left_world(position: Vector2, world_size: Vector2) -> bool:
	return position.x < -12.0 or position.x > world_size.x + 12.0 or position.y > world_size.y + 12.0


## Samples the segment from previous to next_position and reports the first gorilla or building it touches.
func sample_segment(previous: Vector2, next_position: Vector2, _owner: int, gorilla_count: int) -> ProjectileCollision:
	var collision := ProjectileCollision.new()
	var sample_count: int = maxi(1, int(ceil(previous.distance_to(next_position) / 4.0)))
	var segment_start: Vector2 = previous
	for sample_index: int in range(1, sample_count + 1):
		var point: Vector2 = previous.lerp(next_position, float(sample_index) / float(sample_count))
		check_sun_sample(point)
		collision.gorilla_index = gorilla_at_sample(point, _owner, gorilla_count)
		if collision.gorilla_index >= 0:
			return collision
		var impact: Variant = _buildings.first_solid_on_segment(segment_start, point)
		if impact != null:
			collision.building_impact = impact
			return collision
		segment_start = point
	return collision


func gorilla_at_sample(point: Vector2, _owner: int, gorilla_count: int) -> int:
	for index: int in range(gorilla_count):
		var bounds: Rect2 = _visuals.gorilla_collision_bounds(index)
		if index == _owner and not owner_was_cleared:
			if not bounds.has_point(point):
				owner_was_cleared = true
			continue
		if bounds.has_point(point):
			return index
	return -1


func check_sun_sample(point: Vector2) -> void:
	if _visuals._point_is_sun_color(point):
		if not _sun_hit_this_shot:
			_visuals.set_sun_reacting(true)
			_sun_hit_this_shot = true
		_shot_in_sun = true
		_visuals.set_projectile_visible(false)
	elif _shot_in_sun:
		_shot_in_sun = false
		_visuals.set_projectile_visible(true)


func reset_sun() -> void:
	_sun_hit_this_shot = false
	_shot_in_sun = false
	if is_instance_valid(_visuals._sun):
		_visuals.set_sun_reacting(false)
