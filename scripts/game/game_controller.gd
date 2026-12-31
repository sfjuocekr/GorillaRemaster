class_name GameController
extends Node

signal state_changed
signal victory_pose_started(winner_index: int, step: int)
signal exit_requested

enum Phase { AIMING, PROJECTILE, IMPACT_PAUSE, TURN_PAUSE, VICTORY_DANCE, ROUND_PAUSE, MATCH_OVER }
enum Confirmation { NONE, RESTART, EXIT }
enum ImpactResolution { NONE, MISS, GORILLA_HIT }

class ProjectileCollision:
	var gorilla_index: int = -1
	var building_impact: Variant = null

const District = preload("res://scripts/rivals/district.gd")
const DISTRICT_SCENE: PackedScene = preload("res://scenes/prototype/components/district.tscn")
var district: District
const CityDefinition = preload("res://scripts/rivals/city_definition.gd")
@export var city_definition: CityDefinition
@export_range(0, 3) var initial_season: int = 0
@export var classic_night := false
@export var sixteen_bit := false
@export_enum("Standard", "Glassgarden", "Ember Steps", "Polar Harbor") var biome := 0

const Defaults = preload("res://scripts/game/config/game_defaults.gd")
const CGA = preload("res://scripts/game/config/cga.gd")
const EGA = preload("res://scripts/game/config/ega.gd")
const EIGHT_BIT = preload("res://scripts/game/config/eight_bit.gd")
const RoundSky = preload("res://scripts/game/round_sky.gd")
const BACKGROUND_8BIT = preload("res://scenes/prototype/components/background_8bit.tscn")
@export var graphics_defaults: GraphicsDefaults
@export var aim_settings: AimDefaults
@export var gameplay_settings: GameplayDefaults
@export var impact_settings: ImpactDefaults
@export var audio_config: GameAudioConfig = preload("res://resources/audio/game_audio_config.tres")

const CGA_SCREEN_SIZE: Vector2 = CGA.SCREEN_SIZE
const EGA_SCREEN_SIZE: Vector2 = EGA.SCREEN_SIZE
const GameplayCamera = preload("res://scripts/game/gameplay_camera.gd")
const CAMERA_SCENE = preload("res://scenes/prototype/components/gameplay_camera.tscn")
const CAMERA_TOP_FRACTION := GameplayCamera.TOP_FRACTION
const CGA_SUN_COLOR: Color = CGA.SUN_COLOR
const EGA_SUN_COLOR: Color = EGA.SUN_COLOR

@export_group("Match")
@export var building_generator: BuildingSkylineGenerator
@export var world_root: Node2D
@export_range(1, 15) var round_count: int = Defaults.ROUND_COUNT
@export_range(1.0, 30.0, 0.1) var gravity: float = Defaults.GRAVITY
## Multiplies the width-adjusted projectile speed without changing the player's launch velocity.
@export_range(0.1, 4.0, 0.1) var banana_speed: float = 1.0

@export_group("Aim and velocity")
@export var aim_min: float = Defaults.AIM_MIN
@export var aim_max: float = Defaults.AIM_MAX
@export var aim_default: float = Defaults.AIM_DEFAULT
@export var velocity_min: float = Defaults.VELOCITY_MIN
@export var velocity_max: float = Defaults.VELOCITY_MAX
@export var velocity_default: float = Defaults.VELOCITY_DEFAULT

