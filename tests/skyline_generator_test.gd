extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _snapshot(template: TileMapLayer) -> Dictionary:
	var result: Dictionary = {}
	for child: Node in template.get_children():
		var layer: TileMapLayer = child as TileMapLayer
		if layer == null:
			continue
		var cells: Dictionary = {}
		for cell: Vector2i in layer.get_used_cells():
			cells[cell] = layer.get_cell_atlas_coords(cell)
		result[layer.name] = {"position": layer.position, "scale": layer.scale, "cells": cells}
	return result


func _snapshot_layers(generator: BuildingSkylineGenerator) -> Array[Dictionary]:
	return [_snapshot(generator.building_fills), _snapshot(generator.outlines), _snapshot(generator.windows)]


func _fn_ran(rng: RandomNumberGenerator, maximum: int) -> int:
	return rng.randi_range(1, maximum)


func _expected_city(seed_value: int, is_ega: bool) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var slope: int = _fn_ran(rng, 6)
	var new_height: int = 15 if slope == 1 or slope >= 3 and slope <= 5 else 130
	var bottom_line: int = 335 if is_ega else 190
	var screen_width: int = 640 if is_ega else 320
	var height_increment: int = 10 if is_ega else 6
	var default_width: int = 37 if is_ega else 18
	var random_height: int = 120 if is_ega else 54
	var gorilla_height: int = 25 if is_ega else 12
	var horizontal_spacing: int = 10 if is_ega else 4
	var vertical_spacing: int = 15 if is_ega else 5
	if not is_ega:
		new_height = floori(float(new_height * 20) / 35.0)
	var buildings: Array[Rect2i] = []
	var height_bases: Array[int] = []
	var colors: Array[int] = []
	var window_counts: Array[Vector2i] = []
	var original_widths: Array[int] = []
	var window_colors: Array[Array] = []
	var x: int = 2
	while true:
		if slope == 1:
			new_height += height_increment
		elif slope == 2:
			new_height -= height_increment
		elif slope >= 3 and slope <= 5:
			new_height += 2 * height_increment if x <= (screen_width >> 1) else -2 * height_increment
		var width: int = _fn_ran(rng, default_width) + default_width
		if x + width > screen_width:
			width = screen_width - x - 2
		original_widths.append(width)
		var height: int = _fn_ran(rng, random_height) + new_height
		if height < height_increment:
			height = height_increment
		if bottom_line - height <= gorilla_height:
			height = gorilla_height - 5
		buildings.append(Rect2i(x, bottom_line - height, width + 1, height + 1))
		height_bases.append(new_height)
		colors.append(_fn_ran(rng, 3) + 4 if is_ega else 2)
		var color_columns: Array = []
		var columns: int = 0
		var rows: int = 0
		var window_x: int = x + 3
		while true:
			var color_rows: Array[int] = []
			var window_row: int = 0
			var source_i: int = height - 3
			while source_i >= 7:
				var roll: int = _fn_ran(rng, 4 if is_ega else 2)
				color_rows.append(3 if (roll == 1 if is_ega else roll == 2) else 4)
				window_row += 1
				source_i -= vertical_spacing
			color_columns.append(color_rows)
			rows = maxi(rows, window_row)
			columns += 1
			window_x += horizontal_spacing
			if window_x >= x + width - 3:
				break
		window_counts.append(Vector2i(columns, rows))
		window_colors.append(color_columns)
		x += width + 2
		if x > screen_width - height_increment:
			break
	var wind_value: int = _fn_ran(rng, 10) - 5
	if _fn_ran(rng, 3) == 1:
		if wind_value > 0:
			wind_value += _fn_ran(rng, 10)
		else:
			wind_value -= _fn_ran(rng, 10)
	return {"slope": slope, "buildings": buildings, "height_bases": height_bases, "colors": colors, "window_counts": window_counts, "wind": wind_value, "original_widths": original_widths, "window_colors": window_colors, "next_random": [_fn_ran(rng, 100000), _fn_ran(rng, 100000)]}


