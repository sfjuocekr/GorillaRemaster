extends Node2D

const Maps := preload("res://assets/neon/maps.gd")
const SKYLINES := [
	preload("res://assets/neon/dawn32.png"), preload("res://assets/neon/day32.png"),
	preload("res://assets/neon/dusk32.png"), preload("res://assets/neon/night32.png")
]
const CityPhase = preload("res://scripts/rivals/city_phase.gd")
const WALKERS := preload("res://assets/neon/walkers32.png")
const RAIN := preload("res://assets/neon/rain8.png")
const PHASES := ["SUNRISE", "DAY", "SUNSET", "NIGHT"]
@export var definition: Resource
const SPEEDS := [16, -24, 13, -17, -11, 18, -14, 23, 12, -20]
const WEATHER_WIND_SPEED := 3.0
const RAIN_SLANT_PER_WIND := 0.24
var planes: Array[TileMapLayer] = []
var signs: TileMapLayer
var cornice: TileMapLayer
var authored_signs: PackedByteArray
var weather: Node2D
var walkers: Node2D
var clock := 0.0
var left := 0.0
var view_width := 856.0
var phase := 0
var rates: Array[float] = []
var moving := true
var drops := true
var weather_drift := 0.0
var weather_wind := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for path in ["Background", "Background/Sprawl", "Background/Spires", "Background/Railway", "Sidewalk", "Street"]:
		var plane := get_node(path) as TileMapLayer
		planes.append(plane)
	signs = get_node("Decoration")
	cornice = get_node("Utilities")
	authored_signs = signs.tile_map_data
	walkers = _make_walkers()
	walkers.city = self
	walkers.z_index = 3
	add_child(walkers)
	weather = Node2D.new()
	weather.z_index = 5
	add_child(weather)
	weather.draw.connect(_draw_rain)


func rebuild(time_index: int, city: BuildingSkylineGenerator, mask: ShaderMaterial) -> void:
	phase = time_index
	rates = definition.scroll_rates
	_build_layers(city, mask, definition.phases[phase])
	_add_signs(city)


func _build_layers(city: BuildingSkylineGenerator, mask: ShaderMaterial, baked: CityPhase) -> void:
	for i in planes.size():
		planes[i].tile_set = baked.tiles
		planes[i].tile_map_data = baked.planes[i]
	cornice.clear()
	cornice.material = mask
	for building in city.generated_buildings:
		for x in range(building.position.x,building.end.x,8):
			cornice.set_cell(Vector2i(x/8,building.position.y/8),0,Vector2i(7,0))
	planes[4].material = mask
	signs.material = mask
	signs.tile_map_data = authored_signs


func _add_signs(city: BuildingSkylineGenerator) -> void:
	for i in 10:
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


func _make_walkers() -> Node2D:
	return preload("res://scenes/prototype/components/environment/neon_walkers.tscn").instantiate()
