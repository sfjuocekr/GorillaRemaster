extends "res://modes/16bit/shared/city_scenery.gd"

const Facades := preload("res://modes/16bit/rooftop_rivals/facades.gd")
const SeasonalData := preload("res://modes/16bit/shared/seasonal_data.gd")
const INK := Color("241e43")
@export var seasonal_data: SeasonalData
@onready var layers: Array[Sprite2D] = [$Sky, $Cloud, $Town, $Bridge]
@onready var walls: Facades = $Facades
@onready var roofs: Node2D = $Roofs
@onready var tram: Path2D = $Tram
@onready var tram_car: PathFollow2D = $Tram/Car
@onready var weather: Node2D = $Weather
const MatchComponent := preload("res://modes/16bit/shared/match_component.gd")
var match_view: MatchComponent
var game: GameController
var season := 0
var motion := true
var particles := true
var clock := 0.0
var pennants: Array[Vector2] = []

func _ready() -> void:
	roofs.draw.connect(_draw_roofs)
	weather.draw.connect(_draw_weather)

func rebuild(time_index: int, city: BuildingSkylineGenerator, mask: ShaderMaterial) -> void:
	season = time_index
	for i in 4:
		layers[i].texture = seasonal_data.textures[season * 4 + i]
	walls.rebuild(city, season, mask)
	pennants.clear()
	roofs.queue_redraw()
	tram.visible = season != 1

func advance(_delta: float, camera_left: float, moving: bool, drops: bool, width: float = 856.0, _wind: float = 0.0) -> void:
	motion = moving
	particles = drops
	clock = match_view.clock
	for i in 4:
		var scroll: float = [0.0, 0.1, 0.3, 0.6][i] if motion else 0.0
		layers[i].position.x = camera_left - roundf(camera_left * scroll)
		if layers[i].texture:
			var needed := width + camera_left - layers[i].position.x + 4.0
			layers[i].region_rect = Rect2(0, 0, maxf(layers[i].texture.get_width(), needed), layers[i].texture.get_height())
	tram.position = Vector2(layers[3].position.x, 256)
	tram_car.progress = floorf(fmod(clock * 23, 1200)) if motion else 350.0
	weather.queue_redraw()

func react_to_impact() -> void:
	roofs.queue_redraw()

func _draw_roofs() -> void:
	pennants.clear()
	var city := game.building_generator
	for i in city.generated_buildings.size():
		var rect := city.generated_buildings[i]
		var pos := Vector2(rect.position) + Vector2(12, 0)
		if rect.size.x < 36 or not city.contains_solid_at(pos + Vector2.DOWN):
			continue
		var occupied := false
		for gorilla in game.gorilla_positions:
			if rect.has_point(Vector2i(round(gorilla.x),rect.position.y)):
				occupied = true
		roofs.draw_set_transform(pos)
		if occupied:
			var pole := 0 if rect.get_center().x < 640 else rect.size.x - 24
			if not city.contains_solid_at(pos + Vector2(pole,1)):
				continue
			roofs.draw_rect(Rect2(pole-1,-36,2,36),INK)
			roofs.draw_rect(Rect2(pole,-35,1,35),Color("ffcc83"))
			pennants.append(pos + Vector2(pole,-35))
		elif i % 4 == 0:
			# Slatted water tower on iron legs.
			for x in [0,18]:
				roofs.draw_rect(Rect2(x,-12,3,12),INK)
			roofs.draw_rect(Rect2(-4,-37,29,25),INK)
			for x in range(-2,24,4):
				roofs.draw_rect(Rect2(x,-35,3,21),Color("b3544f"))
			for y in [-31,-20]:
				roofs.draw_rect(Rect2(-4,y,29,2),INK)
			for j in 8:
				roofs.draw_rect(Rect2(-5+j*2,-38-j,32-j*4,2),INK if season!=3 else Color.WHITE)
		elif i % 4 == 1:
			var width := mini(54,rect.size.x - 20)
			for x in [0,width]:
				roofs.draw_rect(Rect2(x,-20,2,20),INK)
			roofs.draw_line(Vector2(0,-17),Vector2(width,-17),INK)
			for x in range(3,width-6,9):
				roofs.draw_rect(Rect2(x,-17,7,9),seasonal_data.tints[(x+i)%4])
		else:
			roofs.draw_rect(Rect2(-4,-12,16,12),INK)
			roofs.draw_rect(Rect2(-6,-14,20,3),seasonal_data.tints[season])
			for j in 3:
				roofs.draw_rect(Rect2(-2,-9+j*3,11,1),Color("846080"))


func _draw_weather() -> void:
	var half_view := game._camera_half_view()
	var x := game._camera.position.x + game._camera.offset.x - half_view.x
	var drift := signf(game.wind)
	for anchor in pennants:
		for i in range(1,11):
			var wave := roundf(sin(clock*6+i*.5)*1.5) if motion else 0.0
			var offset := Vector2(i*drift,wave) if drift else Vector2(2,i)
			weather.draw_rect(Rect2(anchor+offset, Vector2(2,7-i*.5)),Color("ff4451"))
	if not particles:
		return
	if motion:
		for i in 45:
			var px: float = match_view.weather_particle_x(i,half_view.x * 2.0)
			var py := fposmod(i*43+clock*(8+i%17),448)
			if season == 1: py = 336+sin(clock+i)*44
			weather.draw_rect(Rect2(x+floorf(px),floorf(py),3 if season!=3 else 2,2),seasonal_data.tints[season])
