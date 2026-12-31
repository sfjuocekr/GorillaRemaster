extends Node2D

const LivingCity := preload("res://scripts/rivals/living_city.gd")
const LIVING_SCENE := preload("res://scenes/prototype/components/cities/living_city.tscn")
const NEON_SCENE := preload("res://scenes/prototype/components/cities/neon_rain.tscn")
const CITY_DEFINITIONS := [preload("res://resources/cities/glassgarden.tres"), preload("res://resources/cities/ember.tres"), preload("res://resources/cities/polar.tres")]
var living: LivingCity
const NeonRain := preload("res://scripts/rivals/neon_rain.gd")
var neon: NeonRain
const Facades := preload("res://scripts/rivals/facades.gd")
const SeasonalData := preload("res://scripts/rivals/seasonal_data.gd")
const NAMES := ["SPRING   /   CANAL ROW", "SUMMER   /   SUNSET BEACH", "AUTUMN   /   IRON WHARF", "WINTER   /   CLOCK HILL"]
@export var seasonal_data: SeasonalData
const INK := Color("241e43")
const HUD_SCENE := preload("res://scenes/prototype/components/rivals/match_hud.tscn")
var hud: Node2D
var game: GameController
var season := 0
var motion := true
var particles := true
@onready var layers: Array[Sprite2D] = [$Sky, $Cloud, $Town, $Bridge]
@onready var walls: Facades = $Facades
@onready var roofs: Node2D = $Roofs
@onready var overlay: Node2D = $Overlay
var clock := 0.0
const WEATHER_WIND_SPEED := 3.0
var weather_drift := 0.0
var burst_time := 2.0
var burst_pos := Vector2.ZERO
var bell_hit := false
var chime_time := 2.0
var bell := Vector2.ZERO
var trail: Array[Vector2] = []
var start_season := 0
var city_mask: ShaderMaterial
@onready var tram: Path2D = $Tram
@onready var tram_car: PathFollow2D = $Tram/Car
var pennants: Array[Vector2] = []


func setup(controller: GameController) -> void:
	game = controller
	start_season = game.initial_season
	if game.building_generator.neon_street:
		if game.biome > 0:
			living = LIVING_SCENE.instantiate()
			living.definition = game.city_definition if game.city_definition != null else CITY_DEFINITIONS[game.biome - 1]
			living.kind = game.biome - 1
			neon = living
		else:
			neon = NEON_SCENE.instantiate()
		if game.city_definition != null:
			neon.definition = game.city_definition
		add_child(neon)
		game._visuals._sun.position.x = game._world_size.x * .5 - 16
		walls.hide()
		roofs.hide()
		for layer in layers:
			layer.hide()
	game._visuals.wind_indicator.z_index = 101
	roofs.draw.connect(_draw_roofs)
	overlay.draw.connect(_draw_effects)
	game._audio.configure_district(game.audio_config, [1.32, 1.08, .72][living.kind] if living else 1.0)
	hud = HUD_SCENE.instantiate()
	game.world_root.add_child(hud)
	hud.attach_window(game.get_node("InterfaceController/WindowHUD"))
	game.state_changed.connect(refresh)


func refresh() -> void:
	var title: String = LivingCity.TITLES[living.kind].to_upper() if living else "NEON RAIN"
	var location: String = title + "   /   " + neon.PHASES[season] if neon else NAMES[season]
	hud.refresh(location, seasonal_data.tints[season], game.phase == game.Phase.AIMING,
		game.confirmation == game.Confirmation.NONE, game.phase == game.Phase.MATCH_OVER,
		game.replay_available, game.active_player_index, motion, particles,
		game._audio.music_enabled, game._audio.sound_enabled, neon != null, living != null)


func begin_round() -> void:
	hud.clear_shots()
	trail.clear()
	burst_time = 2.0
	bell_hit = false
	for band in game._visuals.bandanas:
		band.wind_direction = signi(game.wind)
		band.load_knot()
	season = (start_season + game.round_number - 1) % 4
	load_district()


