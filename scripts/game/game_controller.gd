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

const RoundSky = preload("res://scripts/game/round_sky.gd")
const PLAYLISTS := [
	["first-light", "early-bird"],
	["rooftops", "high-noon", "kite-race", "fruit-market"],
	["afterglow", "last-tram"],
	["moonwalk", "neon-chase", "midnight-express", "satellite-glow"],
]

const CGA_SCREEN_SIZE: Vector2 = Vector2(320.0, 200.0)
const EGA_SCREEN_SIZE: Vector2 = Vector2(640.0, 350.0)
const GORILLA_FRAME_SIZE: Vector2 = Vector2(30.0, 30.0)
const SUN_FRAME_SIZE: Vector2 = Vector2(45.0, 37.0)
const AIM_REPEAT_INITIAL_DELAY: float = 0.5
const AIM_REPEAT_INTERVAL: float = 0.125
const CAMERA_BLEND_RADIUS := 12.0
const IMPACT_HOLD: float = 0.5
const EIGHT_BIT_IMPACT_SHAKE: float = 2.0
const EIGHT_BIT_IMPACT_SHAKE_HZ: float = 12.0
const VICTORY_POSE_DURATION: float = 0.2
const VICTORY_POSE_COUNT: int = 8
const CGA_SUN_COLOR: Color = Color8(170, 85, 0)
const EGA_SUN_COLOR: Color = Color8(255, 255, 0)

@export_group("Match")
@export var building_generator: BuildingSkylineGenerator
@export var world_root: Node2D
@export_range(1, 15) var round_count: int = 3
@export_range(1.0, 30.0, 0.1) var gravity: float = 9.8
## Multiplies the width-adjusted projectile speed without changing the player's launch velocity.
@export_range(0.1, 4.0, 0.1) var banana_speed: float = 1.0

@export_group("Players")
@export var player_one: PlayerState = PlayerState.new()
@export var player_two: PlayerState = PlayerState.new()

var menu_settings_applied: bool = false
var phase: Phase = Phase.AIMING
var confirmation: Confirmation = Confirmation.NONE
var match_seed: int = -1
var initial_seed: int = -1
var _match_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var round_number: int = 1
var active_player_index: int = 0
var wind: int = 0
var gorilla_positions: Array[Vector2] = []
var _screen_size: Vector2 = EGA_SCREEN_SIZE
var _world_size: Vector2 = EGA_SCREEN_SIZE
var _gorilla_collision_size: Vector2 = GORILLA_FRAME_SIZE
var _sun_color: Color = EGA_SUN_COLOR
var _sun_position: Vector2 = Vector2(320.0, 25.0)
var _gravity_scale: float = 1.0
var _explosion_radius: float = 10.5
var _is_cga: bool = false
var _is_8bit: bool = false

@onready var theme_controller: ThemeController = $ThemeController
@onready var state_controller: Node = get_node("/root/StateController")
var _sky: RoundSky
var _starting_phase: int
var _theme_rng := RandomNumberGenerator.new()
var _last_tracks: Dictionary = {}
var _visuals: GameVisuals
var _camera: Camera2D
var _launch_camera_x: float
var _blending_launch := false
var _projectile_velocity: Vector2 = Vector2.ZERO
var _projectile_owner: int = 0
var _projectile_elapsed: float = 0.0
var _spin_elapsed := 0.0
var _spin_rate := 1.0
var _phase_timer: float = 0.0
var _impact_resolution: ImpactResolution = ImpactResolution.NONE
var _impact_camera_x: float = 0.0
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
	_visuals = GameVisuals.new()
	_visuals.configure(world_root, _is_cga, _screen_size, _sun_position, _sun_color, _is_8bit)
	_configure_camera()
	if _is_8bit:
		_theme_rng.randomize()
		_sky = RoundSky.new()
		_sky.state = theme_controller
		_sky.name = "RoundSky"
		_sky.z_index = -10
		world_root.add_child(_sky)
	_match_rng.randomize()
	start_match(initial_seed)