func _check_right_edge(generator: BuildingSkylineGenerator, expected: Dictionary, screen_width: int, spacing: int) -> bool:
	assert(generator.generated_buildings.size() == expected.buildings.size())
	for index: int in range(generator.generated_buildings.size()):
		var bounds: Rect2i = generator.generated_buildings[index]
		var source_bounds: Rect2i = expected.buildings[index]
		var final: bool = index == generator.generated_buildings.size() - 1
		assert(bounds.position == source_bounds.position and bounds.size.y == source_bounds.size.y)
		assert(bounds.size.x == (screen_width + spacing - bounds.position.x if final else source_bounds.size.x))
		var source_counts: Vector2i = expected.window_counts[index]
		var counts: Vector2i = generator.generated_window_counts[index]
		assert(counts.y == source_counts.y)
		assert(counts.x >= source_counts.x if final else counts.x == source_counts.x)
		var layer: TileMapLayer = generator.windows.get_node("BuildingWindows_%02d" % (index + 1))
		for column: int in range(source_counts.x):
			for row: int in range(source_counts.y):
				assert(layer.get_cell_atlas_coords(Vector2i(column, row)).x == expected.window_colors[index][column][row])
		if final:
			assert(bounds.end.x == screen_width + spacing)
			assert(layer.position.x + counts.x * spacing >= bounds.end.x)
			assert(layer.position.x + (counts.x - 1) * spacing < bounds.end.x)
			if counts.y > 0:
				for column: int in range(source_counts.x, counts.x):
					assert(layer.get_cell_source_id(Vector2i(column, 0)) == 0)
			for template: TileMapLayer in [generator.building_fills, generator.outlines]:
				var prefix: String = "BuildingFill" if template == generator.building_fills else "BuildingOutlineTop"
				var draw_layer: TileMapLayer = template.get_node("%s_%02d" % [prefix, index + 1])
				var columns: int = ceili(float(bounds.size.x + (2 if template == generator.outlines else 0)) / spacing)
				assert(draw_layer.position.x + draw_layer.scale.x * columns * spacing > screen_width)
	assert(generator.contains_solid_at(Vector2(screen_width - 1, generator.generated_buildings[-1].end.y - 1)))
	assert([generator.next_source_random(100000), generator.next_source_random(100000)] == expected.next_random)

	return true