@export_group("Timing")
@export_range(0.001, 10.0, 0.001, "or_greater") var aim_repeat_initial_delay: float = 0.5
@export_range(0.001, 10.0, 0.001, "or_greater") var aim_repeat_interval: float = 0.125
@export_range(0.001, 10.0, 0.001, "or_greater") var impact_hold: float = 0.5
@export_range(0.001, 10.0, 0.001, "or_greater") var victory_pose_duration: float = 0.2
@export_range(1, 100) var victory_pose_count: int = 8
@export_range(0.001, 10.0, 0.001, "or_greater") var turn_pause: float = 0.45
@export_range(0.001, 10.0, 0.001, "or_greater") var round_pause: float = 1.35
@export_range(0.001, 10.0, 0.001, "or_greater") var banana_frame_duration: float = 0.1
@export_range(0.001, 10.0, 0.001, "or_greater") var idle_frame_duration: float = 0.5
@export_range(0.001, 10.0, 0.001, "or_greater") var impact_step_duration: float = 0.05
@export_range(0.001, 60.0, 0.001, "or_greater") var window_light_interval: float = 5.0
@export_group("Camera")
@export_range(1.0, 2.0, 0.05) var camera_zoom: float = 2.0:
	set(value):
		camera_zoom = clampf(value, 1.0, 2.0)
		if sixteen_bit and is_instance_valid(_camera) and _camera.is_inside_tree():
			_apply_camera_zoom()
@export var camera_follow_x: bool = true
@export var camera_follow_y: bool = true

@export_group("Players")
@export var player_one: PlayerState = PlayerState.new()
@export var player_two: PlayerState = PlayerState.new()

var menu_settings_applied: bool = false
var phase: Phase = Phase.AIMING
var confirmation: Confirmation = Confirmation.NONE
var match_seed: int = -1
var first_player := 0
var last_round_loser := 0
var replay_available := true
var initial_seed: int = -1
var _match_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var round_number: int = 1
var active_player_index: int = 0
var wind: int = 0
var gorilla_positions: Array[Vector2] = []
var _screen_size: Vector2 = EGA_SCREEN_SIZE
var _world_size: Vector2 = EGA_SCREEN_SIZE
var _sun_color: Color = EGA_SUN_COLOR
var _gravity_scale: float = 1.0
var _explosion_radius: float = 10.5
var _is_cga: bool = false
var _is_8bit: bool = false

@onready var theme_controller: ThemeController = $ThemeController
var state_controller: Node
var _sky: RoundSky
var _starting_phase: int
var _theme_rng := RandomNumberGenerator.new()
var _last_tracks: Dictionary = {}
var _visuals: GameVisuals
var _camera: GameplayCamera
var _camera_target: Vector2:
	get: return _camera.target
var _projectile_velocity: Vector2:
	get: return _visuals._banana.velocity
	set(value): _visuals._banana.velocity = value
var _projectile_owner: int = 0
var _projectile_elapsed: float:
	get: return _visuals._banana.elapsed
	set(value): _visuals._banana.elapsed = value
var _phase_timer: float = 0.0
var _impact_resolution: ImpactResolution = ImpactResolution.NONE
var _impact_camera_x: float = 0.0
var _impact_camera_y: float = 0.0
var _impact_elapsed: float = 0.0
var _shot_resolver = preload("res://scripts/game/shot_resolver.gd").new()
var _owner_was_cleared: bool:
	get: return _shot_resolver.owner_was_cleared
	set(value): _shot_resolver.owner_was_cleared = value
var _victory_winner: int = -1
var _victory_step: int = 0
var shared_audio: AudioController
@onready var _audio: AudioController = shared_audio if shared_audio != null else $AudioController
var _aim = preload("res://scripts/game/aim_controller.gd").new()
var _round = preload("res://scripts/game/round_controller.gd").new()


