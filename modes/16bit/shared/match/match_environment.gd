extends ModeEnvironment

const CityScenery := preload("res://modes/16bit/shared/city/city_scenery.gd")
const SeasonalData := preload("res://modes/16bit/shared/city/seasonal_data.gd")

var hud: Node2D
## Season or time of day of the first round; each round moves on to the next.
@export_range(0, 3) var initial_season: int = 0
var season := 0
var motion := true
var particles := true
var clock := 0.0
var weather_drift := 0.0
var burst_time := 2.0
var burst_pos := Vector2.ZERO
var bell_hit := false
var chime_time := 2.0
var bell := Vector2.ZERO
var trail: Array[Vector2] = []
var start_season := 0
@onready var effects: Node2D = $Effects
## The city around the match: the City node of each world scene.
var scenery: CityScenery
@export var seasonal_data: SeasonalData
@export var audio_config: GameAudioConfig = preload("res://modes/16bit/shared/audio/district_audio.tres")
@onready var overlay: Node2D = $Overlay
var city_mask: ShaderMaterial


func setup(controller: GameController) -> void:
	super(controller)
	start_season = initial_season
	hud = $MatchHUD
	hud.attach_window(game.get_node("InterfaceController/WindowHUD"))
	game.get_node("InterfaceController").add_text_background(hud.info)
	game.state_changed.connect(refresh)
	scenery = $City as CityScenery
	scenery.setup(self)
	game._visuals.wind_indicator.z_index = 101
	overlay.draw.connect(_draw_effects)
	game._audio.configure_district(audio_config, scenery.bell_pitch)


func _exit_tree() -> void:
	if is_instance_valid(game) and is_instance_valid(game._audio):
		game._audio.clear_district()


# Scenery adapters supplied by the environment.
func refresh() -> void:
	hud.refresh(scenery.location(season), seasonal_data.tints[season], game.phase == game.Phase.AIMING,
		game.confirmation == game.Confirmation.NONE, game.phase == game.Phase.MATCH_OVER,
		game.active_player_index)


func season_label() -> String:
	return scenery.season_label


func particles_label() -> String:
	return scenery.particles_label


func load_environment() -> void:
	var city := game.building_generator
	game._audio.play_district_theme(season)
	game._visuals.set_sun_night(AmbientPhase.is_night(season))
	game.get_node("../ViewportController").set_background_color(CityScenery.INK)
	if city_mask == null or city_mask.get_shader_parameter("destruction_mask") != city.destruction_texture:
		city_mask = city.create_destruction_material()
	bell = Vector2(460, 92)
	scenery.rebuild(season, city, city_mask)
	refresh()


func on_bell_hit() -> void:
	scenery.react_to_bell()


func on_match_impact() -> void:
	scenery.react_to_impact()


func advance_scenery(delta: float) -> void:
	var x := roundf(game._camera.position.x - game._camera_half_view().x)
	scenery.advance(delta, x, motion, particles, game._camera_half_view().x * 2.0, game.wind)


func begin_round() -> void:
	hud.clear_shots()
	trail.clear()
	burst_time = 2.0
	chime_time = 2.0
	bell_hit = false
	for band in game._visuals.bandanas:
		band.wind_direction = signi(game.wind)
		band.load_knot()
	season = (start_season + game.round_number - 1) % 4
	load_environment()


func handle(event: InputEvent) -> bool:
	if game.phase != game.Phase.AIMING:
		return false
	if event.is_action_pressed("season"):
		season = (season + 1) % 4
		start_season = posmod(season - game.round_number + 1, 4)
		load_environment()
	elif event.is_action_pressed("motion"):
		motion = not motion
	elif event.is_action_pressed("weather"):
		particles = not particles
	elif event.is_action_pressed("appearance_knot"):
		var band := game._visuals.bandanas[game.active_player_index]
		band.toggle_knot()
	elif not toggle_audio(event):
		return false
	game._update_hud()
	return true


func help_lines() -> PackedStringArray:
	return PackedStringArray([
		"[S] %s    [B] BANDANA    [K] KNOT    [P] MOTION %s" % [season_label(), on_off(motion)],
		"[F] %s %s    %s" % [particles_label(), on_off(particles), audio_help()],
	])


# The line under the score shows the hint.
func keys_hint() -> String:
	return ""


## Plays a district sound by its AudioKeys.DISTRICT_* key.
func cue(key: StringName) -> void:
	game._audio.play_district_cue(key)


func banana_apex() -> void:
	cue(AudioKeys.DISTRICT_APEX)


func banana_moved(from: Vector2, to: Vector2) -> void:
	check_bell(from, to)


# The brick sound plays for every impact instead.
func building_hit() -> void:
	pass


func victory_pose(step: int) -> void:
	if step == 0:
		cue(AudioKeys.DISTRICT_VICTORY)


func shakes_camera() -> bool:
	return motion


func launch(state: PlayerState) -> void:
	hud.record_shot(game.active_player_index, state.angle_degrees, state.velocity)
	trail.clear()
	bell_hit = false
	cue(AudioKeys.DISTRICT_SNAP)


func check_bell(start: Vector2, finish: Vector2) -> void:
	if bell_hit:
		return
	var nearest := Geometry2D.get_closest_point_to_segment(bell, start, finish)
	if nearest.distance_to(bell) < 14:
		bell_hit = true
		chime_time = 0
		on_bell_hit()
		cue(AudioKeys.DISTRICT_BELL)


func impact(point: Vector2) -> void:
	burst_time = 0
	burst_pos = point
	cue(AudioKeys.DISTRICT_BRICK)
	on_match_impact()


func _process(delta: float) -> void:
	if game.confirmation != game.Confirmation.NONE:
		return
	clock += delta
	if motion:
		weather_drift = CityScenery.advance_weather_drift(weather_drift, float(game.wind), delta)
	burst_time += delta
	chime_time += delta
	advance_scenery(delta)
	update_camera_view()
	if game.phase == game.Phase.PROJECTILE:
		var pos := game._visuals._banana.position
		if trail.is_empty() or pos.distance_to(trail.back()) > 4:
			trail.append(pos)
			if trail.size() > 12: trail.pop_front()
	elif not trail.is_empty():
		trail.pop_front()
	effects.queue_redraw()


func weather_particle_x(index: int, width: float) -> float:
	return fposmod(index*131+weather_drift+sin(clock+index)*8,width)


func update_camera_view() -> void:
	var x := roundf(game._camera.position.x - game._camera_half_view().x)
	scenery.advance(0.0, x, motion, particles, game._camera_half_view().x * 2.0, game.wind)
	overlay.queue_redraw()
	hud.update_margins(game._camera.position + game._camera.offset, game._camera_half_view(), game._world_size.y)


func _draw_effects() -> void:
	var x := roundf(game._camera.position.x - game._camera_half_view().x)
	var half_view := game._camera_half_view()
	var bottom := game._camera.position.y + game._camera.offset.y + half_view.y
	x = game._camera.position.x + game._camera.offset.x - half_view.x
	overlay.draw_rect(Rect2(x, bottom - 14.0, half_view.x * 2.0, 14.0), CityScenery.INK)
