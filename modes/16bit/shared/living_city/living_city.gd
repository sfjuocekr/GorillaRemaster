extends "res://modes/16bit/neon_rain/neon_rain.gd"

enum City { GLASS, EMBER, POLAR }
const TITLES := ["Glassgarden", "Ember Steps", "Polar Harbor"]
const SLUGS := ["glassgarden","ember","polar"]
const DATA := [
	preload("res://modes/16bit/glassgarden/glassgarden.gd"),
	preload("res://modes/16bit/ember_steps/ember.gd"),
	preload("res://modes/16bit/polar_harbor/polar.gd")
]
const LIFE := preload("res://modes/16bit/shared/living_city/life32.png")
const HALO := preload("res://modes/16bit/shared/living_city/glow32.png")
@export var kind := 0
var wind_sign := 0
var reaction := 0.0
var rooftops: Array[Vector2i] = []
var horizon: Node2D
var rooftop_art: Node2D
var generator: BuildingSkylineGenerator


func _ready() -> void:
	super()
	horizon = $HorizonTraffic
	horizon.city = self
	rooftop_art = $RooftopPlanters
	rooftop_art.city = self


func rebuild(time_index: int, city: BuildingSkylineGenerator, mask: ShaderMaterial) -> void:
	generator = city
	rates = definition.scroll_rates
	phase = time_index
	wind_sign = signi(city.wind)
	reaction = 0.0
	_build_layers(city, mask, definition.phases[phase])
	rooftops.clear()
	for rect in city.generated_buildings:
		if rect.size.x >= 110:
			rooftops.append(rect.position + Vector2i(3,0))
	rooftop_art.queue_redraw()


func advance(delta: float, camera_left: float, motion: bool, particles: bool, width: float = 856.0, wind: float = 0.0) -> void:
	super(delta,camera_left,motion,particles,width,wind)
	wind_sign = signi(int(wind))
	reaction = maxf(0,reaction-delta)
	horizon.queue_redraw()
	rooftop_art.queue_redraw()


func _stamp(canvas: Node2D, pos: Vector2, uv: Vector2, size: Vector2, flip := false, tint := Color.WHITE) -> void:
	var cell := size.min(Vector2(32,32))
	var extent := Vector2(-cell.x if flip else cell.x,cell.y)
	for y in range(0,int(size.y),32):
		for x in range(0,int(size.x),32):
			var dest := pos.round() + Vector2(size.x - cell.x - float(x) if flip else float(x), float(y))
			canvas.draw_texture_rect_region(LIFE,Rect2(dest,extent),Rect2(uv+Vector2(x,y),cell),tint)


func biome_particle_x(index: int) -> float:
	return left+fposmod(index*129.7+weather_drift+sin(index+clock)*4,view_width)


func _draw_rain() -> void:
	for i in (84 if kind == City.POLAR else 46):
		var x := biome_particle_x(i)
		var y := fposmod(i*137.6+clock*(11+i%15),458)
		if kind == City.EMBER:
			y = 416+sin(i+clock)*26
		var cell := [152,160,144][kind] as int
		_stamp(weather,Vector2(x,y),Vector2(cell,120),Vector2(8,8),false,Color(1,1,1,.65))




func react_to_bell() -> void:
	reaction = 1.0