func _ready() -> void:
	_round.game = self
	_round.victory_pose_started.connect(victory_pose_started.emit)
	add_child(_shot_resolver)
	_aim.aim_changed.connect(_update_hud)
	_aim.shot_requested.connect(_on_shot_requested)
	# Running a mode directly skips the main scene and its shared state.
	if state_controller == null:
		state_controller = preload("res://scripts/game/state_controller.gd").new()
		add_child(state_controller)
		exit_requested.connect(_return_to_menu)
	if building_generator == null:
		push_error("GameController requires a BuildingSkylineGenerator reference.")
		return
	if world_root == null:
		push_error("GameController requires a GameWorld render root.")
		return
	if player_one == null:
		player_one = PlayerState.new()
	if player_two == null:
		player_two = PlayerState.new()
	# Resource presets are opt-in so existing per-scene Inspector overrides survive.
	_apply_resource_settings()
	# Players are mutable runtime state, never the authored resource itself.
	player_one = player_one.duplicate(true) as PlayerState
	player_two = player_two.duplicate(true) as PlayerState
	if state_controller.pending_match_setup:
		round_count = state_controller.round_count
		gravity = state_controller.gravity
		initial_seed = state_controller.initial_seed
		player_one.player_name = state_controller.player_names[0]
		player_two.player_name = state_controller.player_names[1]
		menu_settings_applied = true
		state_controller.pending_match_setup = false
	if player_one == player_two:
		player_two = player_two.duplicate() as PlayerState
	if not menu_settings_applied and player_one.player_name == "Player":
		player_one.player_name = "Player 1"
	if not menu_settings_applied and player_two.player_name == "Player":
		player_two.player_name = "Player 2"
	_configure_video_mode()
	building_generator.classic_night = classic_night
	_visuals = world_root.get_node("RuntimeGameVisuals") as GameVisuals
	_shot_resolver.configure(_visuals, building_generator)
	_visuals.banana_frame_duration = banana_frame_duration
	_visuals.idle_frame_duration = idle_frame_duration
	_visuals.impact_step_duration = impact_step_duration
	building_generator.window_light_interval = window_light_interval
	_visuals.sixteen_bit = sixteen_bit
	_visuals.classic_night = classic_night
	_visuals.configure(world_root, _is_cga, _screen_size, _world_size.x * 0.5, _sun_color, _is_8bit)
	_configure_camera()
	if sixteen_bit:
		district = DISTRICT_SCENE.instantiate() as District
		world_root.add_child(district)
		district.setup(self)
	if _is_8bit:
		_theme_rng.randomize()
		if not sixteen_bit:
			_sky = BACKGROUND_8BIT.instantiate()
			_sky.state = theme_controller
			_sky.name = "RoundSky"
			world_root.add_child(_sky)
	_match_rng.randomize()
	start_match(initial_seed)


func _apply_resource_settings() -> void:
	if aim_settings != null:
		aim_min = aim_settings.aim_min
		aim_max = aim_settings.aim_max
		aim_default = aim_settings.aim_default
		velocity_min = aim_settings.velocity_min
		velocity_max = aim_settings.velocity_max
		velocity_default = aim_settings.velocity_default
		aim_repeat_initial_delay = aim_settings.repeat_initial_delay
		aim_repeat_interval = aim_settings.repeat_interval
	if gameplay_settings != null:
		round_count = gameplay_settings.round_count
		gravity = gameplay_settings.gravity
		banana_speed = gameplay_settings.banana_speed
		victory_pose_duration = gameplay_settings.victory_pose_duration
		victory_pose_count = gameplay_settings.victory_pose_count
		turn_pause = gameplay_settings.turn_pause
		round_pause = gameplay_settings.round_pause
		banana_frame_duration = gameplay_settings.banana_frame_duration
		idle_frame_duration = gameplay_settings.idle_frame_duration
		window_light_interval = gameplay_settings.window_light_interval
	if impact_settings != null:
		impact_hold = impact_settings.hold
		impact_step_duration = impact_settings.step_duration


func _process(delta: float) -> void:
	if sixteen_bit and is_instance_valid(_camera) and not _camera.zoom.is_equal_approx(Vector2.ONE * camera_zoom):
		_apply_camera_zoom()
	_visuals._advance_impact(delta)
	if _is_8bit and not district:
		building_generator.advance_window_lighting(delta)
	if confirmation != Confirmation.NONE:
		return
	if phase == Phase.AIMING:
		_visuals.advance_idle(delta)
		_aim.advance(delta, self)
	else:
		_aim.clear()
	if phase == Phase.PROJECTILE:
		_advance_projectile(delta)
	else:
		_round.advance(delta)


func _input(event: InputEvent) -> void:
	_aim.release(event)

