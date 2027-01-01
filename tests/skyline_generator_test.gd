extends GdUnitTestSuite


func test_two_worlds_do_not_share_craters() -> void:
	var packed := load("res://tests/fixtures/ega_world.tscn") as PackedScene
	var first := packed.instantiate() as BuildingSkylineGenerator
	var second := packed.instantiate() as BuildingSkylineGenerator
	get_tree().root.add_child(first)
	get_tree().root.add_child(second)
	first.position = Vector2(23, 17)
	first.scale = Vector2(2, 1.5)
	first.regenerate()
	second.regenerate()
	assert(first.destruction_image != second.destruction_image)
	assert(first.destruction_texture != second.destruction_texture)
	var a := first.create_destruction_material()
	var b := second.create_destruction_material()
	assert(a != b and a.get_shader_parameter("destruction_mask") == first.destruction_texture)
	assert(b.get_shader_parameter("destruction_mask") == second.destruction_texture)
	assert(a.get_shader_parameter("source_origin").is_equal_approx(first.global_transform.affine_inverse().origin))
	var point := Vector2(first.generated_buildings[0].get_center())
	assert(first.contains_solid_at(point) and second.contains_solid_at(point))
	first.clear_radius(point, 5.0)
	assert(not first.contains_solid_at(point) and second.contains_solid_at(point))
	first.regenerate()
	assert(first.destruction_texture != b.get_shader_parameter("destruction_mask"))
	assert(second.contains_solid_at(point))
	first.free()
	second.free()


func test_ega_window_sheet_colors() -> void:
	var ega_texture: Texture2D = load("res://modes/classic/ega/art/building-window-ega-sheet.png") as Texture2D
	var ega_atlas: Image = ega_texture.get_image()
	assert(ega_atlas.get_pixel(0, 0).to_rgba32() == Color8(170, 170, 170).to_rgba32())
	assert(ega_atlas.get_pixel(10, 0).to_rgba32() == Color8(170, 0, 0).to_rgba32())
	assert(ega_atlas.get_pixel(20, 0).to_rgba32() == Color8(0, 170, 170).to_rgba32())
	assert(ega_atlas.get_pixel(30, 0).to_rgba32() == Color8(85, 85, 85).to_rgba32())
	assert(ega_atlas.get_pixel(40, 0).to_rgba32() == Color8(255, 255, 85).to_rgba32())


func test_ega_city_matches_the_original() -> void:
	var generator := _ega_generator()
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
	assert_bool(_check_right_edge(generator, expected, 640, 10)).is_true()
	var viewport: SubViewport = generator.get_parent()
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


func test_ega_seed_repeats_the_city() -> void:
	var generator := _ega_generator()
	generator.regenerate()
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


func test_ega_craters_and_clearing() -> void:
	var generator := _ega_generator()
	generator.regenerate()
	var solid_point: Vector2 = Vector2(generator.generated_buildings[0].position) + Vector2(8.0, 8.0)
	assert(generator.contains_solid_at(solid_point))
	generator.clear_radius(solid_point, 21.0)
	assert(not generator.contains_solid_at(solid_point))
	generator.clear_skyline()
	assert(generator.building_fills.get_children().is_empty() and generator.outlines.get_children().is_empty() and generator.windows.get_children().is_empty())
	assert(generator.generated_buildings.is_empty())


func test_ega_destruction() -> void:
	var generator := _ega_generator()
	assert_bool(_check_destruction(generator, Vector2i(640, 350), 10.5)).is_true()


func test_ega_window_edges() -> void:
	var generator := _ega_generator()
	assert_bool(_check_window_edges(generator, 10, 15)).is_true()


func test_ega_seeded_edges() -> void:
	var generator := _ega_generator()
	assert_bool(_check_seeded_edges(generator, true)).is_true()


func test_cga_world_is_in_its_viewport() -> void:
	var cga_prototype: Node = auto_free(load("res://modes/classic/cga/prototype_CGA.tscn").instantiate())
	get_tree().root.add_child(cga_prototype)
	var cga_viewport: SubViewport = cga_prototype.get_node("GameViewportContainer/GameViewport")
	assert(cga_viewport.size.x == 320)
	assert(cga_viewport.is_ancestor_of(cga_prototype.get_node("GameViewportContainer/GameViewport/GameWorld")))