func _process(delta: float) -> void:
	_visuals._advance_impact(delta)
	if _is_8bit:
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
	if key == KEY_R or key == KEY_E:
		confirmation = Confirmation.RESTART if key == KEY_R else Confirmation.EXIT
		_held_arrows.clear()
		_update_hud()
		get_viewport().set_input_as_handled()
		return
	if phase != Phase.AIMING:
		return
	if key in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		if not _held_arrows.has(key):
			_held_arrows[key] = AIM_REPEAT_INITIAL_DELAY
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
			remaining += AIM_REPEAT_INTERVAL
		_held_arrows[key] = remaining


func _adjust_aim(key: Key) -> void:
	var state: PlayerState = _player(active_player_index)
	match key:
		KEY_LEFT:
			state.angle_degrees = clampf(state.angle_degrees + (1.0 if active_player_index == 0 else -1.0), 5.0, 85.0)
		KEY_RIGHT:
			state.angle_degrees = clampf(state.angle_degrees + (-1.0 if active_player_index == 0 else 1.0), 5.0, 85.0)
		KEY_DOWN:
			state.velocity = clampf(state.velocity - 1.0, 10.0, 120.0)
		KEY_UP:
			state.velocity = clampf(state.velocity + 1.0, 10.0, 120.0)
	_update_hud()


func start_match(seed_override: int = -1) -> void:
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
	if player_one == null:
		player_one = PlayerState.new()
	if player_two == null:
		player_two = PlayerState.new()
	player_one.reset_score()
	player_two.reset_score()
	round_number = 1
	active_player_index = 0
	_begin_round()


func _return_to_menu() -> void:
	get_tree().call_deferred("change_scene_to_file", "res://scenes/prototype/prototype_main_menu.tscn")


func _begin_round() -> void:
	_held_arrows.clear()
	player_one.angle_degrees = 45.0
	player_two.angle_degrees = 45.0
	player_one.velocity = 60.0
	player_two.velocity = 60.0
	_visuals._reset_impact()
	phase = Phase.AIMING
	_reset_sun_after_shot()
	var round_seed: int = int((match_seed + (round_number - 1) * 7919) % 2147483647)
	building_generator.random_seed = round_seed
	building_generator.regenerate()
	if _is_8bit:
		_apply_round_theme()
	wind = building_generator.wind
	_place_gorillas()
	if is_instance_valid(_visuals._banana):
		_visuals.set_projectile_visible(false)
	_update_hud()
	if is_instance_valid(_camera):
		_visuals._update_wind_visual(wind, _camera.position.x, _building_bottom())
	else:
		_visuals._update_wind_visual(wind, -1.0, _building_bottom())


func _apply_round_theme() -> void:
	var time_of_day := (_starting_phase + round_number - 1) % PLAYLISTS.size()
	theme_controller.set_phase(time_of_day)
	_sky.apply_phase(building_generator, _visuals._sun)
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
	_screen_size = Vector2(640.0, 480.0) if _is_8bit else (CGA_SCREEN_SIZE if _is_cga else EGA_SCREEN_SIZE)
	_world_size = Vector2(1280.0, 480.0) if _is_8bit else _screen_size
	_gorilla_collision_size = Vector2(32.0, 32.0) if _is_8bit else (Vector2(16.0, 15.0) if _is_cga else GORILLA_FRAME_SIZE)
	_sun_color = CGA_SUN_COLOR if _is_cga else EGA_SUN_COLOR
	_sun_position = Vector2(640.0, 25.0) if _is_8bit else (Vector2(160.0, 13.0) if _is_cga else Vector2(320.0, 25.0))
	_gravity_scale = _screen_size.y / EGA_SCREEN_SIZE.y
	_explosion_radius = 5.25 if _is_cga else 10.5


func _configure_camera() -> void:
	if not _is_8bit:
		return
	_camera = Camera2D.new()
	_camera.name = "GameplayCamera"
	_camera.enabled = true
	_camera.position_smoothing_enabled = false
	_camera.limit_left = 0
	_camera.limit_right = int(_world_size.x)
	_camera.limit_top = 0
	_camera.limit_bottom = int(_world_size.y)
	world_root.add_child(_camera)
	_set_camera_target(_screen_size.x * 0.5)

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
	_visuals.place_gorillas(gorilla_positions, _gorilla_collision_size if _is_8bit else GORILLA_FRAME_SIZE)
	_focus_active_player()


func _building_bottom() -> float:
	var bottom := 0.0
	for bounds: Rect2i in building_generator.generated_buildings:
		bottom = maxf(bottom, float(bounds.end.y))
	return bottom


