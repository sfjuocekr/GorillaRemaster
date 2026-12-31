extends Node2D

const LivingCity := preload("res://scripts/rivals/living_city.gd")
var living: LivingCity
const NeonRain := preload("res://scripts/rivals/neon_rain.gd")
var neon: NeonRain
const Facades := preload("res://scripts/rivals/facades.gd")
const ROOT := "res://assets/16bit/"
const NAMES := ["SPRING   /   CANAL ROW", "SUMMER   /   SUNSET BEACH", "AUTUMN   /   IRON WHARF", "WINTER   /   CLOCK HILL"]
const TINT := [Color("ffabc4"), Color("70ebec"), Color("ffab61"), Color("c4e7ff")]
const INK := Color("241e43")
const THEMES := [
	preload("res://assets/16bit/audio/canal.ogg"),
	preload("res://assets/16bit/audio/summer.ogg"),
	preload("res://assets/16bit/audio/autumn.ogg"),
	preload("res://assets/16bit/audio/winter.ogg")
]
const CUES := {
	"victory": preload("res://assets/16bit/audio/victory.wav"),
	"snap": preload("res://assets/16bit/audio/snap.wav"),
	"apex": preload("res://assets/16bit/audio/apex.wav"),
	"brick": preload("res://assets/16bit/audio/brick.wav"),
	"bell": preload("res://assets/16bit/audio/bell.wav")
}
var game: GameController
var season := 0
var motion := true
var particles := true
var sound := true
var music: AudioStreamPlayer
var layers: Array[Sprite2D] = []
var walls := Facades.new()
var roofs := Node2D.new()
var overlay := Node2D.new()
var margins := Node2D.new()
var clock := 0.0
const WEATHER_WIND_SPEED := 3.0
var weather_drift := 0.0
var burst_time := 2.0
var burst_pos := Vector2.ZERO
var last := ["", ""]
var bell_hit := false
var chime_time := 2.0
var bell := Vector2.ZERO
var trail: Array[Vector2] = []
var start_season := 0
var info := Label.new()
var help := Label.new()
var tram := Node2D.new()
var pennants: Array[Vector2] = []


func setup(controller: GameController) -> void:
	game = controller
	if game.building_generator.neon_street:
		if game.biome > 0:
			living = LivingCity.new()
			living.kind = game.biome - 1
			neon = living
			start_season = [2,2,3][living.kind]
		else:
			neon = NeonRain.new()
			start_season = 3
		add_child(neon)
		game._visuals._sun.tile_set = preload("res://assets/neon/beacons.tres")
		game._visuals._sun.position.x = game._world_size.x * .5 - 16
		walls.hide()
		roofs.hide()
	game._visuals._wind_line.z_index = 101
	game._visuals._wind_head.z_index = 101
	for i in 4:
		var layer := Sprite2D.new()
		layer.centered = false
		layer.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		layer.region_enabled = true
		layer.z_index = -9 + i
		add_child(layer)
		layers.append(layer)
	tram.z_index = -7
	add_child(tram)
	tram.draw.connect(_draw_tram)
	walls.z_index = 1
	add_child(walls)
	roofs.z_index = 2
	add_child(roofs)
	roofs.draw.connect(_draw_roofs)
	overlay.z_index = 5
	add_child(overlay)
	overlay.draw.connect(_draw_effects)
	margins.z_index = 100
	add_child(margins)
	margins.draw.connect(_draw_margins)
	music = game.get_node("AudioController/Music")
	music.volume_db = -15
	var hud: Control = game.get_node("InterfaceController/WindowHUD")
	for label in [info,help]:
		hud.add_child(label)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size",18)
		label.add_theme_color_override("font_outline_color",INK)
		label.add_theme_constant_override("outline_size",5)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.set_anchors_preset(Control.PRESET_CENTER_TOP)
		label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	info.offset_left = -192
	info.offset_right = 192
	info.offset_top = 62
	info.offset_bottom = 112
	help.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	help.offset_left = -320
	help.offset_right = 320
	help.offset_top = -170
	help.offset_bottom = -68
	help.add_theme_stylebox_override("normal", _panel())
	help.hide()
	game.state_changed.connect(refresh)


func _panel() -> StyleBoxFlat:
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("171634ed")
	panel.set_content_margin_all(10)
	return panel


func refresh() -> void:
	var aiming := game.phase == game.Phase.AIMING
	info.visible = game.confirmation == game.Confirmation.NONE
	var title: String = LivingCity.TITLES[living.kind].to_upper() if living else "NEON RAIN"
	info.text = (title + "   /   " + neon.PHASES[season] if neon else NAMES[season]) + "    [H] KEYS"
	if aiming and last[game.active_player_index] != "":
		info.text += "\n" + last[game.active_player_index]
	if game.phase == game.Phase.MATCH_OVER:
		info.text = "[T] SAME ROOFS  /  [R] RESTART" if game.replay_available else "[R] RESTART"
	info.add_theme_color_override("font_color",TINT[season])
	if not aiming or not info.visible:
		help.hide()
	help.text = "[S] SEASON    [B] BANDANA    [K] KNOT    [P] MOTION %s\n[F] PARTICLES %s    [M] MUSIC %s    [N] FX %s\nARROWS  AIM / POWER     SPACE  THROW     [E] EXIT" % [
		_on(motion),_on(particles),_on(music.volume_db > -50),_on(sound)]
	if neon:
		help.text = help.text.replace("SEASON","TIME").replace("PARTICLES","WEATHER" if living else "RAIN")


