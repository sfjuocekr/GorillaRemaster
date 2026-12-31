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
var district: District
@export var classic_night := false
@export var sixteen_bit := false
@export_enum("Standard", "Glassgarden", "Ember Steps", "Polar Harbor") var biome := 0

const Defaults = preload("res://scripts/game/config/game_defaults.gd")
const CGA = preload("res://scripts/game/config/cga.gd")
const EGA = preload("res://scripts/game/config/ega.gd")
const EIGHT_BIT = preload("res://scripts/game/config/eight_bit.gd")
const RoundSky = preload("res://scripts/game/round_sky.gd")
const PLAYLISTS := [
	["first-light", "early-bird"],
	["rooftops", "high-noon", "kite-race", "fruit-market"],
	["afterglow", "last-tram"],
	["moonwalk", "neon-chase", "midnight-express", "satellite-glow"],
]

const CGA_SCREEN_SIZE: Vector2 = CGA.SCREEN_SIZE
const EGA_SCREEN_SIZE: Vector2 = EGA.SCREEN_SIZE
const CAMERA_BLEND_RADIUS := 12.0
const CAMERA_VERTICAL_BLEND_DURATION := 0.1
const CAMERA_TOP_FRACTION := 0.18
const CAMERA_SUBJECT_HEADROOM := 32.0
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

@export_group("Impact Shake")
@export var impact_shake_amplitude: float = 2.0
@export var impact_shake_frequency: float = 12.0
@export var impact_shake_x_enabled: bool = true
@export var impact_shake_y_enabled: bool = false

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
@onready var state_controller: Node = get_tree().root.find_child("StateController", true, false)
var _sky: RoundSky
var _starting_phase: int
var _theme_rng := RandomNumberGenerator.new()
var _last_tracks: Dictionary = {}
var _visuals: GameVisuals
var _camera: Camera2D
var _camera_target := Vector2.ZERO
var _camera_flight_tracking := false
var _launch_camera_x: float
var _launch_camera_y: float
var _launch_target_y: float
var _camera_follow_elapsed: float
var _blending_launch := false
var _projectile_velocity: Vector2 = Vector2.ZERO
var _projectile_owner: int = 0
var _projectile_elapsed: float = 0.0
var _spin_elapsed := 0.0
var _spin_rate := 1.0
var _phase_timer: float = 0.0
var _impact_resolution: ImpactResolution = ImpactResolution.NONE
var _impact_camera_x: float = 0.0
var _impact_camera_y: float = 0.0
var _impact_elapsed: float = 0.0
var _owner_was_cleared: bool = false
var _sun_hit_this_shot: bool = false
var _shot_in_sun: bool = false
var _victory_winner: int = -1
var _victory_step: int = 0
@onready var _audio: AudioController = $AudioController
var _held_arrows: Dictionary = {}


func _ready() -> void:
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
	_visuals = GameVisuals.new()
	_visuals.banana_frame_duration = banana_frame_duration
	_visuals.idle_frame_duration = idle_frame_duration
	_visuals.impact_step_duration = impact_step_duration
	building_generator.window_light_interval = window_light_interval
	_visuals.sixteen_bit = sixteen_bit
	_visuals.classic_night = classic_night
	_visuals.configure(world_root, _is_cga, _screen_size, _world_size.x * 0.5, _sun_color, _is_8bit)
	_configure_camera()
	if _is_8bit:
		_theme_rng.randomize()
		if sixteen_bit:
			district = District.new()
			world_root.add_child(district)
			district.setup(self)
		else:
			_sky = RoundSky.new()
			_sky.state = theme_controller
			_sky.name = "RoundSky"
			_sky.z_index = -10
			world_root.add_child(_sky)
	_match_rng.randomize()
	start_match(initial_seed)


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
		_repeat_aim(delta)
	else:
		_held_arrows.clear()
	if phase == Phase.VICTORY_DANCE:
		_advance_victory_dance(delta)
	elif phase == Phase.IMPACT_PAUSE:
		_advance_impact_pause(delta)
	elif phase == Phase.TURN_PAUSE or phase == Phase.ROUND_PAUSE:
		_phase_timer -= delta
		if _phase_timer <= 0.0:
			if phase == Phase.ROUND_PAUSE:
				if round_number >= round_count:
					phase = Phase.MATCH_OVER
				else:
					round_number += 1
					_begin_round()
			else:
				phase = Phase.AIMING
			_update_hud()
	elif phase == Phase.PROJECTILE:
		_advance_projectile(delta)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and not event.pressed:
		_held_arrows.erase(event.keycode)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = (event as InputEventKey).keycode
	if confirmation != Confirmation.NONE:
		if key == KEY_N:
			confirmation = Confirmation.NONE
			_update_hud()
		elif key == KEY_Y:
			var action: Confirmation = confirmation
			confirmation = Confirmation.NONE
			if action == Confirmation.RESTART:
				start_match()
			else:
				_update_hud()
				exit_requested.emit()
		get_viewport().set_input_as_handled()
		return
	if phase == Phase.MATCH_OVER and key == KEY_T:
		if replay_available:
			start_match(match_seed, true)
		get_viewport().set_input_as_handled()
		return
	if district and district.handle(key):
		get_viewport().set_input_as_handled()
		return
	if key == KEY_R or key == KEY_E:
		confirmation = Confirmation.RESTART if key == KEY_R else Confirmation.EXIT
		_held_arrows.clear()
		_update_hud()
		get_viewport().set_input_as_handled()
		return
	if phase != Phase.AIMING:
		return
	if key == KEY_B and _is_8bit:
		_visuals.bandanas[active_player_index].cycle()
		_update_hud()
	elif key in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		if not _held_arrows.has(key):
			_held_arrows[key] = aim_repeat_initial_delay
			_adjust_aim(key)
	elif key in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		_fire_shot()
	else:
		return
	get_viewport().set_input_as_handled()