func test_cga_city_matches_the_original() -> void:
	var generator := _cga_generator()
	generator.regenerate()
	assert(generator.generated_buildings.size() >= 4)
	var expected_cga: Dictionary = _expected_city(generator.random_seed, false)
	assert(generator.source_height_bases == expected_cga.height_bases)
	assert(generator.wind == expected_cga.wind)
	assert_bool(_check_right_edge(generator, expected_cga, 320, 4)).is_true()
	assert(generator.source_color_attributes.all(func(value: int) -> bool: return value == 2))
	assert(generator.generated_buildings[-1].position.y + generator.generated_buildings[-1].size.y - 1 == 190)
	assert(generator.building_fills.get_node("BuildingFill_01").tile_set.tile_size == Vector2i(4, 5))


func test_cga_destruction() -> void:
	var generator := _cga_generator()
	assert_bool(_check_destruction(generator, Vector2i(320, 200), 5.25)).is_true()


func test_cga_known_city() -> void:
	var generator := _cga_generator()
	assert_bool(_check_cga_regression_seed(generator)).is_true()


func test_cga_seeded_edges() -> void:
	var generator := _cga_generator()
	assert_bool(_check_seeded_edges(generator, false)).is_true()


func test_cga_window_edges() -> void:
	var generator := _cga_generator()
	assert_bool(_check_window_edges(generator, 4, 5)).is_true()


func test_8bit_atlas_matches_its_manifest() -> void:
	var generator := _8bit_generator()
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modes/8bit/art/nes-atlas.json"))
	var atlas_source: TileSetAtlasSource = generator.building_fills.tile_set.get_source(0) as TileSetAtlasSource
	assert(atlas_source.texture.resource_path == "res://modes/8bit/art/nes-atlas.svg")
	for family: String in ["teal", "brick", "blue"]:
		for part: String in ["fill", "roof", "edge_l", "edge_r", "corner_l", "corner_r", "window_small", "window_wide", "window_small_dark", "window_wide_dark", "door", "chimney"]:
			var sprite: Dictionary = manifest.sprites[family + "_" + part]
			var tiles: Array = sprite.tiles
			var pixels: Array = sprite.px
			for j: int in range(4):
				assert(int(pixels[j]) == int(tiles[j]) * 8)
			for y: int in range(int(tiles[3])):
				for x: int in range(int(tiles[2])):
					assert(atlas_source.has_tile(Vector2i(int(tiles[0]) + x, int(tiles[1]) + y)))


