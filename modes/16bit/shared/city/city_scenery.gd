extends Node2D

## What a 16-bit city shows around a match. Each city's own scene fills in the names
## and labels; its script draws the rest. Scenery never affects play.
##
## This is the single city base: a street city made of scrolling tile planes with a
## clock, drifting weather and people on the sidewalk. Cities add their own decoration
## and weather by extending this script.

const INK := Color("241e43")
const CityPhase = preload("res://modes/16bit/shared/city/city_phase.gd")
const WEATHER_WIND_SPEED := 3.0

## Shown in the HUD before the time of day. Leave empty to show only the phase name.
@export var title := ""
## Names of the four seasons or times of day.
@export var phase_names: Array[String] = []
## What the [S] and [F] keys change here, for the key overview.
@export var season_label := "SEASON"
@export var particles_label := "PARTICLES"
@export_range(0.1, 4.0, 0.01) var bell_pitch := 1.0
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


## Called once, before the first round. The view holds the match clock and HUD.
func setup(_match_view: Node2D) -> void: pass


## Rebuilds the planes, cornice and weather for one season or time of day.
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


## Scrolls the planes, clock and weather to the camera. Called every frame.
func advance(delta: float, camera_left: float, motion: bool, particles: bool, width: float = 856.0, wind: float = 0.0) -> void:
	moving = motion
	weather_wind = wind
	drops = particles
	left = camera_left
	view_width = width
	if moving:
		clock += delta
		weather_drift = advance_weather_drift(weather_drift, wind, delta)
	for i in rates.size():
		planes[i].position.x = left - roundf(left * rates[i]) if moving else left
	# Four logical pixels of overscan cover fractional camera rounding and shake.
	planes[0].position.x -= 4
	weather.visible = drops
	walkers.queue_redraw()
	weather.queue_redraw()


## Moves the weather drift by the wind for one frame. Shared by the match and the city.
static func advance_weather_drift(drift: float, wind: float, delta: float) -> float:
	return drift + wind * WEATHER_WIND_SPEED * delta


func react_to_impact() -> void: pass
func react_to_bell() -> void: pass


func location(time_index: int) -> String:
	var phase_name := phase_names[time_index]
	return phase_name if title.is_empty() else title.to_upper() + "   /   " + phase_name


## The bell a banana can ring, drawn until it is hit. Called from the canvas's _draw().
func draw_bell(canvas: Node2D, bell: Vector2) -> void:
	canvas.draw_rect(Rect2(bell-Vector2(2,10),Vector2(4,4)),INK)
	canvas.draw_circle(bell,7,INK)
	canvas.draw_circle(bell,5,Color("ffc337"))
	canvas.draw_rect(Rect2(bell+Vector2(-8,3),Vector2(16,3)),INK)
	canvas.draw_rect(Rect2(bell+Vector2(-6,3),Vector2(12,2)),Color("ffeb76"))
	canvas.draw_rect(Rect2(bell+Vector2(-2,6),Vector2(4,2)),INK)


## Draw on the weather node, over the whole view.
func _draw_weather() -> void: pass
