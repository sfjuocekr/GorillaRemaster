@tool
class_name BuildingSkylineGenerator
extends Node2D

## Reserve the bottom three 32-pixel tile rows for Neon Rain street traffic.
@export var neon_street := false

@export_group("Layers")
## Fill TileMapLayer. Per-building fill layers are generated beneath this node.
@export var building_fills: TileMapLayer
## Outline TileMapLayer. Per-building outline layers are generated beneath this node.
@export var outlines: TileMapLayer
## Window TileMapLayer. Per-building window layers are generated beneath this node.
@export var windows: TileMapLayer

@export_group("GORILLA.BAS Source")
## BASIC graphics mode used by MakeCityScape (CGA = BASIC mode 1, EGA = BASIC mode 9).
@export_enum("CGA", "EGA", "8-bit") var source_mode: int = 1
var classic_night := false
## Stable seed for Godot's equivalent of RANDOMIZE TIMER. The source call order is preserved.
@export_range(0, 2147483647) var random_seed: int = 1
@export_tool_button("Generate Buildings", "Callable") var generate_action: Callable = regenerate

## Pixel-space filled rectangles in the source screen's coordinates.
var generated_buildings: Array[Rect2i] = []
## The stepped NewHt value used before each building's random height roll.
var source_height_bases: Array[int] = []
## EGA source color attributes (5, 6, or 7), or CGA attribute 2.
var source_color_attributes: Array[int] = []
## Number of window columns and rows drawn for each building.
var generated_window_counts: Array[Vector2i] = []
## Random slope selected by FnRan(6) for the latest city.
var source_slope: int = 0
## Wind value selected after all buildings and windows.
var wind: int = 0

var _source_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _extension_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _lighting_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _used_window_layouts: Dictionary = {}
var _generated_tile_layers: Array[TileMapLayer] = []
var _window_light_states: Array[Dictionary] = []
# Red stores fill occupancy; alpha stores visibility for all three visual layers.
var destruction_image: Image
var destruction_texture: ImageTexture
const DESTRUCTION_SHADER: Shader = preload("res://shaders/skyline_destruction.gdshader")
const DOUBLE_DRAIN_COLUMNS := 22
var window_light_interval: float = 5.0
var _light_elapsed := 0.0
# Widths in tiles, with one tile of masonry between openings.
const APARTMENTS := [[2, 1, 1], [2], [1, 2], [1, 1, 2], [1], [2, 1], [1, 2, 1], [2, 2, 1]]


## Clear generated child TileMapLayers from the three template layers.
func clear_skyline() -> void:
	generated_buildings.clear()
	source_height_bases.clear()
	source_color_attributes.clear()
	generated_window_counts.clear()
	_generated_tile_layers.clear()
	_window_light_states.clear()
	_used_window_layouts.clear()
	_light_elapsed = 0.0
	destruction_image = null
	destruction_texture = null
	wind = 0
	source_slope = 0
	for template: TileMapLayer in [building_fills, outlines, windows]:
		if template == null:
			continue
		template.clear()
		for child: Node in template.get_children():
			child.free()