func load_district() -> void:
	var city := game.building_generator
	game._audio.play_district_theme(season)
	for i in range(0 if neon else 4):
		layers[i].texture = seasonal_data.textures[season * 4 + i]
	game._visuals.set_sun_night(season == 3)
	game.get_node("../ViewportController").set_background_color(INK)
	for layer: TileMapLayer in [city.building_fills, city.outlines, city.windows]:
		layer.hide()
	if city_mask == null or city_mask.get_shader_parameter("destruction_mask") != city.destruction_texture:
		city_mask = city.create_destruction_material()
	if not neon:
		walls.rebuild(city, season, city_mask)
	bell = Vector2(460, 92)
	pennants.clear()
	roofs.queue_redraw()
	tram.visible = not neon and season != 1
	if neon:
		neon.rebuild(season, city, city_mask)
	refresh()


func handle(event: InputEvent) -> bool:
	if game.phase != game.Phase.AIMING:
		return false
	if event.is_action_pressed("help"):
		hud.toggle_help()
	elif event.is_action_pressed("season"):
		season = (season + 1) % 4
		start_season = posmod(season - game.round_number + 1, 4)
		load_district()
	elif event.is_action_pressed("motion"):
		motion = not motion
	elif event.is_action_pressed("weather"):
		particles = not particles
	elif event.is_action_pressed("appearance_knot"):
		var band := game._visuals.bandanas[game.active_player_index]
		band.toggle_knot()
	elif event.is_action_pressed("music"):
		game._audio.set_music_enabled(not game._audio.music_enabled)
	elif event.is_action_pressed("sound"):
		game._audio.set_sound_enabled(not game._audio.sound_enabled)
	else:
		return false
	refresh()
	return true


func cue(id: String) -> void:
	game._audio.play_district_cue(id)


func launch(state: PlayerState) -> void:
	hud.record_shot(game.active_player_index, state.angle_degrees, state.velocity)
	trail.clear()
	bell_hit = false
	cue("snap")


func check_bell(start: Vector2, finish: Vector2) -> void:
	if bell_hit:
		return
	var nearest := Geometry2D.get_closest_point_to_segment(bell, start, finish)
	if nearest.distance_to(bell) < 14:
		bell_hit = true
		chime_time = 0
		if living:
			living.reaction = 1.0
		cue("bell")


func impact(point: Vector2) -> void:
	burst_time = 0
	burst_pos = point
	cue("brick")
	roofs.queue_redraw()


func _process(delta: float) -> void:
	if game.confirmation != game.Confirmation.NONE:
		return
	clock += delta
	if motion:
		weather_drift += float(game.wind) * WEATHER_WIND_SPEED * delta
	burst_time += delta
	chime_time += delta
	var x := roundf(game._camera.position.x - game._camera_half_view().x)
	if neon:
		neon.advance(delta,x,motion,particles,game._camera_half_view().x * 2.0,game.wind)
	update_camera_view()
	if game.phase == game.Phase.PROJECTILE:
		var pos := game._visuals._banana.position
		if trail.is_empty() or pos.distance_to(trail.back()) > 4:
			trail.append(pos)
			if trail.size() > 12: trail.pop_front()
	elif not trail.is_empty():
		trail.pop_front()
	overlay.queue_redraw()


func update_camera_view() -> void:
	var x := roundf(game._camera.position.x - game._camera_half_view().x)
	for i in range(0 if neon else 4):
		var scroll: float = [0.0,0.1,0.3,0.6][i] if motion else 0.0
		layers[i].position.x = x - roundf(x*scroll)
		if layers[i].texture:
			var needed := game._camera_half_view().x * 2.0 + x - layers[i].position.x + 4.0
			layers[i].region_rect = Rect2(0, 0, maxf(layers[i].texture.get_width(), needed), layers[i].texture.get_height())
	tram.position = Vector2(layers[3].position.x, 256)
	tram_car.progress = floorf(fmod(clock * 23, 1200)) if motion else 350.0
	overlay.queue_redraw()
	hud.update_margins(game._camera.position + game._camera.offset, game._camera_half_view(), game._world_size.y)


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
			if rect.has_point(Vector2i(gorilla.x,rect.position.y)):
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


