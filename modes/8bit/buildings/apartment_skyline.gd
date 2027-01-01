@tool
class_name ApartmentSkyline
extends GridSkyline

## Tiled apartment blocks with shopfronts, drainpipes and windows that switch on and off.

const DOUBLE_DRAIN_COLUMNS := 22

## Reusable facade patterns and optional fixed-size baked layers.
@export var building_style: BuildingStyle = preload("res://modes/8bit/buildings/default_building_style.tres")
## Seconds between two window light changes.
@export var window_light_interval: float = 5.0

var _lighting_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _used_window_layouts: Dictionary = {}
var _window_light_states: Array[Dictionary] = []
var _light_elapsed := 0.0


func clear_skyline() -> void:
	super()
	_window_light_states.clear()
	_used_window_layouts.clear()
	_light_elapsed = 0.0


func regenerate() -> void:
	_lighting_rng.seed = random_seed ^ 0x7F39
	super()


func _can_build() -> bool:
	if not _has_template_layers():
		return false
	if not _has_valid_building_style():
		push_error("Apartments require patterns with widths of one or two tiles.")
		return false
	return _has_valid_tile_sets(layout.tile_size)


func _make_layer(parent: TileMapLayer, layer_name: String) -> TileMapLayer:
	var layer := super(parent, layer_name)
	layer.owner = self
	return layer


func _has_valid_building_style() -> bool:
	if building_style == null or building_style.apartments == null or building_style.apartments.patterns.is_empty():
		return false
	for pattern: SkylineWindowPattern in building_style.apartments.patterns:
		if pattern == null or pattern.widths.is_empty():
			return false
		for width: int in pattern.widths:
			if width != 1 and width != 2:
				return false
	return true


# The source window rolls remain column-major at EGA spacing. Visual windows use
# a separate grid so their 8x16 and 16x16 atlas pieces never overlap.
func _build(source_bounds: Rect2i, bounds: Rect2i, color_attribute: int, building_index: int) -> Vector2i:
	var window_counts := _roll_windows(source_bounds)
	var family_row: int = (color_attribute - layout.first_color) * 2
	var columns: int = ceili(float(bounds.size.x) / 8.0)
	var rows: int = ceili(float(bounds.size.y) / 8.0)
	var fill: TileMapLayer = _make_layer(building_fills, "BuildingFill_%02d" % building_index)
	fill.position = Vector2(bounds.position)
	var edge: TileMapLayer = _make_layer(outlines, "BuildingOutline_%02d" % building_index)
	edge.position = fill.position
	var template: SkylineBuildingLayerTemplate = building_style.find_template(columns, rows, family_row) if building_style != null else null
	if template != null:
		fill.tile_map_data = template.fill_cells
		edge.tile_map_data = template.outline_cells
	else:
		populate_facade(fill, edge, columns, rows, family_row)
	var detail: TileMapLayer = _make_layer(windows, "BuildingWindows_%02d" % building_index)
	detail.position = Vector2(bounds.position)
	var paired := columns >= DOUBLE_DRAIN_COLUMNS
	var left_pipe := paired or (random_seed + building_index) % 2 == 0
	var start := 2 if left_pipe else 1
	var span := columns - (4 if paired else 3)
	var drains: Array[int] = [1 if left_pipe else columns - 2]
	if paired:
		drains.append(columns - 2)
	var rolls := _window_rolls
	var openings := _make_window_layout(start, span, building_index)
	var street_y := rows - 3
	var roll := 0
	for y: int in range(2, street_y - 2, 3):
		for window: Vector2i in openings:
			_place_window(detail, window.x, y, window.y == 2, rolls[roll % rolls.size()], family_row)
			roll += 1
	# Shops pair a display window with an entrance. Larger bays add a side room.
	var residential := span >= 16
	var bay_width := 6 if residential else 4
	var bay_count := floori(float(span + 1) / float(bay_width + 1))
	# Reserve the main entrance independently of the private doors.
	# A one-tile door can only be centered on an odd number of columns.
	var entrances := [start, start + span - 1]
	if columns % 2 == 1:
		entrances.insert(1, floori(float(columns) / 2))
	var entrance: int = entrances[posmod(random_seed * 2 + building_index, entrances.size())]
	for dy: int in range(2):
		detail.set_cell(Vector2i(entrance, rows - 2 + dy), 0, Vector2i(13, family_row + dy))
	# Test whole units on a regular grid before registering any lights or doors.
	var pitch := floori(float(span - bay_width) / (bay_count - 1))
	var inset := floori(float(span - bay_width - pitch * (bay_count - 1)) / 2)
	var survivors := 0
	for bay: int in range(bay_count):
		var left := start + inset + bay * pitch
		if entrance < left - 1 or entrance > left + bay_width:
			survivors += 1
	# Center the remaining units in equal shares of the available frontage.
	var centered := entrance == floori(float(columns) / 2)
	var first := start + (2 if entrance == start else 0)
	var usable := span - (0 if centered else 2)
	# A lone tenant gets a display frontage with the private door nearest the lobby.
	var wide_count := 1
	if survivors == 1:
		if residential:
			wide_count = 3 if usable >= 16 else 2
		bay_width = 1 + 3 * wide_count
	for bay: int in range(survivors):
		var x := first + floori(float((2 * bay + 1) * usable - survivors * bay_width) / (2 * survivors))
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
			_place_window(detail, wide_x + pane * 3, street_y, true, rolls[roll % rolls.size()], family_row)
			roll += 1
		for dy: int in range(2):
			detail.set_cell(Vector2i(door_x, rows - 2 + dy), 0, Vector2i(13, family_row + dy))
		if residential and survivors > 1:
			var small_x := x if mirrored else x + 5
			_place_window(detail, small_x, street_y, false, rolls[roll % rolls.size()], family_row)
			roll += 1
	# Move a single pipe only into a continuous wall between street bays.
	if (random_seed + building_index) % 3 == 0:
		var middle := floori(float(columns) / 2)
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
	return window_counts


