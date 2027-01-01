extends "res://modes/16bit/shared/city/city_scenery.gd"

## A street with rooftop gardens, lamps, traffic and a bell that sets something off.
## Each city's own script overrides the draw_ hooks, which run inside the canvas's _draw().

const LIFE := preload("res://modes/16bit/shared/living_city/life32.png")
const HALO := preload("res://modes/16bit/shared/living_city/glow32.png")

@export_group("Street life")
## Places on the life sheet, in pixels: the 64-pixel street tree and a weather particle.
@export var tree_tile := Vector2.ZERO
@export var weather_tile := Vector2(144, 120)
@export_range(0, 200) var weather_count := 46
@export var bell_color := Color.WHITE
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
	super(time_index, city, mask)
	generator = city
	wind_sign = signi(city.wind)
	reaction = 0.0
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


func react_to_bell() -> void:
	reaction = 1.0


func draw_bell(canvas: Node2D, bell: Vector2) -> void:
	canvas.draw_arc(bell,11,0,TAU,24,INK,4)
	canvas.draw_arc(bell,11,0,TAU,24,bell_color,2)


## Far traffic, drawn before the flock of birds.
func draw_horizon(_canvas: Node2D) -> void: pass


## What stands on one wide roof, drawn before its flag. By default a cat.
func draw_planter(canvas: Node2D, _index: int, at: Vector2) -> void:
	stamp(canvas,at-Vector2(-3,15),Vector2(144+16*(int(clock*2)%4),64),Vector2(16,16))


## Around a street lamp that is on.
func draw_lamp_life(_canvas: Node2D, _index: int, _lamp: Vector2) -> void: pass


func draw_traffic(_canvas: Node2D) -> void: pass


## While the street still responds to the bell; reaction falls from 1 to 0.
func draw_reaction(_canvas: Node2D) -> void: pass


## Copies part of the life sheet, in tiles so each cell stays within the atlas.
func stamp(canvas: Node2D, pos: Vector2, uv: Vector2, size: Vector2, flip := false, tint := Color.WHITE) -> void:
	var cell := size.min(Vector2(32,32))
	var extent := Vector2(-cell.x if flip else cell.x,cell.y)
	for y in range(0,int(size.y),32):
		for x in range(0,int(size.x),32):
			var dest := pos.round() + Vector2(size.x - cell.x - float(x) if flip else float(x), float(y))
			canvas.draw_texture_rect_region(LIFE,Rect2(dest,extent),Rect2(uv+Vector2(x,y),cell),tint)


func biome_particle_x(index: int) -> float:
	return left+fposmod(index*129.7+weather_drift+sin(index+clock)*4,view_width)


func _particle_y(index: int) -> float:
	return fposmod(index*137.6+clock*(11+index%15),458)


func _draw_weather() -> void:
	for i in weather_count:
		stamp(weather,Vector2(biome_particle_x(i),_particle_y(i)),weather_tile,Vector2(8,8),false,Color(1,1,1,.65))


## A boat on the street canal with spray along its hull. Returns where it is.
func _draw_boat(canvas: Node2D, index: int, tile: Vector2) -> Vector2:
	var at := Vector2(fposmod(clock*26+index*454,1360)-70,420+roundf(sin(clock*2+index)))
	stamp(canvas,at,tile,Vector2(64,32))
	for j in 6:
		stamp(canvas,Vector2(at.x-12+j*8,at.y+30+(j%3)*3),Vector2(168,120),Vector2(8,8))
	return at


## Bits falling from the bell.
func _draw_bell_shower(canvas: Node2D, tile: Vector2) -> void:
	for j in 22:
		var p := Vector2(397+(j*39)%106,343+int((1-reaction)*47)+j%5)
		stamp(canvas,p,tile,Vector2(8,8))
