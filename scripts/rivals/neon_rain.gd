extends Node2D

const Maps := preload("res://assets/neon/maps.gd")
const SKYLINES := [
	preload("res://assets/neon/dawn32.png"), preload("res://assets/neon/day32.png"),
	preload("res://assets/neon/dusk32.png"), preload("res://assets/neon/night32.png")
]
const SIGNS := preload("res://assets/neon/signs16.png")
const WALKERS := preload("res://assets/neon/walkers32.png")
const RAIN := preload("res://assets/neon/rain8.png")
const PHASES := ["SUNRISE", "DAY", "SUNSET", "NIGHT"]
const SCROLL := [0.0, 0.18, 0.40, 0.68]
const SPEEDS := [16, -24, 13, -17, -11, 18, -14, 23, 12, -20]
const WEATHER_WIND_SPEED := 3.0
const RAIN_SLANT_PER_WIND := 0.24
var planes: Array[TileMapLayer] = []
var signs := TileMapLayer.new()
var cornice := TileMapLayer.new()
var weather := Node2D.new()
var walkers := Node2D.new()
var clock := 0.0
var left := 0.0
var view_width := 856.0
var phase := 0
var rates := SCROLL.duplicate()
var moving := true
var drops := true
var weather_drift := 0.0
var weather_wind := 0.0


# Tile IDs are packed row-major by the compiler. Shared tiles use a single cell.
func _atlas(texture: Texture2D, size: int) -> TileSet:
	var tiles := TileSet.new()
	tiles.tile_size = Vector2i(size,size)
	var source := TileSetAtlasSource.new()
	source.texture = texture
	source.texture_region_size = tiles.tile_size
	tiles.add_source(source,0)
	for y in range(texture.get_height() / size):
		for x in range(texture.get_width() / size):
			source.create_tile(Vector2i(x,y))
	return tiles


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for i in 6:
		var plane := TileMapLayer.new()
		plane.name = ["Sky","Sprawl","Spires","Railway","Arcade","Pavement"][i]
		plane.z_index = [-10,-9,-8,-7,1,1][i]
		planes.append(plane)
		add_child(plane)
	planes[5].position.y = 384
	signs.name = "ShopSigns"
	signs.z_index = 2
	signs.tile_set = _atlas(SIGNS,16)
	add_child(signs)
	cornice.name = "RoofEdges"
	cornice.z_index = 3
	cornice.tile_set = _atlas(RAIN,8)
	add_child(cornice)
	walkers.z_index = 3
	add_child(walkers)
	walkers.draw.connect(_draw_walkers)
	weather.z_index = 5
	add_child(weather)
	weather.draw.connect(_draw_rain)


func rebuild(time_index: int, city: BuildingSkylineGenerator, mask: ShaderMaterial) -> void:
	phase = time_index
	_build_layers(city,mask,SKYLINES[phase],Maps.LAYERS[phase])
	_add_signs(city)


func _build_layers(city: BuildingSkylineGenerator, mask: ShaderMaterial, sheet: Texture2D, layout: Array) -> void:
	var tiles := _atlas(sheet,32)
	for i in planes.size():
		var plane := planes[i]
		plane.clear()
		plane.tile_set = tiles
		var grid: Array = layout[i]
		for y in grid.size():
			var row: Array = grid[y]
			for x in (56 if i < 4 else row.size()):
				var id: int = row[x % row.size()]
				plane.set_cell(Vector2i(x,y),0,Vector2i(id%48,id/48))
	cornice.clear()
	cornice.material = mask
	for building in city.generated_buildings:
		for x in range(building.position.x,building.end.x,8):
			cornice.set_cell(Vector2i(x/8,building.position.y/8),0,Vector2i(7,0))
	planes[4].material = mask
	signs.material = mask
	signs.clear()


func _add_signs(city: BuildingSkylineGenerator) -> void:
	for i in 10:
		for x in 4:
			for y in 2:
				signs.set_cell(Vector2i(i*8+2+x,20+y),0,Vector2i(i*4+x,y))
		# Vertical signs hang above the storefront, fully inside the roofline.
		var sign_x := i*8
		var roof := 0
		for rect in city.generated_buildings:
			if rect.position.x < sign_x*16+32 and rect.end.x > sign_x*16:
				roof = maxi(roof,rect.position.y)
		if roof <= 224:
			for x in 2:
				for y in 6:
					signs.set_cell(Vector2i(sign_x+x,14+y),0,Vector2i(i*4+x,2+y))


func advance(delta: float, camera_left: float, motion: bool, particles: bool, width: float = 856.0, wind: float = 0.0) -> void:
	moving = motion
	weather_wind = wind
	drops = particles
	left = camera_left
	view_width = width
	if moving:
		clock += delta
		weather_drift += wind * WEATHER_WIND_SPEED * delta
	for i in rates.size():
		planes[i].position.x = left - roundf(left * rates[i]) if moving else left
	# Four logical pixels of overscan cover fractional camera rounding and shake.
	planes[0].position.x -= 4
	weather.visible = drops
	walkers.queue_redraw()
	weather.queue_redraw()


func _draw_walkers() -> void:
	for i in SPEEDS.size():
		var speed: int = SPEEDS[i]
		var x := floorf(fposmod(42+i*131+clock*speed,1320)) - 20
		var y := 357 + (i*7)%12
		var frame := int(clock*6+i)%4
		var tile := Rect2(frame*32,(i%4)*32,32,32)
		var width := 32 if speed > 0 else -32
		walkers.draw_texture_rect_region(WALKERS,Rect2(x,y+31,width,-32),tile,Color(.6,.64,.98,.28))
		walkers.draw_texture_rect_region(WALKERS,Rect2(x,y,width,32),tile)


func weather_particle_x(index: int, depth: int) -> float:
	return fposmod(index*389+sin(index*7.0)*160+weather_drift*(1.0+depth*.25)-left*.3,view_width + 24.0)


func rain_slant() -> float:
	return weather_wind * RAIN_SLANT_PER_WIND


func _draw_rain() -> void:
	for i in 620:
		var depth := i % 3
		var x := weather_particle_x(i,depth)
		var y := fposmod(i*153.29+clock*(148+depth*62),476)
		var top := Vector2(left+floorf(x)-12,floorf(y)-8)
		weather.draw_line(top,top+Vector2(rain_slant(),7),Color(1,1,1,.19+depth*.09),1.0)
	for i in 96:
		var frame := int(clock*9+i*7)%12
		if frame > 3:
			continue
		var at := Vector2((i*179)%1279,388+(i*29)%70)
		weather.draw_texture_rect_region(RAIN,Rect2(at,Vector2(8,8)),Rect2(24+8*frame,0,8,8),Color(1,1,1,.72))
