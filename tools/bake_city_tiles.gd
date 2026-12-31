extends SceneTree

const Phase = preload("res://scripts/rivals/city_phase.gd")
const OUTPUT := "res://assets/city_tiles/"
const CITIES := ["neon", "glassgarden", "ember", "polar"]
const LIGHT := ["dawn", "day", "dusk", "night"]


func _initialize() -> void:
	_bake_sheet("neon/signs16", "signs", 16)
	_bake_sheet("neon/rain8", "roof_edges", 8)
	for city in CITIES:
		var maps: String = "neon/maps" if city == "neon" else "biomes/" + city
		var layouts: Array = load("res://assets/" + maps + ".gd").LAYERS
		for i in 4:
			var sheet: String = "neon/" + LIGHT[i] + "32" if city == "neon" else "biomes/" + city + str(i)
			var key: String = city + "_" + LIGHT[i]
			var phase := Phase.new()
			phase.tiles = _bake_sheet(sheet, key, 32)
			for j in 6:
				var plane := TileMapLayer.new()
				plane.tile_set = phase.tiles
				var grid: Array = layouts[i][j]
				for y in grid.size():
					var row: Array = grid[y]
					for x in (56 if j < 4 else row.size()):
						var id: int = row[x % row.size()]
						var cell := Vector2i(id % 48, id / 48)
						assert(phase.tiles.get_source(0).has_tile(cell))
						plane.set_cell(Vector2i(x, y), 0, cell)
				phase.planes.append(plane.tile_map_data)
				plane.free()
			_save(phase, key + "_map")
	print("Baked 18 TileSets and 16 city maps")
	quit()


func _bake_sheet(sheet: String, key: String, size: int) -> TileSet:
	var source := TileSetAtlasSource.new()
	source.texture = load("res://assets/" + sheet + ".png")
	source.texture_region_size = Vector2i(size, size)
	var tiles := TileSet.new()
	tiles.tile_size = source.texture_region_size
	tiles.add_source(source, 0)
	var grid := source.get_atlas_grid_size()
	for y in grid.y:
		for x in grid.x:
			source.create_tile(Vector2i(x, y))
	_save(tiles, key)
	return load(OUTPUT + key + ".tres") as TileSet


func _save(resource: Resource, key: String) -> void:
	var path := OUTPUT + key + ".tres"
	var error := ResourceSaver.save(resource, path, ResourceSaver.FLAG_CHANGE_PATH)
	if error != OK:
		push_error("Cannot bake " + path)
		quit(1)
