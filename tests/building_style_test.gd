extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _snapshot(generator: BuildingSkylineGenerator) -> Array:
	var result: Array = []
	for parent: TileMapLayer in [generator.building_fills, generator.outlines, generator.windows]:
		for layer: TileMapLayer in parent.get_children():
			result.append(layer.tile_map_data)
	return result

func _run() -> void:
	var packed: PackedScene = load("res://scenes/skyline/skyline-8bit.tscn")
	var baseline: BuildingSkylineGenerator = packed.instantiate()
	var baked: BuildingSkylineGenerator = packed.instantiate()
	root.add_child(baseline)
	root.add_child(baked)
	var style: BuildingStyle = load("res://resources/skyline/default_building_style.tres").duplicate(true)
	baked.building_style = style
	for seed_value in [0, 1, 12345, 987654]:
		baseline.random_seed = seed_value
		baked.random_seed = seed_value
		baseline.regenerate()
		for i in baseline.generated_buildings.size():
			var bounds: Rect2i = baseline.generated_buildings[i]
			var columns := ceili(float(bounds.size.x) / 8.0)
			var rows := ceili(float(bounds.size.y) / 8.0)
			var family_row: int = (baseline.source_color_attributes[i] - 5) * 2
			if style.find_template(columns, rows, family_row) != null:
				continue
			var fill := TileMapLayer.new()
			var edge := TileMapLayer.new()
			fill.tile_set = baseline.building_fills.tile_set
			edge.tile_set = baseline.outlines.tile_set
			BuildingSkylineGenerator.populate_8bit_facade(fill, edge, columns, rows, family_row)
			var template := SkylineBuildingLayerTemplate.new()
			template.columns = columns
			template.rows = rows
			template.family_row = family_row
			template.fill_cells = fill.tile_map_data
			template.outline_cells = edge.tile_map_data
			style.layer_templates.append(template)
			fill.free()
			edge.free()
		baked.regenerate()
		if _snapshot(baseline) != _snapshot(baked) or baseline.wind != baked.wind or baseline.next_source_random(1000) != baked.next_source_random(1000):
			push_error("Baked facade differs for seed %d" % seed_value)
			quit(1)
			return
		baseline.advance_window_lighting(5.0)
		baked.advance_window_lighting(5.0)
		var point := Vector2(baseline.generated_buildings[0].get_center())
		baseline.clear_radius(point, 8.0)
		baked.clear_radius(point, 8.0)
		if _snapshot(baseline) != _snapshot(baked) or baseline.destruction_image.get_data() != baked.destruction_image.get_data():
			push_error("Lighting or destruction differs for seed %d" % seed_value)
			quit(1)
			return
	baseline.free()
	baked.free()
	print("Building style baked/procedural parity passed")
	quit()