## Reproduce MakeCityScape's slope, dimensions, colors, windows, and wind in TileMapLayers.
func regenerate() -> void:
	if not _has_template_layers():
		return
	clear_skyline()
	var is_8bit: bool = source_mode == 2
	var is_ega: bool = source_mode != 0
	var mode: GDScript = preload("res://scripts/game/config/eight_bit.gd") if is_8bit else (preload("res://scripts/game/config/ega.gd") if is_ega else preload("res://scripts/game/config/cga.gd"))
	var expected_tile_size: Vector2i = mode.TILE_SIZE
	if not _has_valid_tile_sets(expected_tile_size):
		return

	var screen_width: int = int(mode.WORLD_SIZE.x)
	var screen_height: int = int(mode.WORLD_SIZE.y)
	destruction_image = Image.create(screen_width, screen_height, false, Image.FORMAT_RGBA8)
	destruction_image.fill(Color(0, 0, 0, 0) if is_8bit else Color(0, 0, 0, 1))
	var bottom_line: int = 383 if neon_street else mode.BOTTOM_LINE
	var height_increment: int = mode.HEIGHT_INCREMENT
	var default_building_width: int = mode.BUILDING_WIDTH
	var random_height: int = mode.RANDOM_HEIGHT
	var gorilla_height: int = mode.GORILLA_HEIGHT
	var window_width_step: int = mode.WINDOW_STEP.x
	var window_height_step: int = mode.WINDOW_STEP.y
	var max_height: int = 0

	_source_rng.seed = random_seed
	_extension_rng.seed = random_seed ^ 0x5A17
	_lighting_rng.seed = random_seed ^ 0x7F39
	source_slope = _fn_ran(6)
	var new_height: int = 15 if source_slope == 1 or source_slope >= 3 and source_slope <= 5 else 130
	if not is_ega:
		new_height = floori(float(new_height * 20) / 35.0)

	var x: int = 2
	var building_index: int = 1
	while true:
		if source_slope == 1:
			new_height += height_increment
		elif source_slope == 2:
			new_height -= height_increment
		elif source_slope >= 3 and source_slope <= 5:
			if x > (screen_width >> 1):
				new_height -= 2 * height_increment
			else:
				new_height += 2 * height_increment
		# CASE 4 follows CASE 3 TO 5 in gorilla.bas, so slope 4 takes the V-slope branch above.

		var building_width: int = _fn_ran(default_building_width) + default_building_width
		if is_8bit:
			building_width = maxi(128, building_width)
		elif x + building_width > screen_width:
			building_width = screen_width - x - 2
		var building_height: int = _fn_ran(random_height) + new_height
		if building_height < height_increment:
			building_height = height_increment
		if bottom_line - building_height <= max_height + gorilla_height:
			building_height = max_height + gorilla_height - 5

		if neon_street:
			building_height = clampi(building_height + 68, 96, 235)
		var bounds: Rect2i = Rect2i(x, bottom_line - building_height, building_width + 1, building_height + 1)
		var color_attribute: int = _fn_ran(3) + 4 if is_ega else 2
		var is_final: bool = x + building_width + 2 > screen_width - height_increment
		var draw_bounds: Rect2i = bounds
		if is_final and not is_8bit:
			draw_bounds.size.x = screen_width + window_width_step - x
		var window_counts: Vector2i
		if is_8bit:
			var left: int = roundi(float(x - 2) / 8.0) * 8
			var right: int = roundi(float(x + building_width) / 8.0) * 8
			if is_final:
				right = maxi(right, screen_width + 8)
			var top: int = roundi(float(bounds.position.y) / 8.0) * 8
			var visual_bounds: Rect2i = Rect2i(left, top, right - left, bottom_line + 1 - top)
			window_counts = _create_8bit_building(visual_bounds, color_attribute, building_index, window_width_step, window_height_step, bounds.size.x - 1, draw_bounds)
			draw_bounds = visual_bounds
		else:
			window_counts = _create_building_layers(draw_bounds, color_attribute, building_index, window_width_step, window_height_step, bounds.size.x - 1)
		generated_buildings.append(draw_bounds)
		var occupied: Rect2i = draw_bounds.intersection(Rect2i(0, 0, screen_width, screen_height))
		destruction_image.fill_rect(occupied, Color(1, 0, 0, 1))
		source_height_bases.append(new_height)
		source_color_attributes.append(color_attribute)
		generated_window_counts.append(window_counts)
		building_index += 1
		x += building_width + 2
		if is_final:
			break

	wind = _generate_source_wind()
	_setup_destruction_materials()


func _has_template_layers() -> bool:
	if building_fills == null or outlines == null or windows == null:
		push_warning("BuildingSkylineGenerator requires fill, outline, and window TileMapLayer references.")
		return false
	return true


func _has_valid_tile_sets(expected_tile_size: Vector2i) -> bool:
	if building_fills.tile_set == null or outlines.tile_set == null or windows.tile_set == null:
		push_error("BuildingSkylineGenerator requires a TileSet on each template layer.")
		return false
	if building_fills.tile_set.tile_size != expected_tile_size or outlines.tile_set.tile_size != expected_tile_size or windows.tile_set.tile_size != expected_tile_size:
		push_error("The selected BASIC mode needs %s tiles on all three skyline layers." % expected_tile_size)
		return false
	return true