func _camera_center_for(target_x: float) -> float:
	var half_view_width: float = _screen_size.x * 0.5
	return clampf(target_x, half_view_width, maxf(half_view_width, _world_size.x - half_view_width))


func _set_camera_target(target_x: float) -> void:
	if not is_instance_valid(_camera):
		return
	_camera.position = Vector2(_camera_center_for(target_x), _screen_size.y * 0.5)
	_visuals._update_wind_visual(wind, _camera.position.x, _building_bottom())


func _focus_active_player() -> void:
	if not _is_8bit or gorilla_positions.size() <= active_player_index:
		return
	_blending_launch = false
	_set_camera_target(gorilla_positions[active_player_index].x)


func _gorilla_position_for_building(building: Rect2i, next_building: Rect2i) -> Vector2:
	var x_adjustment: float = 16.0 if _is_8bit else (7.0 if _is_cga else 14.0)
	var y_adjustment: float = 32.0 if _is_8bit else (16.0 if _is_cga else 30.0)
	var cga_frame_alpha_origin: Vector2 = Vector2(7.0, 8.0) if _is_cga else Vector2.ZERO
	var top_left: Vector2 = Vector2(
		float(building.position.x) + float(next_building.position.x - building.position.x) / 2.0 - x_adjustment,
		float(building.position.y) - y_adjustment
	)
	var frame_center_adjustment: Vector2 = (Vector2(32.0, 32.0) if _is_8bit else GORILLA_FRAME_SIZE) * 0.5 - cga_frame_alpha_origin
	return top_left + frame_center_adjustment


func _fire_shot() -> void:
	_held_arrows.clear()
	_reset_sun_after_shot()
	_projectile_owner = active_player_index
	var state: PlayerState = _player(_projectile_owner)
	var direction: float = 1.0 if _projectile_owner == 0 else -1.0
	var angle: float = deg_to_rad(state.angle_degrees)
	_projectile_velocity = Vector2(direction * cos(angle), -sin(angle)) * state.velocity
	_projectile_elapsed = 0.0
	_spin_elapsed = 0.0
	_spin_rate = clampf(state.velocity / 60.0, 0.5, 1.5) if _is_8bit else 1.0
	_owner_was_cleared = false
	_visuals.start_projectile(_projectile_owner)
	if _is_8bit:
		_launch_camera_x = _camera.position.x
		_blending_launch = true
	phase = Phase.PROJECTILE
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
	_projectile_velocity += Vector2(float(wind) / 5.0, gravity * _gravity_scale) * delta
	var next_position: Vector2 = previous + _projectile_velocity * delta
	_projectile_elapsed += delta
	state_controller.capture(self)
	var collision: ProjectileCollision = _sample_projectile_segment(previous, next_position)
	if collision.gorilla_index >= 0:
		_resolve_gorilla_hit(collision.gorilla_index)
		return
	if collision.building_impact != null:
		_audio.play_cue(267)
		_clear_crater(collision.building_impact)
		_visuals._start_impact(collision.building_impact)
		if _is_8bit:
			_visuals.set_projectile_visible(false)
			_reset_sun_after_shot()
			_begin_impact_pause(collision.building_impact, ImpactResolution.MISS)
		else:
			_resolve_miss()
		return
	_visuals._banana.position = next_position
	if _projectile_left_world(next_position):
		_resolve_miss()
		return
	if _is_8bit:
		_follow_banana(next_position.x)


func _follow_banana(x: float) -> void:
	if _blending_launch:
		var direction := 1.0 if _projectile_owner == 0 else -1.0
		var distance := direction * (x - _launch_camera_x)
		# Ease from rest to projectile speed without chasing the outside hand.
		# At +radius the curve meets the banana with matching position and speed.
		if distance < CAMERA_BLEND_RADIUS:
			var travel := maxf(0.0, distance + CAMERA_BLEND_RADIUS)
			_set_camera_target(_launch_camera_x + direction * travel * travel / (4.0 * CAMERA_BLEND_RADIUS))
			return
		_blending_launch = false
	_set_camera_target(x)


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
		var bounds: Rect2 = Rect2(gorilla_positions[index] - _gorilla_collision_size * 0.5, _gorilla_collision_size)
		if index == _projectile_owner and not _owner_was_cleared:
			if not bounds.has_point(point):
				_owner_was_cleared = true
			continue
		if bounds.has_point(point):
			return index
	return -1


