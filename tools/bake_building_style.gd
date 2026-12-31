extends SceneTree

## Usage: --script res://tools/bake_building_style.gd -- OUTPUT.tres COLUMNS ROWS [COLUMNS ROWS ...]
## Produces a separate style; procedural fallback covers all other dimensions.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3 or args.size() % 2 != 1 or not args[0].begins_with("res://") or not args[0].ends_with(".tres"):
		push_error("Expected a res:// output .tres and one or more column/row pairs")
		quit(1)
		return
	var style: BuildingStyle = load("res://resources/skyline/default_building_style.tres").duplicate(true)
	style.layer_templates.clear()
	var tiles: TileSet = load("res://assets/8bit/tilemaps/skyline-8bit.tres")
	for i in range(1, args.size(), 2):
		if not args[i].is_valid_int() or not args[i + 1].is_valid_int() or int(args[i]) < 2 or int(args[i + 1]) < 1:
			push_error("Facade dimensions must be integers with at least two columns and one row")
			quit(1)
			return
		var columns := int(args[i])
		var rows := int(args[i + 1])
		for family_row in [0, 2, 4]:
			if style.find_template(columns, rows, family_row) != null:
				continue
			var fill := TileMapLayer.new()
			var edge := TileMapLayer.new()
			fill.tile_set = tiles
			edge.tile_set = tiles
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
	var error := ResourceSaver.save(style, args[0])
	if error != OK:
		push_error("Could not save building style: %s" % error_string(error))
		quit(1)
		return
	print("Baked %d facade templates to %s" % [style.layer_templates.size(), args[0]])
	quit()