func _repeat_aim(delta: float) -> void:
	for key: Key in _held_arrows.keys():
		var remaining: float = _held_arrows[key] - delta
		while remaining <= 0.0:
			_adjust_aim(key)
			remaining += aim_repeat_interval
		_held_arrows[key] = remaining


func _adjust_aim(key: Key) -> void:
	var state: PlayerState = _player(active_player_index)
	match key:
		KEY_LEFT:
			state.angle_degrees = clampf(state.angle_degrees + (1.0 if active_player_index == 0 else -1.0), aim_min, aim_max)
		KEY_RIGHT:
			state.angle_degrees = clampf(state.angle_degrees + (-1.0 if active_player_index == 0 else 1.0), aim_min, aim_max)
		KEY_DOWN:
			state.velocity = clampf(state.velocity - 1.0, velocity_min, velocity_max)
		KEY_UP:
			state.velocity = clampf(state.velocity + 1.0, velocity_min, velocity_max)
	_update_hud()


func start_match(seed_override: int = -1, same_roofs: bool = false) -> void:
	if phase == Phase.MATCH_OVER:
		first_player = match_loser()
	replay_available = not same_roofs
	confirmation = Confirmation.NONE
	var next_seed: int = seed_override
	if next_seed < 0:
		next_seed = _match_rng.randi_range(0, 2147483646)
		while next_seed == match_seed:
			next_seed = _match_rng.randi_range(0, 2147483646)
	match_seed = next_seed
	if _is_8bit:
		_starting_phase = _theme_rng.randi_range(0, PLAYLISTS.size() - 1)
	if is_instance_valid(_audio):
		_audio.stop_all()
	_victory_winner = -1
	_impact_resolution = ImpactResolution.NONE
	_impact_elapsed = 0.0
	if is_instance_valid(_camera):
		_camera.offset = Vector2.ZERO
	if player_one == null:
		player_one = PlayerState.new()
	if player_two == null:
		player_two = PlayerState.new()
	player_one.reset_score()
	player_two.reset_score()
	round_number = 1
	active_player_index = first_player
	_begin_round()


func match_loser() -> int:
	if player_one.score == player_two.score:
		return last_round_loser
	return 0 if player_one.score < player_two.score else 1


func _return_to_menu() -> void:
	get_tree().call_deferred("change_scene_to_file", "res://scenes/prototype/prototype_main_menu.tscn")


func _begin_round() -> void:
	_held_arrows.clear()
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
		_visuals._update_wind_visual(wind, -1.0, _building_bottom())


func _apply_round_theme() -> void:
	var time_of_day := (_starting_phase + round_number - 1) % PLAYLISTS.size()
	theme_controller.set_phase(time_of_day)
	_sky.apply_phase(building_generator, _visuals)
	get_node("../ViewportController").set_background_color(theme_controller.window_color())
	var choices: Array = PLAYLISTS[time_of_day].duplicate()
	choices.erase(_last_tracks.get(time_of_day, ""))
	var track: String = choices[_theme_rng.randi_range(0, choices.size() - 1)]
	_last_tracks[time_of_day] = track
	var music: AudioStreamPlayer = _audio.get_node("Music")
	music.stream = load("res://assets/8bit/audio/%s.wav" % track)
	music.play()


