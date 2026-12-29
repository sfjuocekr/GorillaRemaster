@tool
class_name BuildingSkylineGenerator
extends Node2D

@export_group("Layers")
## Fill TileMapLayer. Per-building fill layers are generated beneath this node.
@export var building_fills: TileMapLayer
## Outline TileMapLayer. Per-building outline layers are generated beneath this node.
@export var outlines: TileMapLayer
## Window TileMapLayer. Per-building window layers are generated beneath this node.
@export var windows: TileMapLayer

@export_group("GORILLA.BAS Source")
## BASIC graphics mode used by MakeCityScape (CGA = BASIC mode 1, EGA = BASIC mode 9).
@export_enum("CGA", "EGA") var source_mode: int = 1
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
var _generated_tile_layers: Array[TileMapLayer] = []
# Red stores fill occupancy; alpha stores visibility for all three visual layers.
var destruction_image: Image
var destruction_texture: ImageTexture
const DESTRUCTION_SHADER: Shader = preload("res://shaders/skyline_destruction.gdshader")


## Clear generated child TileMapLayers from the three template layers.
func clear_skyline() -> void:
	generated_buildings.clear()
	source_height_bases.clear()
	source_color_attributes.clear()
	generated_window_counts.clear()
	_generated_tile_layers.clear()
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
	var is_ega: bool = source_mode == 1
	var expected_tile_size: Vector2i = Vector2i(10, 15) if is_ega else Vector2i(4, 5)
	if not _has_valid_tile_sets(expected_tile_size):
		return

	var screen_width: int = 640 if is_ega else 320
	var screen_height: int = 350 if is_ega else 200
	destruction_image = Image.create(screen_width, screen_height, false, Image.FORMAT_RGBA8)
	destruction_image.fill(Color(0, 0, 0, 1))
	var bottom_line: int = 335 if is_ega else 190
	var height_increment: int = 10 if is_ega else 6
	var default_building_width: int = 37 if is_ega else 18
	var random_height: int = 120 if is_ega else 54
	var gorilla_height: int = 25 if is_ega else 12
	var window_width_step: int = 10 if is_ega else 4
	var window_height_step: int = 15 if is_ega else 5
	var max_height: int = 0

	_source_rng.seed = random_seed
	_extension_rng.seed = random_seed ^ 0x5A17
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
		if x + building_width > screen_width:
			building_width = screen_width - x - 2
		var building_height: int = _fn_ran(random_height) + new_height
		if building_height < height_increment:
			building_height = height_increment
		if bottom_line - building_height <= max_height + gorilla_height:
			building_height = max_height + gorilla_height - 5

		var bounds: Rect2i = Rect2i(x, bottom_line - building_height, building_width + 1, building_height + 1)
		var color_attribute: int = _fn_ran(3) + 4 if is_ega else 2
		var is_final: bool = x + building_width + 2 > screen_width - height_increment
		var draw_bounds: Rect2i = bounds
		if is_final:
			draw_bounds.size.x = screen_width + window_width_step - x
		var window_counts: Vector2i = _create_building_layers(draw_bounds, color_attribute, building_index, window_width_step, window_height_step, bounds.size.x - 1)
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
		var material: ShaderMaterial = ShaderMaterial.new()
		material.shader = DESTRUCTION_SHADER
		material.set_shader_parameter("destruction_mask", destruction_texture)
		material.set_shader_parameter("mask_size", mask_size)
		material.set_shader_parameter("source_origin", transform_to_source.origin)
		material.set_shader_parameter("source_axis_x", transform_to_source.x)
		material.set_shader_parameter("source_axis_y", transform_to_source.y)
		layer.material = material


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
			fill_layer.set_cell(Vector2i(column, row), 0, Vector2i(fill_atlas_column, 0))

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
		top_layer.set_cell(Vector2i(column, 0), 0, Vector2i(top_atlas, 0))
		bottom_layer.set_cell(Vector2i(column, outline_rows - 1), 0, Vector2i(bottom_atlas, 0))
	for row: int in range(1, outline_rows - 1):
		side_layer.set_cell(Vector2i(0, row), 0, Vector2i(8, 0))
		if outline_columns > 1:
			side_layer.set_cell(Vector2i(outline_columns - 1, row), 0, Vector2i(9, 0))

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
			var source_window_color: int = 8 if source_mode == 1 and rng.randi_range(1, 4) == 1 else 14
			if source_mode == 0:
				source_window_color = 0 if rng.randi_range(1, 2) == 2 else 3
			var window_atlas_column: int = 3 if source_window_color == 0 or source_window_color == 8 else 4
			windows_layer.set_cell(Vector2i(window_columns, window_row), 0, Vector2i(window_atlas_column, 0))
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
	if Engine.is_editor_hint():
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