func _check_destruction(generator: BuildingSkylineGenerator, size: Vector2i, radius: float) -> bool:
	generator.regenerate()
	assert(generator.destruction_image.get_size() == size)
	assert(not generator.contains_solid_at(Vector2(-1, 0)))
	assert(not generator.contains_solid_at(Vector2(0, 0)))
	var bounds: Rect2i = generator.generated_buildings[0]
	var center: Vector2i = bounds.position + Vector2i(8, 8)
	var before: Image = generator.destruction_image.duplicate()
	var snapshots: Array[Dictionary] = _snapshot_layers(generator)
	for template: TileMapLayer in [generator.building_fills, generator.outlines, generator.windows]:
		for child: Node in template.get_children():
			var material: ShaderMaterial = (child as TileMapLayer).material as ShaderMaterial
			assert(material != null and material.shader == generator.DESTRUCTION_SHADER)
			assert(material.get_shader_parameter("destruction_mask") == generator.destruction_texture)
	assert(generator.contains_solid_at(Vector2(center)))
	var roof_center: Vector2 = Vector2(bounds.position.x + 8.5, bounds.position.y + 0.5)
	assert(generator.first_solid_on_segment(roof_center - Vector2(0, 3.2), roof_center + Vector2(0, 2.8)) == roof_center)
	assert(generator.first_solid_on_segment(Vector2(-4, -4), Vector2(-1, -1)) == null)
	# A leftward segment ending on the building's exclusive right edge has not
	# entered it; the following segment must find the rightmost occupied pixel.
	generator.destruction_image.fill(Color(0, 0, 0, 1))
	generator.destruction_image.fill_rect(bounds, Color(1, 0, 0, 1))
	var edge_y: float = bounds.position.y + 8.5
	var right_edge: float = float(bounds.end.x)
	assert(generator.first_solid_on_segment(Vector2(right_edge + 2.0, edge_y), Vector2(right_edge, edge_y)) == null)
	assert(generator.first_solid_on_segment(Vector2(right_edge, edge_y), Vector2(right_edge - 2.0, edge_y)) == Vector2(right_edge - 0.5, edge_y))
	generator.destruction_image.copy_from(before)
	for template: TileMapLayer in [generator.building_fills, generator.outlines, generator.windows]:
		for child: Node in template.get_children():
			var layer: TileMapLayer = child as TileMapLayer
			var transform_to_source: Transform2D = generator.global_transform.affine_inverse()
			var material: ShaderMaterial = layer.material as ShaderMaterial
			assert(material.get_shader_parameter("source_origin") == transform_to_source.origin)
			assert(material.get_shader_parameter("source_axis_x") == transform_to_source.x)
			assert(material.get_shader_parameter("source_axis_y") == transform_to_source.y)
	generator.clear_radius(Vector2(center) + Vector2(0.5, 0.5), radius)
	var extent: int = ceili(radius) + 1
	var retained_adjacent: bool = false
	for y: int in range(maxi(0, center.y - extent), mini(size.y, center.y + extent + 1)):
		for x: int in range(maxi(0, center.x - extent), mini(size.x, center.x + extent + 1)):
			var pixel: Vector2i = Vector2i(x, y)
			var distance_squared: float = Vector2(pixel - center).length_squared()
			var erased: bool = distance_squared <= radius * radius
			var actual: Color = generator.destruction_image.get_pixelv(pixel)
			assert(actual == (Color(0, 0, 0, 0) if erased else before.get_pixelv(pixel)))
			if not erased and distance_squared <= (radius + 1.5) * (radius + 1.5) and before.get_pixelv(pixel).r > 0.5:
				retained_adjacent = true
	assert(not generator.contains_solid_at(Vector2(center)))
	assert(retained_adjacent)
	assert(snapshots == _snapshot_layers(generator))
	generator.regenerate()
	assert(generator.destruction_image.get_data() == before.get_data())
	assert(generator.contains_solid_at(Vector2(center)))

	return true


func _check_seeded_edges(generator: BuildingSkylineGenerator, is_ega: bool) -> bool:
	var screen_width: int = 640 if is_ega else 320
	var spacing: int = 10 if is_ega else 4
	var exercised_old_gap: bool = false
	for seed_value: int in range(100):
		generator.random_seed = seed_value
		generator.regenerate()
		var expected: Dictionary = _expected_city(seed_value, is_ega)
		assert(generator.wind == expected.wind)
		if not _check_right_edge(generator, expected, screen_width, spacing):
			return false
		if expected.buildings[-1].end.x < screen_width:
			exercised_old_gap = true
	assert(exercised_old_gap)

	return true