func _setup_destruction_materials() -> void:
	destruction_texture = ImageTexture.create_from_image(destruction_image)
	var mask_size: Vector2 = Vector2(destruction_image.get_size())
	var transform_to_source: Transform2D = global_transform.affine_inverse()
	for layer: TileMapLayer in _generated_tile_layers:
		var _material: ShaderMaterial = ShaderMaterial.new()
		_material.shader = DESTRUCTION_SHADER
		_material.set_shader_parameter("destruction_mask", destruction_texture)
		_material.set_shader_parameter("mask_size", mask_size)
		_material.set_shader_parameter("source_origin", transform_to_source.origin)
		_material.set_shader_parameter("source_axis_x", transform_to_source.x)
		_material.set_shader_parameter("source_axis_y", transform_to_source.y)
		layer.material = _material


## Return the next FnRan(maximum) value so gorilla placement continues the source RNG stream.
func next_source_random(maximum: int) -> int:
	return _fn_ran(maximum)


## Sample source-space fill occupancy from the current destruction image.
func contains_solid_at(point: Vector2) -> bool:
	if destruction_image == null:
		return false
	var pixel: Vector2i = Vector2i(floori(point.x), floori(point.y))
	if not Rect2i(Vector2i.ZERO, destruction_image.get_size()).has_point(pixel):
		return false
	return destruction_image.get_pixelv(pixel).r > 0.5


## Return the center of the first occupied pixel crossed by a source-space segment.
func first_solid_on_segment(start: Vector2, end: Vector2) -> Variant:
	var pixel: Vector2i = Vector2i(floori(start.x), floori(start.y))
	var direction: Vector2 = end - start
	var step: Vector2i = Vector2i(signi(int(signf(direction.x))), signi(int(signf(direction.y))))
	var next_x: float = INF
	var next_y: float = INF
	var delta_x: float = INF
	var delta_y: float = INF
	if step.x != 0:
		next_x = (float(pixel.x + (1 if step.x > 0 else 0)) - start.x) / direction.x
		delta_x = absf(1.0 / direction.x)
	if step.y != 0:
		next_y = (float(pixel.y + (1 if step.y > 0 else 0)) - start.y) / direction.y
		delta_y = absf(1.0 / direction.y)
	while true:
		var center: Vector2 = Vector2(pixel) + Vector2(0.5, 0.5)
		if contains_solid_at(center):
			return center
		if minf(next_x, next_y) >= 1.0:
			# At the endpoint, use floor() ownership instead of stepping past a
			# boundary when travelling in a negative direction.
			var end_pixel: Vector2i = Vector2i(floori(end.x), floori(end.y))
			var end_center: Vector2 = Vector2(end_pixel) + Vector2(0.5, 0.5)
			return end_center if contains_solid_at(end_center) else null
		if next_x < next_y:
			pixel.x += step.x
			next_x += delta_x
		elif next_y < next_x:
			pixel.y += step.y
			next_y += delta_y
		else:
			pixel += step
			next_x += delta_x
			next_y += delta_y
	return null


## Erase source pixels whose centers lie within the impact circle.
func clear_radius(center: Vector2, radius: float) -> void:
	if destruction_image == null or radius < 0.0:
		return
	var size: Vector2i = destruction_image.get_size()
	var left: int = maxi(0, ceili(center.x - radius - 0.5))
	var right: int = mini(size.x - 1, floori(center.x + radius - 0.5))
	var top: int = maxi(0, ceili(center.y - radius - 0.5))
	var bottom: int = mini(size.y - 1, floori(center.y + radius - 0.5))
	for y: int in range(top, bottom + 1):
		for x: int in range(left, right + 1):
			if (Vector2(x, y) + Vector2(0.5, 0.5)).distance_squared_to(center) <= radius * radius:
				destruction_image.set_pixel(x, y, Color(0, 0, 0, 0))
	destruction_texture.update(destruction_image)


func _create_building_layers(bounds: Rect2i, color_attribute: int, building_index: int, window_width_step: int, window_height_step: int, source_width: int = -1) -> Vector2i:
	var fill_layer: TileMapLayer = _create_fill_layer(bounds, color_attribute, building_index)
	var outline_layers: Array[TileMapLayer] = _create_outline_layers(bounds, building_index)
	var windows_layer: TileMapLayer = _make_layer(windows, "BuildingWindows_%02d" % building_index)
	var window_counts: Vector2i = _populate_window_layer(windows_layer, bounds, window_width_step, window_height_step, source_width)
	_generated_tile_layers.append(fill_layer)
	_generated_tile_layers.append_array(outline_layers)
	_generated_tile_layers.append(windows_layer)
	return window_counts


