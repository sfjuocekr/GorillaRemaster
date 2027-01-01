@tool
class_name GridSkyline
extends BuildingSkylineGenerator

## Wide buildings snapped to the tile grid of a scrolling world. Draws nothing itself:
## scenery can paint over the bounds, or a subclass can fill them with tiles.

# Lit state of each window on the source grid, for the building being built.
var _window_rolls: Array[bool] = []


func _open_sky_mask() -> Color:
	return Color(0, 0, 0, 0)


func _visible_bounds(bounds: Rect2i, is_final: bool) -> Rect2i:
	var tile := Vector2(layout.tile_size)
	var left: int = roundi(float(bounds.position.x - 2) / tile.x) * layout.tile_size.x
	var right: int = roundi(float(bounds.end.x - 1) / tile.x) * layout.tile_size.x
	if is_final:
		right = maxi(right, int(layout.world_size.x) + layout.tile_size.x)
	var top: int = roundi(float(bounds.position.y) / tile.y) * layout.tile_size.y
	return Rect2i(left, top, right - left, layout.bottom_line + 1 - top)


func _build(bounds: Rect2i, _visible: Rect2i, _color_attribute: int, _building_index: int) -> Vector2i:
	return _roll_windows(bounds)


## The source rolls its windows column by column, which keeps later rolls in step.
func _roll_windows(bounds: Rect2i) -> Vector2i:
	_window_rolls.clear()
	var counts := Vector2i.ZERO
	var right: int = bounds.end.x - 4
	var window_x: int = bounds.position.x + 3
	while true:
		var row: int = 0
		var y: int = bounds.size.y - 4
		while y >= 7:
			_window_rolls.append(_source_rng.randi_range(1, layout.dark_window_odds) != layout.dark_window_roll)
			row += 1
			y -= layout.window_step.y
		counts = Vector2i(counts.x + 1, maxi(counts.y, row))
		window_x += layout.window_step.x
		if window_x >= right:
			break
	if _window_rolls.is_empty():
		_window_rolls.append(true)
	return counts