func _check_window_edges(generator: BuildingSkylineGenerator, spacing: int, vertical_spacing: int) -> bool:
	# Exercise widths immediately below, at, and above an exact-fit boundary.
	for offset: int in [-1, 0, 1]:
		generator.clear_skyline()
		var source_width: int = 6 + 2 * spacing + offset
		var bounds: Rect2i = Rect2i(20, 20, source_width + 1, 41)
		var counts: Vector2i = generator._create_building_layers(bounds, 5, 1, spacing, vertical_spacing)
		assert(counts.x == (2 if offset <= 0 else 3))
		var layer: TileMapLayer = generator.windows.get_node("BuildingWindows_01")
		var atlas: TileSetAtlasSource = layer.tile_set.get_source(0) as TileSetAtlasSource
		var image: Image = atlas.texture.get_image()
		var tile_size: Vector2i = layer.tile_set.tile_size
		for cell: Vector2i in layer.get_used_cells():
			var start_x: int = bounds.position.x + 3 + cell.x * spacing
			assert(start_x <= bounds.position.x + source_width - 3)
			var atlas_coords: Vector2i = layer.get_cell_atlas_coords(cell)
			for pixel_x: int in range(tile_size.x):
				for pixel_y: int in range(tile_size.y):
					if image.get_pixel(atlas_coords.x * tile_size.x + pixel_x, atlas_coords.y * tile_size.y + pixel_y).a > 0.0:
						assert(start_x + pixel_x < bounds.end.x)
	generator.clear_skyline()

	return true


func _check_cga_regression_seed(generator: BuildingSkylineGenerator) -> bool:
	generator.random_seed = 1815235169
	generator.regenerate()
	assert(generator.source_slope == 3 and generator.wind == 4)
	var bounds: Array[Rect2i] = [Rect2i(2, 146, 34, 45), Rect2i(37, 104, 25, 87), Rect2i(63, 120, 31, 71)]
	var counts: Array[Vector2i] = [Vector2i(7, 7), Vector2i(5, 16), Vector2i(6, 13)]
	var first_column_colors: Array[Array] = [[3, 4, 3, 3, 3, 3, 4], [3, 3, 3, 4, 4, 4, 4, 3, 4, 3, 3, 3, 3, 4, 4, 4], [4, 4, 3, 3, 4, 3, 4, 3, 4, 4, 4, 3, 4]]
	var right_margins: Array[int] = [5, 4, 6]
	for index: int in range(3):
		assert(generator.generated_buildings[index] == bounds[index])
		assert(generator.generated_window_counts[index] == counts[index])
		var layer: TileMapLayer = generator.windows.get_node("BuildingWindows_%02d" % (index + 1))
		assert(layer.position == Vector2(bounds[index].position + Vector2i(3, 3)))
		assert(layer.scale == Vector2.ONE and layer.tile_set.tile_size == Vector2i(4, 5))
		assert(layer.get_used_cells().size() == counts[index].x * counts[index].y)
		for column: int in range(counts[index].x):
			for row: int in range(counts[index].y):
				assert(layer.get_cell_atlas_coords(Vector2i(column, row)).x in [3, 4])
		for row: int in range(counts[index].y):
			assert(layer.get_cell_atlas_coords(Vector2i(0, row)).x == first_column_colors[index][row])
		var last_start: int = bounds[index].position.x + 3 + (counts[index].x - 1) * 4
		assert(bounds[index].end.x - 1 - (last_start + 1) == right_margins[index])
		assert(layer.get_cell_source_id(Vector2i(counts[index].x, 0)) == -1)
	assert([generator.next_source_random(100000), generator.next_source_random(100000)] == [91401, 26062])

	return true