func _resolve_gorilla_hit(index: int) -> void:
	_audio.play_cue(475)
	_reset_sun_after_shot()
	_visuals.set_projectile_visible(false)
	var winner: int = 1 - index if index == _projectile_owner else _projectile_owner
	_player(winner).score += 1
	_visuals.hide_gorilla(index)
	var center := gorilla_positions[index].round()
	building_generator.clear_radius(center, _visuals.hit_burst_radius())
	_visuals.start_hit_burst(center)
	_begin_impact_pause(gorilla_positions[index], ImpactResolution.GORILLA_HIT, winner)
	_update_hud()



func _begin_impact_pause(center: Vector2, resolution: ImpactResolution, winner: int = -1) -> void:
	_impact_resolution = resolution
	if winner >= 0:
		_victory_winner = winner
	_impact_camera_x = _camera_center_for(center.x)
	_impact_elapsed = 0.0
	_phase_timer = IMPACT_HOLD
	phase = Phase.IMPACT_PAUSE
	_set_camera_target(center.x)
	_apply_impact_camera_shake()


func _advance_impact_pause(delta: float) -> void:
	_phase_timer -= delta
	_impact_elapsed += delta
	if _impact_resolution == ImpactResolution.GORILLA_HIT:
		_visuals.update_hit_burst(1.0 - _phase_timer / IMPACT_HOLD)
	_apply_impact_camera_shake()
	if _phase_timer > 0.0:
		return
	var resolution: ImpactResolution = _impact_resolution
	_impact_resolution = ImpactResolution.NONE
	_set_camera_target(_impact_camera_x)
	if resolution == ImpactResolution.MISS:
		_resolve_miss()
	elif resolution == ImpactResolution.GORILLA_HIT:
		_handoff_turn()
		_start_victory_dance(_victory_winner)
		_update_hud()


func _apply_impact_camera_shake() -> void:
	if not is_instance_valid(_camera):
		return
	var fade: float = clampf(_phase_timer / IMPACT_HOLD, 0.0, 1.0)
	var offset: float = sin(_impact_elapsed * TAU * EIGHT_BIT_IMPACT_SHAKE_HZ) * EIGHT_BIT_IMPACT_SHAKE * fade
	_camera.position.x = clampf(roundf(_impact_camera_x + offset), _screen_size.x * 0.5, _world_size.x - _screen_size.x * 0.5)
	_visuals._update_wind_visual(wind, _camera.position.x, _building_bottom())


func _start_victory_dance(winner: int) -> void:
	phase = Phase.VICTORY_DANCE
	_victory_winner = winner
	_victory_step = 0
	_phase_timer = VICTORY_POSE_DURATION
	_show_victory_pose()


func _show_victory_pose() -> void:
	_visuals._set_gorilla_frame(_victory_winner, 1 + (_victory_step % 3 if _is_8bit else _victory_step % 2))
	_audio.play_cue(1138 if _victory_step % 2 == 0 else 1141)
	victory_pose_started.emit(_victory_winner, _victory_step)


func _advance_victory_dance(delta: float) -> void:
	_phase_timer -= delta
	while _phase_timer <= 0.0 and phase == Phase.VICTORY_DANCE:
		_victory_step += 1
		if _victory_step >= VICTORY_POSE_COUNT:
			phase = Phase.ROUND_PAUSE
			_phase_timer += 1.35
			_update_hud()
		else:
			_phase_timer += VICTORY_POSE_DURATION
			_show_victory_pose()


func _clear_crater(center: Vector2) -> void:
	building_generator.clear_radius(center, _explosion_radius)


func _resolve_miss() -> void:
	_reset_sun_after_shot()
	_visuals.set_projectile_visible(false)
	_handoff_turn()
	phase = Phase.TURN_PAUSE
	_phase_timer = 0.45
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


func _handoff_turn() -> void:
	_visuals._set_gorilla_frame(_projectile_owner, 0)
	active_player_index = 1 - _projectile_owner
	_focus_active_player()


func _player(index: int) -> PlayerState:
	return player_one if index == 0 else player_two


func _update_hud() -> void:
	state_controller.capture(self)
	state_changed.emit()