# The source window rolls remain column-major at EGA spacing. Visual windows use
# a separate grid so their 8x16 and 16x16 atlas pieces never overlap.
func _create_8bit_building(bounds: Rect2i, color_attribute: int, building_index: int, width_step: int, height_step: int, source_width: int, source_bounds: Rect2i) -> Vector2i:
	var family_row: int = (color_attribute - 5) * 2
	var columns: int = ceili(float(bounds.size.x) / 8.0)
	var rows: int = ceili(float(bounds.size.y) / 8.0)
	var fill: TileMapLayer = _make_layer(building_fills, "BuildingFill_%02d" % building_index)
	fill.position = Vector2(bounds.position)
	var edge: TileMapLayer = _make_layer(outlines, "BuildingOutline_%02d" % building_index)
	edge.position = fill.position
	for y: int in range(rows):
		for x: int in range(columns):
			fill.set_cell(Vector2i(x, y), 0, Vector2i(0, family_row))
			if y == 0:
				edge.set_cell(Vector2i(x, y), 0, Vector2i(5 if x == 0 else (6 if x == columns - 1 else 2), family_row))
			elif x == 0 or x == columns - 1:
				edge.set_cell(Vector2i(x, y), 0, Vector2i(3 if x == 0 else 4, family_row))
	var detail: TileMapLayer = _make_layer(windows, "BuildingWindows_%02d" % building_index)
	detail.position = Vector2(bounds.position)
	var paired := columns >= DOUBLE_DRAIN_COLUMNS
	var left_pipe := paired or (random_seed + building_index) % 2 == 0
	var start := 2 if left_pipe else 1
	var span := columns - (4 if paired else 3)
	var drains: Array[int] = [1 if left_pipe else columns - 2]
	if paired:
		drains.append(columns - 2)
	var rolls: Array[bool] = []
	var source_column: int = 0
	var source_rows: int = 0
	var window_x: int = source_bounds.position.x + 3
	while true:
		var extension: bool = source_column > 0 and window_x >= source_bounds.position.x + source_width - 3
		var rng: RandomNumberGenerator = _extension_rng if extension else _source_rng
		var source_i: int = source_bounds.size.y - 4
		var row: int = 0
		while source_i >= 7:
			rolls.append(rng.randi_range(1, 4) != 1)
			row += 1
			source_i -= height_step
		source_rows = maxi(source_rows, row)
		source_column += 1
		window_x += width_step
		if window_x >= source_bounds.position.x + source_width - 3 and (source_bounds.size.x == source_width + 1 or window_x >= source_bounds.end.x):
			break
	if rolls.is_empty():
		rolls.append(true)
	var layout := _make_8bit_window_layout(start, span, building_index)
	var street_y := rows - 3
	var roll := 0
	for y: int in range(2, street_y - 2, 3):
		for window: Vector2i in layout:
			_place_8bit_window(detail, window.x, y, window.y == 2, rolls[roll % rolls.size()], family_row)
			roll += 1
	# Shops pair a display window with an entrance. Larger bays add a side room.
	var residential := span >= 16
	var bay_width := 6 if residential else 4
	var bay_count := (span + 1) / (bay_width + 1)
	# Reserve the main entrance independently of the private doors.
	# A one-tile door can only be centered on an odd number of columns.
	var entrances := [start, start + span - 1]
	if columns % 2 == 1:
		entrances.insert(1, columns / 2)
	var entrance: int = entrances[posmod(random_seed * 2 + building_index, entrances.size())]
	for dy: int in range(2):
		detail.set_cell(Vector2i(entrance, rows - 2 + dy), 0, Vector2i(13, family_row + dy))
	# Test whole units on a regular grid before registering any lights or doors.
	var pitch := (span - bay_width) / (bay_count - 1)
	var inset := (span - bay_width - pitch * (bay_count - 1)) / 2
	var survivors := 0
	for bay: int in range(bay_count):
		var left := start + inset + bay * pitch
		if entrance < left - 1 or entrance > left + bay_width:
			survivors += 1
	# Center the remaining units in equal shares of the available frontage.
	var centered := entrance == columns / 2
	var first := start + (2 if entrance == start else 0)
	var usable := span - (0 if centered else 2)
	# A lone tenant gets a display frontage with the private door nearest the lobby.
	var wide_count := 1
	if survivors == 1:
		if residential:
			wide_count = 3 if usable >= 16 else 2
		bay_width = 1 + 3 * wide_count
	for bay: int in range(survivors):
		var x := first + ((2 * bay + 1) * usable - survivors * bay_width) / (2 * survivors)
		if centered:
			# Preserve a wall tile on either side of the lobby.
			x = mini(x, entrance - bay_width - 1) if bay == 0 else maxi(x, entrance + 2)
		var mirrored := residential and x < entrance
		var wide_x := x + 4 if mirrored else x
		var door_x := x + 2 if mirrored else x + 3
		if survivors == 1:
			var door_left := entrance < x
			door_x = x if door_left else x + bay_width - 1
			wide_x = x + 2 if door_left else x
		for pane: int in range(wide_count):
			_place_8bit_window(detail, wide_x + pane * 3, street_y, true, rolls[roll % rolls.size()], family_row)
			roll += 1
		for dy: int in range(2):
			detail.set_cell(Vector2i(door_x, rows - 2 + dy), 0, Vector2i(13, family_row + dy))
		if residential and survivors > 1:
			var small_x := x if mirrored else x + 5
			_place_8bit_window(detail, small_x, street_y, false, rolls[roll % rolls.size()], family_row)
			roll += 1
	# Move a single pipe only into a continuous wall between street bays.
	if (random_seed + building_index) % 3 == 0:
		var middle := columns / 2
		for offset: int in [0, -1, 1, -2, 2]:
			var candidate := middle + offset
			# Keep both sides of each entrance clear.
			if detail.get_cell_source_id(Vector2i(candidate - 1, rows - 1)) != -1 or detail.get_cell_source_id(Vector2i(candidate + 1, rows - 1)) != -1:
				continue
			var clear := true
			for y: int in range(rows):
				if detail.get_cell_source_id(Vector2i(candidate, y)) != -1:
					clear = false
					break
			if clear:
				drains[posmod(random_seed + building_index, drains.size())] = candidate
				break
	for drain_x: int in drains:
		for y: int in range(rows):
			detail.set_cell(Vector2i(drain_x, y), 0, Vector2i(14, family_row + (0 if y == 0 else 1)))
	_generated_tile_layers.append_array([fill, edge, detail])
	return Vector2i(source_column, source_rows)