func _on(value: bool) -> String:
	return "ON" if value else "OFF"


func begin_round() -> void:
	last = ["", ""]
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
	var stream := THEMES[season].duplicate() as AudioStreamOggVorbis
	stream.loop = true
	music.stream = stream
	music.play()
	for i in range(0 if neon else 4):
		layers[i].texture = load(ROOT + ["sky","cloud","town","bridge"][i] + str(season) + ".png")
	game._visuals.set_sun_night(season == 3)
	game.get_node("../ViewportController").set_background_color(INK)
	walls.rebuild(city,season)
	bell = Vector2(460, 92)
	pennants.clear()
	roofs.queue_redraw()
	tram.visible = not neon and season != 1
	if neon:
		neon.rebuild(season,city,walls.material as ShaderMaterial)
	refresh()


func handle(key: Key) -> bool:
	if game.phase != game.Phase.AIMING:
		return false
	match key:
		KEY_H: help.visible = not help.visible
		KEY_S:
			season = (season + 1) % 4
			start_season = posmod(season - game.round_number + 1, 4)
			load_district()
		KEY_P: motion = not motion
		KEY_F: particles = not particles
		KEY_K:
			var band := game._visuals.bandanas[game.active_player_index]
			band.toggle_knot()
		KEY_M: music.volume_db = -80 if music.volume_db > -50 else -15
		KEY_N:
			sound = not sound
			if not sound:
				game._audio.stop_all()
				for child in get_children():
					if child is AudioStreamPlayer:
						child.queue_free()
		_: return false
	refresh()
	return true


func cue(id: String) -> void:
	if not sound:
		return
	var player := AudioStreamPlayer.new()
	player.stream = CUES[id]
	if living and id == "bell":
		player.pitch_scale = [1.32,1.08,.72][living.kind]
	player.volume_db = -5
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


func launch(state: PlayerState) -> void:
	last[game.active_player_index] = "LAST    %d°    /    %d POWER" % [state.angle_degrees, state.velocity]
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
	tram.position = Vector2(layers[3].position.x + (floorf(fmod(clock*23,1200))-90 if motion else 260.0),256)
	overlay.queue_redraw()
	margins.queue_redraw()


func _draw_margins() -> void:
	var half := game._camera_half_view()
	var center := game._camera.position + game._camera.offset
	var left := center.x - half.x
	var top := center.y - half.y
	var bottom := center.y + half.y
	if top < 0:
		margins.draw_rect(Rect2(left, top, half.x * 2.0, -top), INK)
	if bottom > game._world_size.y:
		margins.draw_rect(Rect2(left, game._world_size.y, half.x * 2.0, bottom - game._world_size.y), INK)


func _draw_tram() -> void:
	tram.draw_rect(Rect2(0,0,78,19),INK)
	tram.draw_rect(Rect2(2,2,74,14),Color("e35048"))
	for i in 9:
		tram.draw_rect(Rect2(4+i*8,3,6,8),Color("ffe391"))
	tram.draw_rect(Rect2(1,13,76,2),Color("ffbc70"))
	tram.draw_polyline(PackedVector2Array([Vector2(29,0),Vector2(36,-8),Vector2(43,0)]),INK,2)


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
				roofs.draw_rect(Rect2(x,-17,7,9),TINT[(x+i)%4])
		else:
			roofs.draw_rect(Rect2(-4,-12,16,12),INK)
			roofs.draw_rect(Rect2(-6,-14,20,3),TINT[season])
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
			overlay.draw_rect(Rect2(x+floorf(px),floorf(py),3 if season!=3 else 2,2),TINT[season])
	for i in trail.size():
		overlay.draw_rect(Rect2(trail[i].round(),Vector2(2,2)), Color(1,.86,.27,(i+1)*.065))
	if burst_time < .6 and motion:
		for i in 16:
			var v := Vector2.from_angle(i*2.4)*(40+i%5*21)
			var pos := burst_pos + v*burst_time + Vector2.DOWN*(180*burst_time*burst_time)
			overlay.draw_rect(Rect2(pos.round(),Vector2(5,3)),Color("ffbe70") if i%2 else INK)
		if burst_time < .26:
			overlay.draw_arc(burst_pos,5+burst_time*145,0,TAU,24,Color(1,.84,.59,1-burst_time/.26),2)