func test_8bit_cities_have_varied_facades() -> void:
	var generator := _8bit_generator()
	assert(generator is ApartmentSkyline and generator.building_fills.tile_set.tile_size == Vector2i(8, 8))
	var families: Dictionary = {}
	var found_small: bool = false
	var found_wide: bool = false
	var drain_positions: Dictionary = {}
	var entrances: Dictionary = {}
	var single_frontages := {}
	var size_sequences: Dictionary = {}
	var gap_sizes: Dictionary = {}
	for seed_value: int in range(30):
		var skyline_layouts: Dictionary = {}
		generator.random_seed = seed_value
		generator.regenerate()
		var expected: Dictionary = _expected_city(seed_value, true, true)
		assert(generator.source_slope == expected.slope and generator.source_height_bases == expected.height_bases)
		assert(generator.source_color_attributes == expected.colors and generator.wind == expected.wind)
		assert(generator.destruction_image.get_size() == Vector2i(1280, 480))
		assert(not generator.contains_solid_at(Vector2(1280, 465)))
		assert(not generator.contains_solid_at(Vector2(-1, 465)))
		for i: int in range(generator.generated_buildings.size()):
			var bounds: Rect2i = generator.generated_buildings[i]
			var source_bounds: Rect2i = expected.buildings[i]
			assert(bounds.position.x % 8 == 0 and bounds.position.y % 8 == 0 and bounds.size.x % 8 == 0)
			assert(bounds.size.x >= 128, "8-bit buildings must leave room for repeated high-rise window layouts and facade details")
			assert(bounds.position.y == roundi(float(source_bounds.position.y + 130) / 8.0) * 8)
			assert(bounds.end.y == 466)
			assert(bounds.position.x == (0 if i == 0 else generator.generated_buildings[i - 1].end.x))
			if i == generator.generated_buildings.size() - 1:
				assert(bounds.end.x >= 1288 and generator.contains_solid_at(Vector2(1279, 465)))
			var family: int = generator.source_color_attributes[i] - 5
			families[family] = true
			var fill: TileMapLayer = generator.building_fills.get_node("BuildingFill_%02d" % (i + 1))
			assert(fill.owner == generator and fill.position == Vector2(bounds.position))
			for template: TileMapLayer in [generator.building_fills, generator.outlines, generator.windows]:
				var layer: TileMapLayer = template.get_child(i) as TileMapLayer
				assert(layer.scale == Vector2.ONE and layer.position == Vector2(bounds.position))
			assert(generator.destruction_image.get_pixel(bounds.position.x, bounds.position.y - 1).a == 0.0)
			for cell: Vector2i in fill.get_used_cells():
				assert(fill.get_cell_atlas_coords(cell) == Vector2i(0, family * 2))
			var detail: TileMapLayer = generator.windows.get_node("BuildingWindows_%02d" % (i + 1))
			assert(detail.owner == generator)
			var columns: int = bounds.size.x / 8
			var rows: int = ceili(float(bounds.size.y) / 8.0)
			var drains: Array[int] = []
			for x: int in range(columns):
				if detail.get_cell_atlas_coords(Vector2i(x, 0)).x == 14:
					drains.append(x)
			if columns >= 22:
				assert(drains.size() == 2)
				if drains == [1, columns - 2]:
					drain_positions["paired"] = true
				else:
					assert(drains[0] == 1 or drains[1] == columns - 2)
					var interior := drains[1] if drains[0] == 1 else drains[0]
					assert(absi(interior - columns / 2) <= 2)
					drain_positions["paired_middle"] = true
			else:
				assert(drains.size() == 1)
				if drains[0] in [1, columns - 2]:
					drain_positions["left" if drains[0] == 1 else "right"] = true
				else:
					assert(absi(drains[0] - columns / 2) <= 2)
					drain_positions["middle"] = true
			var edge: TileMapLayer = generator.outlines.get_node("BuildingOutline_%02d" % (i + 1))
			assert(edge.get_cell_atlas_coords(Vector2i(0, 0)) == Vector2i(5, family * 2))
			assert(edge.get_cell_atlas_coords(Vector2i(columns - 1, 0)) == Vector2i(6, family * 2))
			for drain_x: int in drains:
				for y: int in range(rows):
					assert(detail.get_cell_atlas_coords(Vector2i(drain_x, y)) == Vector2i(14, family * 2 + (0 if y == 0 else 1)))
			var doors: Array[int] = []
			var start := 2 if columns >= 22 or (seed_value + i + 1) % 2 == 0 else 1
			var span := columns - (4 if columns >= 22 else 3)
			var possible := [start, start + span - 1]
			if columns % 2 == 1:
				possible.insert(1, columns / 2)
			var entrance: int = possible[(seed_value * 2 + i + 1) % possible.size()]
			assert(entrance in [start, start + span - 1] or 2 * entrance + 1 == columns)
			var expected_windows := {}
			entrances[signi(entrance - columns / 2)] = true
			var units: Array[int] = []
			for x: int in range(columns):
				if detail.get_cell_atlas_coords(Vector2i(x, rows - 2)).x != 13:
					continue
				doors.append(x)
				for drain_x: int in drains:
					assert(drain_x in [1, columns - 2] or absi(x - drain_x) > 1)
				assert(detail.get_cell_atlas_coords(Vector2i(x, rows - 1)) == Vector2i(13, family * 2 + 1))
			assert(doors.has(entrance) and doors.size() >= 2)
			for x: int in doors:
				if x == entrance:
					continue
				if doors.size() == 2:
					var window_count := 0
					for state: Dictionary in generator._window_light_states:
						if state.layer != detail or state.y != rows - 3:
							continue
						assert(state.wide, "Single units must have only wide windows")
						assert(state.x >= x + 2 if entrance < x else state.x <= x - 3)
						assert(detail.get_cell_atlas_coords(Vector2i(state.x, rows - 3)).x in [8, 11])
						assert(detail.get_cell_atlas_coords(Vector2i(state.x + 1, rows - 3)).x in [9, 12])
						expected_windows[state.x] = true
						window_count += 1
					assert(window_count == 1 if columns < 19 else window_count >= 2)
					single_frontages[window_count] = true
					units.append(x if entrance < x else x - 3 * window_count)
					continue
				var mirrored := columns >= 19 and x < entrance
				var wide_x := x + 2 if mirrored else x - 3
				units.append(x - 2 if mirrored else x - 3)
				assert(absi(x - entrance) >= 2)
				assert(detail.get_cell_atlas_coords(Vector2i(wide_x, rows - 3)).x in [8, 11])
				assert(detail.get_cell_atlas_coords(Vector2i(wide_x + 1, rows - 3)).x in [9, 12])
				expected_windows[wide_x] = true
				if columns >= 19:
					var small_x := x - 2 if mirrored else x + 2
					assert(detail.get_cell_atlas_coords(Vector2i(small_x, rows - 3)).x in [7, 10])
					assert(absi(small_x - entrance) > absi(x - entrance))
					expected_windows[small_x] = false
			var width := 6 if columns >= 19 else 4
			var count := (span + 1) / (width + 1)
			var conflicts := 0
			for bay: int in range(count):
				var left := start + bay * ((span - width) / (count - 1))
				if entrance >= left - 1 and entrance <= left + width:
					conflicts += 1
			assert(units.size() == count - conflicts)
			var first := start + (2 if entrance == start else 0)
			var end := start + span - (2 if entrance == start + span - 1 else 0)
			if units.size() == 1:
				width = 1 + 3 * expected_windows.size()
			var left_margin := units[0] - first
			var right_margin := end - (units[-1] + width)
			assert(left_margin >= 0 and right_margin >= 0)
			assert(absi(left_margin - right_margin) <= 1, "Street units should be balanced")
			for index: int in range(1, units.size()):
				assert(units[index] - units[index - 1] > width)
			for state: Dictionary in generator._window_light_states:
				if state.layer == detail and state.y == rows - 3:
					assert(expected_windows.get(state.x) == state.wide, "Orphan street window")
			assert(bounds.position.y + (rows - 1) * 8 <= 465 and bounds.position.y + rows * 8 > 465)
			var mask_x: int = mini(bounds.position.x + doors[0] * 8, 1279)
			assert(generator.destruction_image.get_pixel(mask_x, 465).a == 1.0)
			assert(generator.destruction_image.get_pixel(mask_x, 466).a == 0.0)
			for cell: Vector2i in detail.get_used_cells():
				var atlas: Vector2i = detail.get_cell_atlas_coords(cell)
				assert(atlas.y in [family * 2, family * 2 + 1])
				assert(cell.x * 8 + 8 <= bounds.size.x and cell.y < rows)
				if atlas.x not in [13, 14]:
					assert(cell.x not in drains and not (cell.x in doors and cell.y >= rows - 2))
				found_small = found_small or atlas.x in [7, 10]
				found_wide = found_wide or atlas.x in [8, 11]
			for state: Dictionary in generator._window_light_states:
				if state.layer != detail:
					continue
				var window_rect := Rect2i(int(state.x), int(state.y), 2 if bool(state.wide) else 1, 2)
				for drain_x: int in drains:
					assert(drain_x < window_rect.position.x or drain_x >= window_rect.end.x)
				assert(window_rect.end.y * 8 < bounds.size.y, "The entire sill needs visible wall beneath it")
				for door_x: int in doors:
					assert(not window_rect.intersects(Rect2i(door_x - 1, rows - 3, 3, 4)))
			var repeated_layout: Array[Vector2i] = []
			for floor_y: int in range(2, rows - 5, 3):
				var floor_layout: Array[Vector2i] = []
				for cell_x: int in range(columns):
					var floor_atlas: Vector2i = detail.get_cell_atlas_coords(Vector2i(cell_x, floor_y))
					if floor_atlas.y == family * 2 and floor_atlas.x in [7, 8, 10, 11]:
						floor_layout.append(Vector2i(cell_x, 1 if floor_atlas.x in [8, 11] else 0))
				if repeated_layout.is_empty():
					repeated_layout = floor_layout
				else:
					assert(floor_layout == repeated_layout)
			if rows <= 7:
				continue
			assert(not repeated_layout.is_empty())
			assert(repeated_layout[0].x <= 4 and repeated_layout[-1].x + repeated_layout[-1].y + 1 >= columns - 5)
			var size_sequence: String = ""
			for window: Vector2i in repeated_layout:
				size_sequence += str(window.y)
			var repeats := false
			for length: int in range(1, 4):
				if size_sequence.length() >= length * 2 and size_sequence == size_sequence.left(length).repeat(size_sequence.length() / length):
					repeats = true
			assert(repeats, size_sequence)
			size_sequences[size_sequence] = true
			for layout_index: int in range(1, repeated_layout.size()):
				var previous: Vector2i = repeated_layout[layout_index - 1]
				var current: Vector2i = repeated_layout[layout_index]
				gap_sizes[current.x - previous.x - (2 if previous.y == 1 else 1)] = true
				assert(current.x >= previous.x + (2 if previous.y == 1 else 1))
			var signature: String = str(repeated_layout)
			assert(not skyline_layouts.has(signature))
			skyline_layouts[signature] = true

		var snapshot: Array[Dictionary] = _snapshot_layers(generator)
		assert([generator.next_source_random(100000), generator.next_source_random(100000)] == expected.next_random)
		generator.regenerate()
		assert(snapshot == _snapshot_layers(generator))
	assert(size_sequences.size() > 5 and gap_sizes.has(1) and gap_sizes.has(2))
	assert(families.size() == 3 and found_small and found_wide)
	assert(drain_positions.size() == 5)
	assert(entrances.size() == 3)
	assert(single_frontages.has_all([1, 2, 3]))
	assert(size_sequences.has("100100100"))
	var all_small := false
	var all_wide := false
	for sequence: String in size_sequences:
		all_small = all_small or not sequence.contains("1")
		all_wide = all_wide or not sequence.contains("0")
	assert(all_small and all_wide)