func _make_window_layout(start: int, span: int, building_index: int) -> Array[Vector2i]:
	# Each pair records the left column and width of a complete opening.
	var openings: Array[Vector2i] = []
	var patterns: Array[SkylineWindowPattern] = building_style.apartments.patterns
	var first := posmod(random_seed + building_index, patterns.size())
	for attempt: int in range(patterns.size()):
		var unit: Array[int] = patterns[(first + attempt) % patterns.size()].widths
		var pitch := 0
		for width: int in unit:
			pitch += width + 1
		var count := floori(float(span + 1) / pitch)
		if count < 2:
			continue
		openings.clear()
		# Distribute leftover wall between apartments, never inside a unit.
		var spare := span + 1 - count * pitch
		var margin := floori(float(spare) / (count + 1))
		for apartment: int in range(count):
			var x := start + margin + apartment * pitch
			x += roundi(float(apartment * (spare - 2 * margin)) / (count - 1))
			for width: int in unit:
				openings.append(Vector2i(x, width))
				x += width + 1
		var signature := str(openings)
		if not _used_window_layouts.has(signature):
			_used_window_layouts[signature] = true
			break
	return openings


func _place_window(layer: TileMapLayer, cell_x: int, cell_y: int, wide: bool, lit: bool, family_row: int) -> void:
	var state: Dictionary = {
		"layer": layer,
		"x": cell_x,
		"y": cell_y,
		"wide": wide,
		"lit": lit,
		"family_row": family_row,
	}
	_window_light_states.append(state)
	_write_window_tiles(state)


func _write_window_tiles(state: Dictionary) -> void:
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
	if delta <= 0.0:
		return
	if _window_light_states.is_empty():
		return
	_light_elapsed += delta
	if _light_elapsed >= window_light_interval:
		_light_elapsed = fmod(_light_elapsed, window_light_interval)
		var state: Dictionary = _window_light_states[_lighting_rng.randi_range(0, _window_light_states.size() - 1)]
		state.lit = not bool(state.lit)
		_write_window_tiles(state)


## Shared by procedural generation and the fixed-layout baker.
static func populate_facade(fill: TileMapLayer, edge: TileMapLayer, columns: int, rows: int, family_row: int) -> void:
	for y: int in range(rows):
		for x: int in range(columns):
			fill.set_cell(Vector2i(x, y), 0, Vector2i(0, family_row))
			if y == 0:
				edge.set_cell(Vector2i(x, y), 0, Vector2i(5 if x == 0 else (6 if x == columns - 1 else 2), family_row))
			elif x == 0 or x == columns - 1:
				edge.set_cell(Vector2i(x, y), 0, Vector2i(3 if x == 0 else 4, family_row))