func _check_ega(prototype: Node) -> bool:
	var world: Node2D = prototype.get_node("GameViewportContainer/GameViewport/GameWorld")
	var generator: BuildingSkylineGenerator = world as BuildingSkylineGenerator
	assert(generator != null)
	var ega_texture: Texture2D = load("res://assets/gorilla-bas-extract/textures/building-window-ega-sheet.png") as Texture2D
	var ega_atlas: Image = ega_texture.get_image()
	assert(ega_atlas.get_pixel(0, 0).to_rgba32() == Color8(170, 170, 170).to_rgba32())
	assert(ega_atlas.get_pixel(10, 0).to_rgba32() == Color8(170, 0, 0).to_rgba32())
	assert(ega_atlas.get_pixel(20, 0).to_rgba32() == Color8(0, 170, 170).to_rgba32())
	assert(ega_atlas.get_pixel(30, 0).to_rgba32() == Color8(85, 85, 85).to_rgba32())
	assert(ega_atlas.get_pixel(40, 0).to_rgba32() == Color8(255, 255, 85).to_rgba32())
	var fills: TileMapLayer = generator.building_fills
	var outlines: TileMapLayer = generator.outlines
	var windows: TileMapLayer = generator.windows
	assert(fills.tile_set.tile_size == Vector2i(10, 15))
	assert(fills.get_used_cells().is_empty())
	assert(outlines.get_used_cells().is_empty())
	assert(windows.get_used_cells().is_empty())
	assert(generator.generated_buildings.size() >= 4)
	assert(generator.generate_action.is_valid())
	assert(generator.source_slope in range(1, 7))
	generator.regenerate()
	var expected: Dictionary = _expected_city(generator.random_seed, true)
	assert(generator.source_slope == expected.slope)
	assert(generator.source_height_bases == expected.height_bases)
	assert(generator.source_color_attributes == expected.colors)
	assert(generator.wind == expected.wind)
	if not _check_right_edge(generator, expected, 640, 10):
		return false
	var viewport: SubViewport = prototype.get_node("GameViewportContainer/GameViewport")
	assert(viewport.size.x == 640 and viewport.is_ancestor_of(generator))
	assert(generator.wind >= -15 and generator.wind <= 15)
	assert(generator.source_color_attributes.all(func(value: int) -> bool: return value in [5, 6, 7]))
	assert(generator.source_color_attributes.size() == generator.generated_buildings.size())
	assert(generator.generated_window_counts.size() == generator.generated_buildings.size())
	for index: int in range(generator.generated_buildings.size()):
		var bounds: Rect2i = generator.generated_buildings[index]
		assert(bounds.position.x >= 2)
		assert(bounds.position.y + bounds.size.y - 1 == 335)
		assert(bounds.size.y >= 11)
		if index > 0:
			var previous: Rect2i = generator.generated_buildings[index - 1]
			assert(bounds.position.x == previous.position.x + previous.size.x + 1)
		var fill_layer: TileMapLayer = fills.get_node("BuildingFill_%02d" % (index + 1))
		assert(fill_layer.position == Vector2(bounds.position))
		var fill_grid_size: Vector2 = Vector2(
			ceili(float(bounds.size.x) / 10.0) * 10.0,
			ceili(float(bounds.size.y) / 15.0) * 15.0
		)
		assert((fill_layer.scale * fill_grid_size).is_equal_approx(Vector2(bounds.size)))
		var expected_color_column: int = generator.source_color_attributes[index] - 5
		for cell: Vector2i in fill_layer.get_used_cells():
			assert(fill_layer.get_cell_atlas_coords(cell).x == expected_color_column)
		var window_layer: TileMapLayer = windows.get_node("BuildingWindows_%02d" % (index + 1))
		assert(window_layer.position == Vector2(bounds.position + Vector2i(3, 3)))
		var counts: Vector2i = generator.generated_window_counts[index]
		assert(window_layer.get_used_cells().size() == counts.x * counts.y)
		for cell: Vector2i in window_layer.get_used_cells():
			assert(window_layer.get_cell_atlas_coords(cell).x in [3, 4])
		var outline_top: TileMapLayer = outlines.get_node("BuildingOutlineTop_%02d" % (index + 1))
		assert(outline_top.position == Vector2(bounds.position - Vector2i.ONE))
		var outer_size: Vector2 = Vector2(bounds.size + Vector2i(2, 2))
		var outline_grid_size: Vector2 = Vector2(
			ceili(outer_size.x / 10.0) * 10.0,
			ceili(outer_size.y / 15.0) * 15.0
		)
		assert((outline_top.scale * outline_grid_size).is_equal_approx(outer_size))

	var first_layout: Array[Dictionary] = _snapshot_layers(generator)
	var original_wind: int = generator.wind
	var original_slope: int = generator.source_slope
	generator.generate_action.call()
	assert(first_layout == _snapshot_layers(generator))
	assert(generator.wind == original_wind and generator.source_slope == original_slope)
	generator.regenerate()
	assert(first_layout == _snapshot_layers(generator))
	generator.random_seed += 1
	generator.regenerate()
	assert(first_layout != _snapshot_layers(generator))
	var solid_point: Vector2 = Vector2(generator.generated_buildings[0].position) + Vector2(8.0, 8.0)
	assert(generator.contains_solid_at(solid_point))
	generator.clear_radius(solid_point, 21.0)
	assert(not generator.contains_solid_at(solid_point))
	generator.clear_skyline()
	assert(fills.get_children().is_empty() and outlines.get_children().is_empty() and windows.get_children().is_empty())
	assert(generator.generated_buildings.is_empty())
	if not _check_destruction(generator, Vector2i(640, 350), 10.5):
		return false
	if not _check_window_edges(generator, 10, 15):
		return false
	if not _check_seeded_edges(generator, true):
		return false

	return true


