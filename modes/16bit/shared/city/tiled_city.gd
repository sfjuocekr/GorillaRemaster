extends "res://modes/16bit/shared/city/city_scenery.gd"

## A street city made of scrolling tile planes with a clock, drifting weather and
## people on the sidewalk. Cities add their own decoration and weather.

const CityPhase = preload("res://modes/16bit/shared/city/city_phase.gd")
const WEATHER_WIND_SPEED := 3.0
@export var definition: Resource
var planes: Array[TileMapLayer] = []
var cornice: TileMapLayer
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
	cornice = get_node("Utilities")
	walkers = $Walkers
	walkers.city = self
	weather = $Weather
	weather.draw.connect(_draw_weather)


func rebuild(time_index: int, city: BuildingSkylineGenerator, mask: ShaderMaterial) -> void:
	phase = time_index
	rates = definition.scroll_rates
	var baked: CityPhase = definition.phases[phase]
	for i in planes.size():
		planes[i].tile_set = baked.tiles
		planes[i].tile_map_data = baked.planes[i]
	cornice.clear()
	cornice.material = mask
	for building in city.generated_buildings:
		for x in range(building.position.x,building.end.x,8):
			cornice.set_cell(Vector2i(floori(float(x)/8),floori(float(building.position.y)/8)),0,Vector2i(7,0))
	planes[4].material = mask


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


## Draw on the weather node, over the whole view.
func _draw_weather() -> void: pass