func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if confirmation != Confirmation.NONE:
		if event.is_action_pressed("confirm_no"):
			confirmation = Confirmation.NONE
			_update_hud()
		elif event.is_action_pressed("confirm_yes"):
			var action: Confirmation = confirmation
			confirmation = Confirmation.NONE
			if action == Confirmation.RESTART:
				start_match()
			else:
				_update_hud()
				exit_requested.emit()
		get_viewport().set_input_as_handled()
		return
	if phase == Phase.MATCH_OVER and event.is_action_pressed("replay"):
		if replay_available:
			start_match(match_seed, true)
		get_viewport().set_input_as_handled()
		return
	if district and district.handle(event):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("restart") or event.is_action_pressed("menu_exit"):
		confirmation = Confirmation.RESTART if event.is_action_pressed("restart") else Confirmation.EXIT
		_aim.clear()
		_update_hud()
		get_viewport().set_input_as_handled()
		return
	if phase != Phase.AIMING:
		return
	if event.is_action_pressed("appearance") and _is_8bit:
		_visuals.bandanas[active_player_index].cycle()
		_update_hud()
	elif _aim.handle(event, self):
		pass
	else:
		return
	get_viewport().set_input_as_handled()


func _on_shot_requested(player_index: int) -> void:
	if confirmation == Confirmation.NONE and phase == Phase.AIMING and player_index == active_player_index:
		_fire_shot()

func start_match(seed_override: int = -1, same_roofs: bool = false) -> void:
	_round.start_match(seed_override, same_roofs)


func match_loser() -> int:
	return _round.match_loser()


func _return_to_menu() -> void:
	get_tree().call_deferred("change_scene_to_file", "res://scenes/prototype/prototype_gorilla_game.tscn")


func _begin_round() -> void:
	_aim.clear()
	player_one.angle_degrees = clampf(aim_default, aim_min, aim_max)
	player_two.angle_degrees = clampf(aim_default, aim_min, aim_max)
	player_one.velocity = clampf(velocity_default, velocity_min, velocity_max)
	player_two.velocity = clampf(velocity_default, velocity_min, velocity_max)
	_visuals._reset_impact()
	phase = Phase.AIMING
	_reset_sun_after_shot()
	var round_seed: int = int((match_seed + (round_number - 1) * 7919) % 2147483647)
	building_generator.random_seed = round_seed
	building_generator.regenerate()
	if _is_8bit and not district:
		_apply_round_theme()
	wind = building_generator.wind
	_place_gorillas()
	if district:
		district.begin_round()
	if is_instance_valid(_visuals._banana):
		_visuals.set_projectile_visible(false)
	_update_hud()
	if is_instance_valid(_camera):
		_update_camera_wind()
	else:
		_visuals.wind_indicator.update_wind(wind, -1.0, _building_bottom())


func _apply_round_theme() -> void:
	var time_of_day := (_starting_phase + round_number - 1) % audio_config.phase_playlists.size()
	theme_controller.set_phase(time_of_day)
	_sky.apply_phase(building_generator, _visuals)
	get_node("../ViewportController").set_background_color(theme_controller.window_color())
	var playlist: MusicPlaylist = audio_config.phase_playlists[time_of_day]
	var choices: Array[AudioStream] = playlist.tracks.duplicate()
	if choices.size() > 1:
		choices.erase(_last_tracks.get(time_of_day))
	if choices.is_empty():
		push_error("Music playlist is empty for phase %d" % time_of_day)
		return
	var track: AudioStream = choices[_theme_rng.randi_range(0, choices.size() - 1)]
	_last_tracks[time_of_day] = track
	var music: AudioStreamPlayer = _audio.get_node("Music")
	var playback_stream: AudioStream = track
	if track is AudioStreamWAV and track.loop_mode != playlist.wav_loop_mode:
		playback_stream = track.duplicate()
		playback_stream.loop_mode = playlist.wav_loop_mode
	elif track is AudioStreamOggVorbis and track.loop != playlist.ogg_loop:
		playback_stream = track.duplicate()
		playback_stream.loop = playlist.ogg_loop
	music.stream = playback_stream
	music.play()