func weather_particle_x(index: int, width: float) -> float:
	return fposmod(index*131+weather_drift+sin(clock+index)*8,width)


func _draw_effects() -> void:
	var x := roundf(game._camera.position.x - game._camera_half_view().x)
	var half_view := game._camera_half_view()
	var bottom := game._camera.position.y + game._camera.offset.y + half_view.y
	x = game._camera.position.x + game._camera.offset.x - half_view.x
	overlay.draw_rect(Rect2(x, bottom - 14.0, half_view.x * 2.0, 14.0), INK)
	var drift := signf(game.wind)
	for anchor in pennants:
		for i in range(1,11):
			var wave := roundf(sin(clock*6+i*.5)*1.5) if motion else 0.0
			var offset := Vector2(i*drift,wave) if drift else Vector2(2,i)
			overlay.draw_rect(Rect2(anchor+offset, Vector2(2,7-i*.5)),Color("ff4451"))
	if not bell_hit and living:
		var color: Color = [Color("81ffca"), Color("ffca6c"), Color("b8edff")][living.kind]
		overlay.draw_arc(bell,11,0,TAU,24,INK,4)
		overlay.draw_arc(bell,11,0,TAU,24,color,2)
		if living.kind==0:
			overlay.draw_rect(Rect2(bell+Vector2(-7,7),Vector2(14,8)),color)
			overlay.draw_line(bell+Vector2(6,14),bell+Vector2(16,6),color,3)
		elif living.kind==2:
			overlay.draw_line(bell+Vector2(-11,0),bell+Vector2(-11,18),color,2)
	elif not bell_hit:
		overlay.draw_rect(Rect2(bell-Vector2(2,10),Vector2(4,4)),INK)
		overlay.draw_circle(bell,7,INK)
		overlay.draw_circle(bell,5,Color("ffc337"))
		overlay.draw_rect(Rect2(bell+Vector2(-8,3),Vector2(16,3)),INK)
		overlay.draw_rect(Rect2(bell+Vector2(-6,3),Vector2(12,2)),Color("ffeb76"))
		overlay.draw_rect(Rect2(bell+Vector2(-2,6),Vector2(4,2)),INK)
	elif chime_time < .6:
		overlay.draw_arc(bell,8+chime_time*25,0,TAU,20,Color(1,.95,.5,1.0-chime_time/.6),2)
	if not particles:
		return
	if motion and not neon:
		for i in 45:
			var px := weather_particle_x(i,half_view.x * 2.0)
			var py := fposmod(i*43+clock*(8+i%17),448)
			if season == 1: py = 336+sin(clock+i)*44
			overlay.draw_rect(Rect2(x+floorf(px),floorf(py),3 if season!=3 else 2,2),seasonal_data.tints[season])
	for i in trail.size():
		overlay.draw_rect(Rect2(trail[i].round(),Vector2(2,2)), Color(1,.86,.27,(i+1)*.065))
	if burst_time < .6 and motion:
		for i in 16:
			var v := Vector2.from_angle(i*2.4)*(40+i%5*21)
			var pos := burst_pos + v*burst_time + Vector2.DOWN*(180*burst_time*burst_time)
			overlay.draw_rect(Rect2(pos.round(),Vector2(5,3)),Color("ffbe70") if i%2 else INK)
		if burst_time < .26:
			overlay.draw_arc(burst_pos,5+burst_time*145,0,TAU,24,Color(1,.84,.59,1-burst_time/.26),2)