func test_8bit_windows_switch_one_at_a_time() -> void:
	var generator := _8bit_generator()
	generator.random_seed = 0
	generator.regenerate()
	var snapshot := _snapshot_layers(generator)
	for second: int in range(1, 121):
		var before: Array[bool] = []
		for window: Dictionary in generator._window_light_states:
			before.append(window.lit)
		assert(before.has(true) and before.has(false))
		generator.advance_window_lighting(1.0)
		var changes := 0
		for index: int in range(before.size()):
			if before[index] != generator._window_light_states[index].lit:
				changes += 1
		assert(changes == (1 if second % 5 == 0 else 0))
	assert(snapshot != _snapshot_layers(generator), "Window tile visuals should change during play")
	generator.regenerate()
	assert(snapshot == _snapshot_layers(generator))


func _ega_generator() -> BuildingSkylineGenerator:
	var prototype: Node = auto_free(load("res://modes/classic/ega/prototype_EGA.tscn").instantiate())
	get_tree().root.add_child(prototype)
	var generator := prototype.get_node("GameViewportContainer/GameViewport/GameWorld") as BuildingSkylineGenerator
	assert(generator != null)
	return generator


func _cga_generator() -> ClassicSkyline:
	var cga_scene: Node2D = auto_free(load("res://tests/fixtures/skyline-cga.tscn").instantiate())
	var cga_generator := ClassicSkyline.new()
	cga_generator.layout = load("res://modes/classic/cga/world_layout.tres")
	cga_generator.random_seed = 8831
	cga_generator.building_fills = cga_scene.get_node("BuildingFills") as TileMapLayer
	cga_generator.outlines = cga_scene.get_node("Outlines") as TileMapLayer
	cga_generator.windows = cga_scene.get_node("Windows") as TileMapLayer
	cga_scene.add_child(cga_generator)
	get_tree().root.add_child(cga_scene)
	return cga_generator


