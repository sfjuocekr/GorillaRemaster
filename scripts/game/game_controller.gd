class_name GameController
extends Node

signal state_changed
signal victory_pose_started(winner_index: int, step: int)
signal exit_requested

enum Phase { AIMING, PROJECTILE, TURN_PAUSE, VICTORY_DANCE, ROUND_PAUSE, MATCH_OVER }
enum Confirmation { NONE, RESTART, EXIT }

class ProjectileCollision:
	var gorilla_index: int = -1
	var building_impact: Variant = null

const CGA_SCREEN_SIZE: Vector2 = Vector2(320.0, 200.0)
const EGA_SCREEN_SIZE: Vector2 = Vector2(640.0, 350.0)
const GORILLA_FRAME_SIZE: Vector2 = Vector2(30.0, 30.0)
const SUN_FRAME_SIZE: Vector2 = Vector2(45.0, 37.0)
const AIM_REPEAT_INITIAL_DELAY: float = 0.5
const AIM_REPEAT_INTERVAL: float = 0.125
const VICTORY_POSE_DURATION: float = 0.2
const VICTORY_POSE_COUNT: int = 8
const CGA_SUN_COLOR: Color = Color8(170, 85, 0)
const EGA_SUN_COLOR: Color = Color8(255, 255, 0)

@export_group("Match")
@export var building_generator: BuildingSkylineGenerator
@export var world_root: Node2D
@export_range(1, 15) var round_count: int = 3
@export_range(1.0, 30.0, 0.1) var gravity: float = 9.8
## Scales projectile simulation time without changing the player's launch velocity.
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
var _gorilla_collision_size: Vector2 = GORILLA_FRAME_SIZE
var _sun_color: Color = EGA_SUN_COLOR
var _sun_position: Vector2 = Vector2(320.0, 25.0)
var _gravity_scale: float = 1.0
var _explosion_radius: float = 10.5
var _is_cga: bool = false

var _visuals: GameVisuals
var _projectile_velocity: Vector2 = Vector2.ZERO
var _projectile_owner: int = 0
var _projectile_elapsed: float = 0.0
var _phase_timer: float = 0.0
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
	if player_one == player_two:
		player_two = player_two.duplicate() as PlayerState
	if not menu_settings_applied and player_one.player_name == "Player":
		player_one.player_name = "Player 1"
	if not menu_settings_applied and player_two.player_name == "Player":
		player_two.player_name = "Player 2"
	_configure_video_mode()
	_visuals = GameVisuals.new()
	_visuals.configure(world_root, _is_cga, _screen_size, _sun_position, _sun_color)
	_match_rng.randomize()
	start_match(initial_seed)


func _process(delta: float) -> void:
	_visuals._advance_impact(delta)
	if confirmation != Confirmation.NONE:
		return
	if phase == Phase.AIMING:
		_repeat_aim(delta)
	else:
		_held_arrows.clear()
	if phase == Phase.VICTORY_DANCE:
		_advance_victory_dance(delta)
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
	if is_instance_valid(_audio):
		_audio.stop_all()
	_victory_winner = -1
	if player_one == null:
		player_one = PlayerState.new()
	if player_two == null:
		player_two = PlayerState.new()
	_held_arrows.clear()
	player_one.angle_degrees = 45.0
	player_two.angle_degrees = 45.0
	player_one.velocity = 60.0
	player_two.velocity = 60.0
	player_one.reset_score()
	player_two.reset_score()
	round_number = 1
	active_player_index = 0
	_begin_round()


func _return_to_menu() -> void:
	get_tree().call_deferred("change_scene_to_file", "res://scenes/prototype/prototype_main_menu.tscn")


func _begin_round() -> void:
	_visuals._reset_impact()
	phase = Phase.AIMING
	_reset_sun_after_shot()
	var round_seed: int = int((match_seed + (round_number - 1) * 7919) % 2147483647)
	building_generator.random_seed = round_seed
	building_generator.regenerate()
	wind = building_generator.wind
	_place_gorillas()
	if is_instance_valid(_visuals._banana):
		_visuals.set_projectile_visible(false)
	_update_hud()
	_visuals._update_wind_visual(wind)


func _configure_video_mode() -> void:
	_is_cga = building_generator.source_mode == 0
	_screen_size = CGA_SCREEN_SIZE if _is_cga else EGA_SCREEN_SIZE
	_gorilla_collision_size = Vector2(16.0, 15.0) if _is_cga else GORILLA_FRAME_SIZE
	_sun_color = CGA_SUN_COLOR if _is_cga else EGA_SUN_COLOR
	_sun_position = Vector2(160.0, 13.0) if _is_cga else Vector2(320.0, 25.0)
	_gravity_scale = _screen_size.y / EGA_SCREEN_SIZE.y
	_explosion_radius = 5.25 if _is_cga else 10.5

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
	_visuals.place_gorillas(gorilla_positions, GORILLA_FRAME_SIZE)


func _gorilla_position_for_building(building: Rect2i, next_building: Rect2i) -> Vector2:
	var x_adjustment: float = 7.0 if _is_cga else 14.0
	var y_adjustment: float = 16.0 if _is_cga else 30.0
	var cga_frame_alpha_origin: Vector2 = Vector2(7.0, 8.0) if _is_cga else Vector2.ZERO
	var top_left: Vector2 = Vector2(
		float(building.position.x) + float(next_building.position.x - building.position.x) / 2.0 - x_adjustment,
		float(building.position.y) - y_adjustment
	)
	var frame_center_adjustment: Vector2 = GORILLA_FRAME_SIZE * 0.5 - cga_frame_alpha_origin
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
	_owner_was_cleared = false
	var muzzle_scale: float = 0.5 if _is_cga else 1.0
	var muzzle_offset: Vector2 = Vector2(direction * 13.0 * muzzle_scale, -9.0 * muzzle_scale)
	_visuals.start_projectile(gorilla_positions[_projectile_owner] + muzzle_offset, _projectile_owner)
	phase = Phase.PROJECTILE
	_audio.play_cue(931)
	_update_hud()


func _advance_projectile(delta: float) -> void:
	delta *= banana_speed
	var previous: Vector2 = _visuals._banana.position
	_projectile_velocity += Vector2(float(wind) / 10.0, gravity * _gravity_scale) * delta
	var next_position: Vector2 = previous + _projectile_velocity * delta
	_projectile_elapsed += delta
	_visuals.animate_projectile(_projectile_elapsed)
	var collision: ProjectileCollision = _sample_projectile_segment(previous, next_position)
	if collision.gorilla_index >= 0:
		_resolve_gorilla_hit(collision.gorilla_index)
		return
	if collision.building_impact != null:
		_audio.play_cue(267)
		_clear_crater(collision.building_impact)
		_visuals._start_impact(collision.building_impact)
		_resolve_miss()
		return
	_visuals._banana.position = next_position
	if next_position.x < -12.0 or next_position.x > _screen_size.x + 12.0 or next_position.y > _screen_size.y + 12.0:
		_resolve_miss()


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
	_handoff_turn()
	_start_victory_dance(winner)
	_update_hud()


func _start_victory_dance(winner: int) -> void:
	phase = Phase.VICTORY_DANCE
	_victory_winner = winner
	_victory_step = 0
	_phase_timer = VICTORY_POSE_DURATION
	_show_victory_pose()


func _show_victory_pose() -> void:
	_visuals._set_gorilla_frame(_victory_winner, 1 + _victory_step % 2)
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


func _player(index: int) -> PlayerState:
	return player_one if index == 0 else player_two


func _update_hud() -> void:
	state_changed.emit()
