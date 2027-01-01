extends SceneTree

const Phase = preload("res://modes/16bit/shared/city/city_phase.gd")
const SHARED := "res://modes/16bit/shared/art/"
const CITIES := ["neon", "glassgarden", "ember", "polar"]
const FOLDERS := {"neon": "neon_rain", "glassgarden": "glassgarden", "ember": "ember_steps", "polar": "polar_harbor"}
const LIGHT := ["dawn", "day", "dusk", "night"]


func _initialize() -> void:
	_bake_sheet(SHARED + "signs16", SHARED + "signs", 16)
	_bake_sheet(SHARED + "rain8", SHARED + "roof_edges", 8)
	for city in CITIES:
		var folder: String = "res://modes/16bit/" + FOLDERS[city] + "/"
		var maps: String = folder + ("maps" if city == "neon" else city)
		var layouts: Array = load(maps + ".gd").LAYERS
		for i in 4:
			var sheet: String = folder + "art/" + (LIGHT[i] + "32" if city == "neon" else city + str(i))
			var key: String = folder + "tiles/" + city + "_" + LIGHT[i]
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
	source.texture = load(sheet + ".png")
	source.texture_region_size = Vector2i(size, size)
	var tiles := TileSet.new()
	tiles.tile_size = source.texture_region_size
	tiles.add_source(source, 0)
	var grid := source.get_atlas_grid_size()
	for y in grid.y:
		for x in grid.x:
			source.create_tile(Vector2i(x, y))
	_save(tiles, key)
	return load(key + ".tres") as TileSet


func _save(resource: Resource, key: String) -> void:
	var path := key + ".tres"
	var error := ResourceSaver.save(resource, path, ResourceSaver.FLAG_CHANGE_PATH)
	if error != OK:
		push_error("Cannot bake " + path)
		quit(1)