func _8bit_generator() -> BuildingSkylineGenerator:
	var scene: Node = auto_free(load("res://tests/fixtures/skyline-8bit.tscn").instantiate())
	get_tree().root.add_child(scene)
	var generator: BuildingSkylineGenerator = scene as BuildingSkylineGenerator
	assert(generator != null and generator.name == "GameWorld")
	assert(scene.find_children("*", "SubViewport", true, false).is_empty())
	assert(scene.find_children("*", "SubViewportContainer", true, false).is_empty())
	return generator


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


func _expected_city(seed_value: int, is_ega: bool, is_8bit: bool = false) -> Dictionary:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var slope: int = _fn_ran(rng, 6)
	var new_height: int = 15 if slope == 1 or slope >= 3 and slope <= 5 else 130
	var bottom_line: int = 335 if is_ega else 190
	var screen_width: int = 1280 if is_8bit else (640 if is_ega else 320)
	var height_increment: int = 10 if is_ega else 6
	var default_width: int = 96 if is_8bit else (37 if is_ega else 18)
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
		if is_8bit:
			width = maxi(128, width)
		elif x + width > screen_width:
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
		var counts: Vector2i = (generator as ClassicSkyline)._create_building_layers(bounds, 5, 1, spacing, vertical_spacing)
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