func _configure_video_mode() -> void:
	_is_cga = building_generator.source_mode == 0
	_is_8bit = building_generator.source_mode == 2
	var mode: GraphicsDefaults = graphics_defaults if graphics_defaults != null else GraphicsDefaults.for_mode(building_generator.source_mode)
	_screen_size = mode.screen_size
	_world_size = mode.world_size
	_sun_color = mode.moon_color if classic_night else mode.sun_color
	_gravity_scale = _screen_size.y / EGA_SCREEN_SIZE.y
	_explosion_radius = mode.explosion_radius


func _configure_camera() -> void:
	_camera = world_root.get_node_or_null("GameplayCamera") as GameplayCamera
	if _camera == null:
		_camera = CAMERA_SCENE.instantiate() as GameplayCamera
		world_root.add_child(_camera)
	_camera.configure(_screen_size, _world_size, sixteen_bit)
	if sixteen_bit:
		_apply_camera_zoom()
	_set_camera_target(_screen_size.x * 0.5)


func _apply_camera_zoom() -> void:
	_camera.apply_zoom(camera_zoom)
	_update_camera_wind()
	if is_instance_valid(district):
		district.update_camera_view()

func _place_gorillas() -> void:
	var buildings: Array[Rect2i] = building_generator.generated_buildings
	if buildings.size() < 4:
		push_error("The building generator did not create enough buildings for the players.")
		return
	var left_building_index: int = building_generator.next_source_random(2)
	var right_building_index: int = buildings.size() - 1 - building_generator.next_source_random(2)
	gorilla_positions = [
		_gorilla_position_for_building(buildings[left_building_index], buildings[left_building_index + 1]),
		_gorilla_position_for_building(buildings[right_building_index], buildings[right_building_index + 1]),
	]
	_visuals.place_gorillas(gorilla_positions)
	_focus_active_player()


func _building_bottom() -> float:
	if building_generator.neon_street:
		return EIGHT_BIT.BOTTOM_LINE + 1.0
	var bottom := 0.0
	for bounds: Rect2i in building_generator.generated_buildings:
		bottom = maxf(bottom, float(bounds.end.y))
	return bottom


func _camera_half_view() -> Vector2:
	return _camera.half_view()


func _camera_center_for(target_x: float) -> float:
	return _camera.center_x(target_x)


func _camera_center_y_for(target_y: float) -> float:
	return _camera.center_y(target_y)


func _update_camera_wind() -> void:
	var center := _camera.position + _camera.offset
	var bottom := center.y + _camera_half_view().y if sixteen_bit else -1.0
	_visuals.wind_indicator.update_wind(wind, center.x, _building_bottom(), bottom)


func _set_camera_target(target_x: float, target_y: float = INF) -> void:
	if not is_instance_valid(_camera):
		return
	_camera.aim(target_x, target_y)
	_update_camera_wind()


func _focus_active_player() -> void:
	if not _is_8bit or gorilla_positions.size() <= active_player_index:
		return
	_camera.stop_tracking()
	_set_camera_target(gorilla_positions[active_player_index].x, gorilla_positions[active_player_index].y - _camera.subject_headroom)


func _gorilla_position_for_building(building: Rect2i, next_building: Rect2i) -> Vector2:
	var center_x: float = float(building.position.x) + float(next_building.position.x - building.position.x) / 2.0
	if not _is_8bit:
		center_x += 1.0
	return Vector2(center_x, float(building.position.y) - _visuals.gorilla_frame_size().y * 0.5)


func _fire_shot() -> void:
	_aim.clear()
	_reset_sun_after_shot()
	_projectile_owner = active_player_index
	var state: PlayerState = _player(_projectile_owner)
	_owner_was_cleared = false
	_visuals.start_projectile(_projectile_owner, state.angle_degrees, state.velocity, _gravity_scale)
	if _is_8bit:
		_camera.begin_flight()
	phase = Phase.PROJECTILE
	if district:
		district.launch(state)
	else:
		_audio.play_cue(931)
	_update_hud()


func _advance_projectile(delta: float) -> void:
	# One CGA-sized simulation step per 320 visible pixels, independent of window scaling.
	var steps := maxi(1, roundi(_screen_size.x / CGA_SCREEN_SIZE.x))
	_visuals._banana.advance_spin(delta, _visuals.banana_frame_duration)
	for step: int in range(steps):
		_step_projectile(delta * banana_speed)
		if phase != Phase.PROJECTILE:
			break


