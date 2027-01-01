@tool
class_name BuildingSkylineGenerator
extends Node2D

## Lays out a skyline the way MakeCityScape did. Subclasses draw the buildings.

## World and building dimensions for this mode.
@export var layout: WorldLayout

@export_group("Layers")
## Fill TileMapLayer. Per-building fill layers are generated beneath this node.
@export var building_fills: TileMapLayer
## Outline TileMapLayer. Per-building outline layers are generated beneath this node.
@export var outlines: TileMapLayer
## Window TileMapLayer. Per-building window layers are generated beneath this node.
@export var windows: TileMapLayer

@export_group("GORILLA.BAS Source")
## Stable seed for Godot's equivalent of RANDOMIZE TIMER. The source call order is preserved.
@export_range(0, 2147483647) var random_seed: int = 1
@export_tool_button("Generate Buildings", "Callable") var generate_action: Callable = regenerate

## Pixel-space filled rectangles in the source screen's coordinates.
var generated_buildings: Array[Rect2i] = []
## The stepped NewHt value used before each building's random height roll.
var source_height_bases: Array[int] = []
## Source color attribute of each building, starting at the layout's first color.
var source_color_attributes: Array[int] = []
## Number of window columns and rows drawn for each building.
var generated_window_counts: Array[Vector2i] = []
## Random slope selected by FnRan(6) for the latest city.
var source_slope: int = 0
## Wind value selected after all buildings and windows.
var wind: int = 0

var _source_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _generated_tile_layers: Array[TileMapLayer] = []
# Red stores fill occupancy; alpha stores visibility for all three visual layers.
const DestructionMask = preload("res://core/skyline/destruction/destruction_mask.gd")
var _destruction_mask = DestructionMask.new()
var destruction_image: Image:
	get: return _destruction_mask.destruction_image
	set(value): _destruction_mask.destruction_image = value
var destruction_texture: ImageTexture:
	get: return _destruction_mask.destruction_texture
	set(value): _destruction_mask.destruction_texture = value
const DESTRUCTION_SHADER: Shader = preload("res://core/skyline/destruction/skyline_destruction.gdshader")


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


## Reproduce MakeCityScape's slope, dimensions, colors, windows, and wind.
func regenerate() -> void:
	if layout == null:
		push_error("BuildingSkylineGenerator requires a WorldLayout.")
		return
	if not _can_build():
		return
	clear_skyline()
	var screen_width: int = int(layout.world_size.x)
	destruction_image = Image.create(screen_width, int(layout.world_size.y), false, Image.FORMAT_RGBA8)
	destruction_image.fill(_open_sky_mask())
	var increment: int = layout.height_increment
	var max_height: int = 0

	_source_rng.seed = random_seed
	source_slope = _fn_ran(6)
	var new_height: int = layout.low_start_height if source_slope == 1 or source_slope >= 3 and source_slope <= 5 else layout.high_start_height

	var x: int = 2
	var building_index: int = 1
	while true:
		if source_slope == 1:
			new_height += increment
		elif source_slope == 2:
			new_height -= increment
		elif source_slope >= 3 and source_slope <= 5:
			if x > (screen_width >> 1):
				new_height -= 2 * increment
			else:
				new_height += 2 * increment
		# CASE 4 follows CASE 3 TO 5 in gorilla.bas, so slope 4 takes the V-slope branch above.

		var building_width: int = _fit_width(x, _fn_ran(layout.building_width) + layout.building_width)
		var building_height: int = _fn_ran(layout.random_height) + new_height
		if building_height < increment:
			building_height = increment
		if layout.bottom_line - building_height <= max_height + layout.gorilla_height:
			building_height = max_height + layout.gorilla_height - 5
		building_height += layout.height_offset
		if layout.height_limits.y > 0:
			building_height = clampi(building_height, layout.height_limits.x, layout.height_limits.y)

		var bounds: Rect2i = Rect2i(x, layout.bottom_line - building_height, building_width + 1, building_height + 1)
		var color_attribute: int = layout.first_color
		if layout.color_count > 1:
			color_attribute += _fn_ran(layout.color_count) - 1
		var is_final: bool = x + building_width + 2 > screen_width - increment
		var visible_bounds: Rect2i = _visible_bounds(bounds, is_final)
		var window_counts: Vector2i = _build(bounds, visible_bounds, color_attribute, building_index)
		generated_buildings.append(visible_bounds)
		var occupied: Rect2i = visible_bounds.intersection(Rect2i(Vector2i.ZERO, destruction_image.get_size()))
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


## Horizontal position where a gorilla stands on a roof.
func stand_x(building: Rect2i, next_building: Rect2i) -> float:
	return float(building.position.x) + float(next_building.position.x - building.position.x) / 2.0


# Drawing steps for subclasses.

func _can_build() -> bool:
	return true


## Mask value for pixels outside every building. Alpha keeps overhanging tiles visible.
func _open_sky_mask() -> Color:
	return Color(0, 0, 0, 1)


func _fit_width(_x: int, width: int) -> int:
	return maxi(layout.minimum_width, width)


func _visible_bounds(bounds: Rect2i, _is_final: bool) -> Rect2i:
	return bounds


## Draw one building and return its source window columns and rows.
func _build(_bounds: Rect2i, _visible: Rect2i, _color_attribute: int, _building_index: int) -> Vector2i:
	return Vector2i.ZERO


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
		push_error("This skyline needs %s tiles on all three layers." % expected_tile_size)
		return false
	return true


func _setup_destruction_materials() -> void:
	destruction_texture = ImageTexture.create_from_image(destruction_image)
	var shared_material: ShaderMaterial = create_destruction_material()
	for layer: TileMapLayer in _generated_tile_layers:
		layer.material = shared_material


func create_destruction_material() -> ShaderMaterial:
	return _destruction_mask.create_material(global_transform.affine_inverse())


## Return the next FnRan(maximum) value so gorilla placement continues the source RNG stream.
func next_source_random(maximum: int) -> int:
	return _fn_ran(maximum)


## Terrain coordinates are in the generator's source space.
func contains_solid_at(point: Vector2) -> bool:
	return _destruction_mask.contains_solid_at(point)


func first_solid_on_segment(start: Vector2, end: Vector2) -> Variant:
	return _destruction_mask.first_solid_on_segment(start, end)


func clear_radius(center: Vector2, radius: float) -> void:
	_destruction_mask.clear_radius(center, radius)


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
