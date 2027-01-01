extends ModeEnvironment

var hud: Node2D
## Season or time of day of the first round; each round moves on to the next.
@export_range(0, 3) var initial_season: int = 0
var season := 0
var motion := true
var particles := true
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
@onready var effects: Node2D = $Effects

func setup(controller: GameController) -> void:
	super(controller)
	start_season = initial_season
	hud = $MatchHUD
	hud.attach_window(game.get_node("InterfaceController/WindowHUD"))
	game.state_changed.connect(refresh)


func _exit_tree() -> void:
	if is_instance_valid(game) and is_instance_valid(game._audio):
		game._audio.clear_district()

# Scenery adapters supplied by the environment.
func refresh() -> void: pass
func season_label() -> String: return "SEASON"
func particles_label() -> String: return "PARTICLES"
func load_environment() -> void: pass
func on_bell_hit() -> void: pass
func on_match_impact() -> void: pass
func advance_scenery(_delta: float) -> void: pass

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
	elif event.is_action_pressed("music"):
		game._audio.set_music_enabled(not game._audio.music_enabled)
	elif event.is_action_pressed("sound"):
		game._audio.set_sound_enabled(not game._audio.sound_enabled)
	else:
		return false
	game._update_hud()
	return true


func help_lines() -> PackedStringArray:
	return PackedStringArray([
		"[S] %s    [B] BANDANA    [K] KNOT    [P] MOTION %s" % [season_label(), _on(motion)],
		"[F] %s %s    [M] MUSIC %s    [N] FX %s" % [particles_label(), _on(particles),
			_on(game._audio.music_enabled), _on(game._audio.sound_enabled)],
	])


# The line under the score shows the hint.
func keys_hint() -> String:
	return ""


func _on(value: bool) -> String:
	return "ON" if value else "OFF"


func cue(id: String) -> void:
	game._audio.play_district_cue(id)


func banana_apex() -> void:
	cue("apex")


func banana_moved(from: Vector2, to: Vector2) -> void:
	check_bell(from, to)


# The brick sound plays for every impact instead.
func building_hit() -> void:
	pass


func victory_pose(step: int) -> void:
	if step == 0:
		cue("victory")


func shakes_camera() -> bool:
	return motion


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
		on_bell_hit()
		cue("bell")


func impact(point: Vector2) -> void:
	burst_time = 0
	burst_pos = point
	cue("brick")
	on_match_impact()


func _process(delta: float) -> void:
	if game.confirmation != game.Confirmation.NONE:
		return
	clock += delta
	if motion:
		weather_drift += float(game.wind) * WEATHER_WIND_SPEED * delta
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