func _step_projectile(delta: float) -> void:
	var previous: Vector2 = _visuals._banana.position
	var acceleration := Vector2(float(wind) / 5.0, gravity * _gravity_scale)
	var ascending := _projectile_velocity.y < 0
	var next_position := _visuals._banana.integrate(delta, acceleration)
	if district and ascending and _projectile_velocity.y >= 0:
		district.cue("apex")
	state_controller.capture(self)
	var collision: ProjectileCollision = _sample_projectile_segment(previous, next_position)
	if collision.gorilla_index >= 0:
		_resolve_gorilla_hit(collision.gorilla_index)
		return
	if collision.building_impact != null:
		if not district:
			_audio.play_cue(267)
		_clear_crater(collision.building_impact)
		_visuals._start_impact(collision.building_impact)
		_visuals.set_projectile_visible(false)
		_reset_sun_after_shot()
		_begin_impact_pause(collision.building_impact, ImpactResolution.MISS)
		return
	if district:
		district.check_bell(previous, next_position)
	_visuals._banana.position = next_position
	if _projectile_left_world(next_position):
		_resolve_miss()
		return
	if _is_8bit:
		_follow_banana(next_position.x, next_position.y)


func _follow_banana(x: float, y: float = INF) -> void:
	var direction := 1.0 if _projectile_owner == 0 else -1.0
	_camera.follow(Vector2(x, y), direction, _projectile_elapsed, camera_follow_x, camera_follow_y)
	_update_camera_wind()


func _projectile_left_world(position: Vector2) -> bool:
	return _shot_resolver.projectile_left_world(position, _world_size)


func _sample_projectile_segment(previous: Vector2, next_position: Vector2) -> ProjectileCollision:
	return _shot_resolver.sample_segment(previous, next_position, _projectile_owner, gorilla_positions.size())


func _gorilla_at_sample(point: Vector2) -> int:
	return _shot_resolver.gorilla_at_sample(point, _projectile_owner, gorilla_positions.size())


func _resolve_gorilla_hit(index: int) -> void:
	_audio.play_cue(475)
	_reset_sun_after_shot()
	_visuals.set_projectile_visible(false)
	var winner: int = _round.score_hit(index)
	_visuals.hide_gorilla(index)
	var center: Vector2 = _visuals.gorilla_collision_bounds(index).get_center()
	building_generator.clear_radius(center, _visuals.hit_burst_radius())
	_visuals.start_hit_burst(center)
	_begin_impact_pause(center, ImpactResolution.GORILLA_HIT, winner)
	_update_hud()



func _begin_impact_pause(center: Vector2, resolution: ImpactResolution, winner: int = -1) -> void:
	_round._begin_impact_pause(center, resolution, winner)


func _advance_impact_pause(delta: float) -> void:
	_round._advance_impact_pause(delta)


func _apply_impact_camera_shake() -> void:
	if not is_instance_valid(_camera):
		return
	_camera.apply_impact_shake(_impact_elapsed, _phase_timer / impact_hold, not district or district.motion)
	_update_camera_wind()


func _start_victory_dance(winner: int) -> void:
	_round._start_victory_dance(winner)


func _show_victory_pose() -> void:
	_round._show_victory_pose()


func _advance_victory_dance(delta: float) -> void:
	_round._advance_victory_dance(delta)


func _clear_crater(center: Vector2) -> void:
	building_generator.clear_radius(center, _explosion_radius)


func _resolve_miss() -> void:
	_round._resolve_miss()


func _check_sun_sample(point: Vector2) -> void:
	_shot_resolver.check_sun_sample(point)


func _reset_sun_after_shot() -> void:
	_shot_resolver.reset_sun()


func _handoff_turn(next_player: int = -1) -> void:
	_round._handoff_turn(next_player)


func _player(index: int) -> PlayerState:
	return player_one if index == 0 else player_two


func _update_hud() -> void:
	state_controller.capture(self)
	state_changed.emit()