func _configure_video_mode() -> void:
	_is_cga = building_generator.source_mode == 0
	_is_8bit = building_generator.source_mode == 2
	var mode: GDScript = EIGHT_BIT if _is_8bit else (CGA if _is_cga else EGA)
	_screen_size = mode.SCREEN_SIZE
	_world_size = mode.WORLD_SIZE
	_sun_color = mode.MOON_COLOR if classic_night else mode.SUN_COLOR
	_gravity_scale = _screen_size.y / EGA_SCREEN_SIZE.y
	_explosion_radius = mode.EXPLOSION_RADIUS


func _configure_camera() -> void:
	_camera = Camera2D.new()
	_camera.name = "GameplayCamera"
	_camera.enabled = true
	_camera.position_smoothing_enabled = false
	_camera.limit_left = 0
	_camera.limit_right = int(_world_size.x)
	_camera.limit_top = 0
	_camera.limit_bottom = int(_world_size.y)
	world_root.add_child(_camera)
	if sixteen_bit:
		_apply_camera_zoom()
	_set_camera_target(_screen_size.x * 0.5)


func _apply_camera_zoom() -> void:
	_camera.zoom = Vector2.ONE * camera_zoom
	var margin := maxf(0.0, _camera_half_view().y - _world_size.y * 0.5)
	_camera.limit_top = floori(-margin) if margin > 0.0 else 0
	_camera.limit_bottom = ceili(_world_size.y + margin)
	_set_camera_target(_camera_target.x, _camera_target.y)
	_camera.force_update_scroll()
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
	if sixteen_bit and is_instance_valid(_camera):
		return Vector2(_camera.get_viewport().get_visible_rect().size) / _camera.zoom * 0.5
	return _screen_size * 0.5


func _camera_center_for(target_x: float) -> float:
	var half_width := _camera_half_view().x
	return clampf(target_x, half_width, maxf(half_width, _world_size.x - half_width))


func _camera_center_y_for(target_y: float) -> float:
	var half_height := _camera_half_view().y
	if half_height * 2.0 >= _world_size.y:
		return _world_size.y * 0.5
	var bottom_aligned := _world_size.y - half_height
	var top_inset := 2.0 * half_height * CAMERA_TOP_FRACTION if _camera_flight_tracking else 0.0
	return clampf(target_y + half_height - top_inset, half_height, bottom_aligned)


func _update_camera_wind() -> void:
	var center := _camera.position + _camera.offset
	var bottom := center.y + _camera_half_view().y if sixteen_bit else -1.0
	_visuals._update_wind_visual(wind, center.x, _building_bottom(), bottom)


func _set_camera_target(target_x: float, target_y: float = INF) -> void:
	if not is_instance_valid(_camera):
		return
	var y := target_y if sixteen_bit and target_y != INF else _screen_size.y * 0.5
	_camera_target = Vector2(target_x, y)
	_camera.position = Vector2(_camera_center_for(target_x), _camera_center_y_for(y) if sixteen_bit else y)
	_update_camera_wind()


func _focus_active_player() -> void:
	if not _is_8bit or gorilla_positions.size() <= active_player_index:
		return
	_blending_launch = false
	_camera_flight_tracking = false
	_set_camera_target(gorilla_positions[active_player_index].x, gorilla_positions[active_player_index].y - CAMERA_SUBJECT_HEADROOM)


func _gorilla_position_for_building(building: Rect2i, next_building: Rect2i) -> Vector2:
	var center_x: float = float(building.position.x) + float(next_building.position.x - building.position.x) / 2.0
	if not _is_8bit:
		center_x += 1.0
	return Vector2(center_x, float(building.position.y) - _visuals.gorilla_frame_size().y * 0.5)


func _fire_shot() -> void:
	_held_arrows.clear()
	_reset_sun_after_shot()
	_projectile_owner = active_player_index
	var state: PlayerState = _player(_projectile_owner)
	var direction: float = 1.0 if _projectile_owner == 0 else -1.0
	var angle: float = deg_to_rad(state.angle_degrees)
	_projectile_velocity = Vector2(direction * cos(angle), -sin(angle) * _gravity_scale) * state.velocity
	_projectile_elapsed = 0.0
	_spin_elapsed = 0.0
	_spin_rate = clampf(state.velocity / 60.0, 0.5, 1.5) if _is_8bit else 1.0
	_owner_was_cleared = false
	_visuals.start_projectile(_projectile_owner)
	if _is_8bit:
		_launch_camera_x = _camera.position.x
		_launch_camera_y = _camera.position.y
		_launch_target_y = _camera_target.y
		_camera_follow_elapsed = 0.0
		_blending_launch = true
	phase = Phase.PROJECTILE
	if district:
		district.launch(state)
	else:
		_audio.play_cue(931)
	_update_hud()