func _check_cga_prototype(cga_prototype: Node) -> bool:
	var cga_viewport: SubViewport = cga_prototype.get_node("GameViewportContainer/GameViewport")
	assert(cga_viewport.size.x == 320)
	assert(cga_viewport.is_ancestor_of(cga_prototype.get_node("GameViewportContainer/GameViewport/GameWorld")))
	return true


func _check_cga_generator(cga_scene: Node2D) -> bool:
	var cga_generator: BuildingSkylineGenerator = BuildingSkylineGenerator.new()
	cga_generator.source_mode = 0
	cga_generator.random_seed = 8831
	cga_generator.building_fills = cga_scene.get_node("BuildingFills") as TileMapLayer
	cga_generator.outlines = cga_scene.get_node("Outlines") as TileMapLayer
	cga_generator.windows = cga_scene.get_node("Windows") as TileMapLayer
	cga_scene.add_child(cga_generator)
	root.add_child(cga_scene)
	cga_generator.regenerate()
	assert(cga_generator.generated_buildings.size() >= 4)
	var expected_cga: Dictionary = _expected_city(cga_generator.random_seed, false)
	assert(cga_generator.source_height_bases == expected_cga.height_bases)
	assert(cga_generator.wind == expected_cga.wind)
	if not _check_right_edge(cga_generator, expected_cga, 320, 4):
		return false
	assert(cga_generator.source_color_attributes.all(func(value: int) -> bool: return value == 2))
	assert(cga_generator.generated_buildings[-1].position.y + cga_generator.generated_buildings[-1].size.y - 1 == 190)
	assert(cga_generator.building_fills.get_node("BuildingFill_01").tile_set.tile_size == Vector2i(4, 5))
	if not _check_destruction(cga_generator, Vector2i(320, 200), 5.25):
		return false
	if not _check_cga_regression_seed(cga_generator):
		return false
	if not _check_seeded_edges(cga_generator, false):
		return false
	if not _check_window_edges(cga_generator, 4, 5):
		return false
	return true


func _run() -> void:
	var scene: PackedScene = load("res://scenes/prototype/prototype_EGA.tscn")
	var prototype: Node = scene.instantiate()
	root.add_child(prototype)
	var passed: bool = _check_ega(prototype)
	if passed:
		var cga_prototype: Node = (load("res://scenes/prototype/prototype_CGA.tscn") as PackedScene).instantiate()
		passed = _check_cga_prototype(cga_prototype)
		cga_prototype.free()
	var cga_scene: Node2D = null
	if passed:
		cga_scene = (load("res://scenes/skyline/skyline-cga.tscn") as PackedScene).instantiate() as Node2D
		passed = _check_cga_generator(cga_scene)
	if cga_scene != null:
		cga_scene.free()
	prototype.queue_free()
	if passed:
		print("Source-faithful TileMap skyline checks passed")
	quit(0 if passed else 1)
