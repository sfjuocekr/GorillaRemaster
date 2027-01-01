@tool
class_name ClassicSkyline
extends BuildingSkylineGenerator

## CGA and EGA buildings: stretched fills, one-pixel outlines and a window grid.

## Atlas row for the whole skyline: 0 by day, 1 by night.
@export_range(0, 1) var tile_row: int = 0

# Windows past the source width use their own stream, so the city stays the same.
var _extension_rng: RandomNumberGenerator = RandomNumberGenerator.new()


func regenerate() -> void:
	_extension_rng.seed = random_seed ^ 0x5A17
	super()


# The source centers gorillas one pixel to the right.
func stand_x(building: Rect2i, next_building: Rect2i) -> float:
	return super(building, next_building) + 1.0


func _can_build() -> bool:
	return _has_template_layers() and _has_valid_tile_sets(layout.tile_size)


func _fit_width(x: int, width: int) -> int:
	var screen_width: int = int(layout.world_size.x)
	return screen_width - x - 2 if x + width > screen_width else width


# The last building runs past the screen so no gap shows at the right edge.
func _visible_bounds(bounds: Rect2i, is_final: bool) -> Rect2i:
	if is_final:
		bounds.size.x = int(layout.world_size.x) + layout.window_step.x - bounds.position.x
	return bounds


func _build(bounds: Rect2i, visible_bounds: Rect2i, color_attribute: int, building_index: int) -> Vector2i:
	return _create_building_layers(visible_bounds, color_attribute, building_index, layout.window_step.x, layout.window_step.y, bounds.size.x - 1)


func _create_building_layers(bounds: Rect2i, color_attribute: int, building_index: int, window_width_step: int, window_height_step: int, source_width: int = -1) -> Vector2i:
	var fill_layer: TileMapLayer = _create_fill_layer(bounds, color_attribute, building_index)
	var outline_layers: Array[TileMapLayer] = _create_outline_layers(bounds, building_index)
	var windows_layer: TileMapLayer = _make_layer(windows, "BuildingWindows_%02d" % building_index)
	var window_counts: Vector2i = _populate_window_layer(windows_layer, bounds, window_width_step, window_height_step, source_width)
	_generated_tile_layers.append(fill_layer)
	_generated_tile_layers.append_array(outline_layers)
	_generated_tile_layers.append(windows_layer)
	return window_counts


func _create_fill_layer(bounds: Rect2i, color_attribute: int, building_index: int) -> TileMapLayer:
	var tile_size: Vector2i = building_fills.tile_set.tile_size
	var columns: int = ceili(float(bounds.size.x) / float(tile_size.x))
	var rows: int = ceili(float(bounds.size.y) / float(tile_size.y))
	var fill_layer: TileMapLayer = _make_layer(building_fills, "BuildingFill_%02d" % building_index)
	fill_layer.position = Vector2(bounds.position)
	fill_layer.scale = _fit_scale(bounds.size, columns, rows, tile_size)
	var fill_atlas_column: int = clampi(color_attribute - layout.first_color, 0, 2)
	for row: int in range(rows):
		for column: int in range(columns):
			fill_layer.set_cell(Vector2i(column, row), 0, Vector2i(fill_atlas_column, tile_row))

	return fill_layer


func _create_outline_layers(bounds: Rect2i, building_index: int) -> Array[TileMapLayer]:
	var tile_size: Vector2i = building_fills.tile_set.tile_size
	var outline_bounds: Vector2i = bounds.size + Vector2i(2, 2)
	var outline_origin: Vector2i = bounds.position - Vector2i.ONE
	var outline_columns: int = ceili(float(outline_bounds.x) / float(tile_size.x))
	var outline_rows: int = ceili(float(outline_bounds.y) / float(tile_size.y))
	var outline_scale: Vector2 = _fit_scale(outline_bounds, outline_columns, outline_rows, tile_size)
	var top_layer: TileMapLayer = _make_outline_layer("BuildingOutlineTop_%02d" % building_index, outline_origin, outline_scale)
	var side_layer: TileMapLayer = _make_outline_layer("BuildingOutlineSides_%02d" % building_index, outline_origin, outline_scale)
	var bottom_layer: TileMapLayer = _make_outline_layer("BuildingOutlineBottom_%02d" % building_index, outline_origin, outline_scale)
	for column: int in range(outline_columns):
		var top_atlas: int = 5 if column == 0 else (7 if column == outline_columns - 1 else 6)
		var bottom_atlas: int = 10 if column == 0 else (12 if column == outline_columns - 1 else 11)
		top_layer.set_cell(Vector2i(column, 0), 0, Vector2i(top_atlas, tile_row))
		bottom_layer.set_cell(Vector2i(column, outline_rows - 1), 0, Vector2i(bottom_atlas, tile_row))
	for row: int in range(1, outline_rows - 1):
		side_layer.set_cell(Vector2i(0, row), 0, Vector2i(8, tile_row))
		if outline_columns > 1:
			side_layer.set_cell(Vector2i(outline_columns - 1, row), 0, Vector2i(9, tile_row))

	return [top_layer, side_layer, bottom_layer]


func _make_outline_layer(layer_name: String, origin: Vector2i, layer_scale: Vector2) -> TileMapLayer:
	var layer: TileMapLayer = _make_layer(outlines, layer_name)
	layer.position = Vector2(origin)
	layer.scale = layer_scale
	return layer


func _populate_window_layer(windows_layer: TileMapLayer, bounds: Rect2i, window_width_step: int, window_height_step: int, source_width: int) -> Vector2i:
	windows_layer.position = Vector2(bounds.position + Vector2i(3, 3))
	var window_columns: int = 0
	var window_rows: int = 0
	if source_width < 0:
		source_width = bounds.size.x - 1
	var window_x: int = bounds.position.x + 3
	while true:
		var is_extension: bool = window_columns > 0 and window_x >= bounds.position.x + source_width - 3
		var source_height: int = bounds.size.y - 1
		var source_i: int = source_height - 3
		var window_row: int = 0
		while source_i >= 7:
			var rng: RandomNumberGenerator = _extension_rng if is_extension else _source_rng
			var dark: bool = rng.randi_range(1, layout.dark_window_odds) == layout.dark_window_roll
			var window_atlas_column: int = 3 if dark else 4
			windows_layer.set_cell(Vector2i(window_columns, window_row), 0, Vector2i(window_atlas_column, tile_row))
			window_row += 1
			source_i -= window_height_step
		window_rows = maxi(window_rows, window_row)
		window_columns += 1
		window_x += window_width_step
		if window_x >= bounds.position.x + source_width - 3 and (bounds.size.x == source_width + 1 or window_x >= bounds.end.x):
			break
	return Vector2i(window_columns, window_rows)


func _fit_scale(pixel_size: Vector2i, columns: int, rows: int, tile_size: Vector2i) -> Vector2:
	return Vector2(
		float(pixel_size.x) / float(columns * tile_size.x),
		float(pixel_size.y) / float(rows * tile_size.y)
	)