func _make_8bit_window_layout(start: int, span: int, building_index: int) -> Array[Vector2i]:
	# Each pair records the left column and width of a complete opening.
	var layout: Array[Vector2i] = []
	var first := posmod(random_seed + building_index, APARTMENTS.size())
	for attempt: int in range(APARTMENTS.size()):
		var unit: Array = APARTMENTS[(first + attempt) % APARTMENTS.size()]
		var pitch := 0
		for width: int in unit:
			pitch += width + 1
		var count := (span + 1) / pitch
		if count < 2:
			continue
		layout.clear()
		# Distribute leftover wall between apartments, never inside a unit.
		var spare := span + 1 - count * pitch
		var margin := spare / (count + 1)
		for apartment: int in range(count):
			var x := start + margin + apartment * pitch
			x += roundi(float(apartment * (spare - 2 * margin)) / (count - 1))
			for width: int in unit:
				layout.append(Vector2i(x, width))
				x += width + 1
		var signature := str(layout)
		if not _used_window_layouts.has(signature):
			_used_window_layouts[signature] = true
			break
	return layout


func _place_8bit_window(layer: TileMapLayer, cell_x: int, cell_y: int, wide: bool, lit: bool, family_row: int) -> void:
	var state: Dictionary = {
		"layer": layer,
		"x": cell_x,
		"y": cell_y,
		"wide": wide,
		"lit": lit,
		"family_row": family_row,
	}
	_window_light_states.append(state)
	_write_8bit_window_tiles(state)


func _write_8bit_window_tiles(state: Dictionary) -> void:
	var layer: TileMapLayer = state.layer as TileMapLayer
	if not is_instance_valid(layer):
		return
	var cell_x: int = int(state.x)
	var cell_y: int = int(state.y)
	var wide: bool = bool(state.wide)
	var lit: bool = bool(state.lit)
	var family_row: int = int(state.family_row)
	var sprite_width: int = 2 if wide else 1
	var atlas_x: int = (8 if wide else 7) if lit else (11 if wide else 10)
	for dy: int in range(2):
		for dx: int in range(sprite_width):
			layer.set_cell(Vector2i(cell_x + dx, cell_y + dy), 0, Vector2i(atlas_x + dx, family_row + dy))