func _advance_projectile(delta: float) -> void:
	# One CGA-sized simulation step per 320 visible pixels, independent of window scaling.
	var steps := maxi(1, roundi(_screen_size.x / CGA_SCREEN_SIZE.x))
	_spin_elapsed += delta * _spin_rate
	_visuals.animate_projectile(_spin_elapsed)
	for step: int in range(steps):
		_step_projectile(delta * banana_speed)
		if phase != Phase.PROJECTILE:
			break


func _step_projectile(delta: float) -> void:
	var previous: Vector2 = _visuals._banana.position
	var acceleration := Vector2(float(wind) / 5.0, gravity * _gravity_scale)
	var next_position: Vector2 = previous + _projectile_velocity * delta + 0.5 * acceleration * delta * delta
	if district and _projectile_velocity.y < 0 and _projectile_velocity.y + acceleration.y * delta >= 0:
		district.cue("apex")
	_projectile_velocity += acceleration * delta
	_projectile_elapsed += delta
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
	var target_x := x
	var target_y := y if y != INF else _launch_camera_y
	if _blending_launch:
		var direction := 1.0 if _projectile_owner == 0 else -1.0
		var distance := direction * (x - _launch_camera_x)
		if distance < CAMERA_BLEND_RADIUS:
			var travel := maxf(0.0, distance + CAMERA_BLEND_RADIUS)
			target_x = _launch_camera_x + direction * travel * travel / (4.0 * CAMERA_BLEND_RADIUS)
		else:
			_blending_launch = false
	if sixteen_bit:
		_camera_flight_tracking = camera_follow_y
		if not camera_follow_x:
			target_x = _launch_camera_x
		if not camera_follow_y:
			target_y = _launch_target_y
		var previous_y := _camera.position.y
		var elapsed := maxf(0.0, _projectile_elapsed - _camera_follow_elapsed)
		_camera_follow_elapsed = _projectile_elapsed
		_set_camera_target(target_x, target_y)
		if camera_follow_y and _camera_half_view().y * 2.0 < _world_size.y:
			_camera.position.y = lerpf(previous_y, _camera.position.y, 1.0 - exp(-elapsed / CAMERA_VERTICAL_BLEND_DURATION))
			_update_camera_wind()
		return
	_set_camera_target(target_x, target_y)


func _projectile_left_world(position: Vector2) -> bool:
	return position.x < -12.0 or position.x > _world_size.x + 12.0 or position.y > _world_size.y + 12.0


func _sample_projectile_segment(previous: Vector2, next_position: Vector2) -> ProjectileCollision:
	var collision: ProjectileCollision = ProjectileCollision.new()
	var sample_count: int = maxi(1, int(ceil(previous.distance_to(next_position) / 4.0)))
	var segment_start: Vector2 = previous
	for sample_index: int in range(1, sample_count + 1):
		var point: Vector2 = previous.lerp(next_position, float(sample_index) / float(sample_count))
		_check_sun_sample(point)
		collision.gorilla_index = _gorilla_at_sample(point)
		if collision.gorilla_index >= 0:
			return collision
		var impact: Variant = building_generator.first_solid_on_segment(segment_start, point)
		if impact != null:
			collision.building_impact = impact
			return collision
		segment_start = point
	return collision


func _gorilla_at_sample(point: Vector2) -> int:
	for index: int in range(gorilla_positions.size()):
		var bounds: Rect2 = _visuals.gorilla_collision_bounds(index)
		if index == _projectile_owner and not _owner_was_cleared:
			if not bounds.has_point(point):
				_owner_was_cleared = true
			continue
		if bounds.has_point(point):
			return index
	return -1


func _resolve_gorilla_hit(index: int) -> void:
	if not district or district.sound:
		_audio.play_cue(475)
	_reset_sun_after_shot()
	_visuals.set_projectile_visible(false)
	var winner: int = 1 - index if index == _projectile_owner else _projectile_owner
	_player(winner).score += 1
	last_round_loser = index
	_visuals.hide_gorilla(index)
	var center: Vector2 = _visuals.gorilla_collision_bounds(index).get_center()
	building_generator.clear_radius(center, _visuals.hit_burst_radius())
	_visuals.start_hit_burst(center)
	_begin_impact_pause(center, ImpactResolution.GORILLA_HIT, winner)
	_update_hud()