func advance_window_lighting(delta: float) -> void:
	if source_mode != 2 or delta <= 0.0:
		return
	if _window_light_states.is_empty():
		return
	_light_elapsed += delta
	if _light_elapsed >= window_light_interval:
		_light_elapsed = fmod(_light_elapsed, window_light_interval)
		var state: Dictionary = _window_light_states[_lighting_rng.randi_range(0, _window_light_states.size() - 1)]
		state.lit = not bool(state.lit)
		_write_8bit_window_tiles(state)


func _create_fill_layer(bounds: Rect2i, color_attribute: int, building_index: int) -> TileMapLayer:
	var tile_size: Vector2i = building_fills.tile_set.tile_size
	var columns: int = ceili(float(bounds.size.x) / float(tile_size.x))
	var rows: int = ceili(float(bounds.size.y) / float(tile_size.y))
	var fill_layer: TileMapLayer = _make_layer(building_fills, "BuildingFill_%02d" % building_index)
	fill_layer.position = Vector2(bounds.position)
	fill_layer.scale = _fit_scale(bounds.size, columns, rows, tile_size)
	var fill_atlas_column: int = _fill_atlas_column(color_attribute)
	for row: int in range(rows):
		for column: int in range(columns):
			fill_layer.set_cell(Vector2i(column, row), 0, Vector2i(fill_atlas_column, int(source_mode == 0 and classic_night)))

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
		top_layer.set_cell(Vector2i(column, 0), 0, Vector2i(top_atlas, int(source_mode == 0 and classic_night)))
		bottom_layer.set_cell(Vector2i(column, outline_rows - 1), 0, Vector2i(bottom_atlas, int(source_mode == 0 and classic_night)))
	for row: int in range(1, outline_rows - 1):
		side_layer.set_cell(Vector2i(0, row), 0, Vector2i(8, int(source_mode == 0 and classic_night)))
		if outline_columns > 1:
			side_layer.set_cell(Vector2i(outline_columns - 1, row), 0, Vector2i(9, int(source_mode == 0 and classic_night)))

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
			var source_window_color: int = 8 if source_mode != 0 and rng.randi_range(1, 4) == 1 else 14
			if source_mode == 0:
				source_window_color = 0 if rng.randi_range(1, 2) == 2 else 3
			var window_atlas_column: int = 3 if source_window_color == 0 or source_window_color == 8 else 4
			windows_layer.set_cell(Vector2i(window_columns, window_row), 0, Vector2i(window_atlas_column, int(source_mode == 0 and classic_night)))
			window_row += 1
			source_i -= window_height_step
		window_rows = maxi(window_rows, window_row)
		window_columns += 1
		window_x += window_width_step
		if window_x >= bounds.position.x + source_width - 3 and (bounds.size.x == source_width + 1 or window_x >= bounds.end.x):
			break
	return Vector2i(window_columns, window_rows)


func _make_layer(parent: TileMapLayer, layer_name: String) -> TileMapLayer:
	var layer: TileMapLayer = TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = parent.tile_set
	parent.add_child(layer)
	if source_mode == 2:
		layer.owner = self
	elif Engine.is_editor_hint():
		var edited_root: Node = get_tree().edited_scene_root
		if edited_root != null:
			layer.owner = edited_root
	return layer


func _fit_scale(pixel_size: Vector2i, columns: int, rows: int, tile_size: Vector2i) -> Vector2:
	return Vector2(
		float(pixel_size.x) / float(columns * tile_size.x),
		float(pixel_size.y) / float(rows * tile_size.y)
	)


func _fill_atlas_column(color_attribute: int) -> int:
	if source_mode == 0:
		return 0
	return clampi(color_attribute - 5, 0, 2)


func _generate_source_wind() -> int:
	var result: int = _fn_ran(10) - 5
	if _fn_ran(3) == 1:
		if result > 0:
			result += _fn_ran(10)
		else:
			result -= _fn_ran(10)
	return result


func _fn_ran(maximum: int) -> int:
	return _source_rng.randi_range(1, maximum)