func _begin_impact_pause(center: Vector2, resolution: ImpactResolution, winner: int = -1) -> void:
	if district:
		district.impact(center)
	_impact_resolution = resolution
	if winner >= 0:
		_victory_winner = winner
	_impact_camera_x = center.x
	_impact_elapsed = 0.0
	_phase_timer = impact_hold
	phase = Phase.IMPACT_PAUSE
	_camera_flight_tracking = false
	_impact_camera_y = center.y - CAMERA_SUBJECT_HEADROOM if sixteen_bit else _screen_size.y * 0.5
	_set_camera_target(center.x, _impact_camera_y)
	_apply_impact_camera_shake()


func _advance_impact_pause(delta: float) -> void:
	_phase_timer -= delta
	_impact_elapsed += delta
	if _impact_resolution == ImpactResolution.GORILLA_HIT:
		_visuals.update_hit_burst(1.0 - _phase_timer / impact_hold)
	_apply_impact_camera_shake()
	if _phase_timer > 0.0:
		return
	var resolution: ImpactResolution = _impact_resolution
	_impact_resolution = ImpactResolution.NONE
	_camera.offset = Vector2.ZERO
	_set_camera_target(_impact_camera_x, _impact_camera_y)
	if resolution == ImpactResolution.MISS:
		_resolve_miss()
	elif resolution == ImpactResolution.GORILLA_HIT:
		_handoff_turn(last_round_loser)
		_start_victory_dance(_victory_winner)
		_update_hud()


func _apply_impact_camera_shake() -> void:
	if district and not district.motion:
		return
	if not is_instance_valid(_camera):
		return
	var fade: float = clampf(_phase_timer / impact_hold, 0.0, 1.0)
	var shake: float = roundf(sin(_impact_elapsed * TAU * impact_shake_frequency) * impact_shake_amplitude * fade)
	_camera.offset = Vector2(shake if impact_shake_x_enabled else 0.0, shake if impact_shake_y_enabled else 0.0)
	_update_camera_wind()


func _start_victory_dance(winner: int) -> void:
	phase = Phase.VICTORY_DANCE
	_victory_winner = winner
	_victory_step = 0
	_phase_timer = victory_pose_duration
	_show_victory_pose()


func _show_victory_pose() -> void:
	_visuals._set_gorilla_frame(_victory_winner, 1 + (_victory_step % 3 if _is_8bit else _victory_step % 2))
	if district:
		if _victory_step == 0:
			district.cue("victory")
	else:
		_audio.play_cue(1138 if _victory_step % 2 == 0 else 1141)
	victory_pose_started.emit(_victory_winner, _victory_step)


func _advance_victory_dance(delta: float) -> void:
	_phase_timer -= delta
	while _phase_timer <= 0.0 and phase == Phase.VICTORY_DANCE:
		_victory_step += 1
		if _victory_step >= victory_pose_count:
			phase = Phase.ROUND_PAUSE
			_phase_timer += round_pause
			_update_hud()
		else:
			_phase_timer += victory_pose_duration
			_show_victory_pose()


func _clear_crater(center: Vector2) -> void:
	building_generator.clear_radius(center, _explosion_radius)


func _resolve_miss() -> void:
	_reset_sun_after_shot()
	_visuals.set_projectile_visible(false)
	_handoff_turn()
	phase = Phase.TURN_PAUSE
	_phase_timer = turn_pause
	_update_hud()


func _check_sun_sample(point: Vector2) -> void:
	if _visuals._point_is_sun_color(point):
		if not _sun_hit_this_shot:
			_visuals.set_sun_reacting(true)
			_sun_hit_this_shot = true
		_shot_in_sun = true
		_visuals.set_projectile_visible(false)
	elif _shot_in_sun:
		_shot_in_sun = false
		_visuals.set_projectile_visible(true)


func _reset_sun_after_shot() -> void:
	_sun_hit_this_shot = false
	_shot_in_sun = false
	if is_instance_valid(_visuals._sun):
		_visuals.set_sun_reacting(false)


func _handoff_turn(next_player: int = -1) -> void:
	_visuals._set_gorilla_frame(_projectile_owner, 0)
	active_player_index = next_player if next_player >= 0 else 1 - _projectile_owner
	_focus_active_player()


func _player(index: int) -> PlayerState:
	return player_one if index == 0 else player_two


func _update_hud() -> void:
	state_controller.capture(self)
	state_changed.emit()
