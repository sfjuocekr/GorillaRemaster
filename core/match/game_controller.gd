class_name GameController
extends Node

signal state_changed
signal victory_pose_started(winner_index: int, step: int)
signal exit_requested

enum Phase { AIMING, PROJECTILE, IMPACT_PAUSE, TURN_PAUSE, VICTORY_DANCE, ROUND_PAUSE, MATCH_OVER }
enum Confirmation { NONE, RESTART, EXIT }

## Alias kept so existing callers can still use GameController.ProjectileCollision.
const ProjectileCollision = preload("res://core/match/rules/shot_resolver.gd").ProjectileCollision

## Scenery and sounds of the mode, found in the world scene.
var environment: ModeEnvironment

## Authored values. Null resources are replaced by default instances when the controller starts.
@export var aim_settings: AimDefaults
@export var gameplay_settings: GameplayDefaults
@export var impact_settings: ImpactDefaults

const GameplayCamera = preload("res://core/camera/gameplay_camera.gd")
const CAMERA_SCENE = preload("res://core/camera/gameplay_camera.tscn")
const CAMERA_TOP_FRACTION := GameplayCamera.TOP_FRACTION
## Width of BASIC's smallest screen. Wider worlds simulate proportionally more steps.
const SOURCE_SCREEN_WIDTH := 320.0

@export_group("Match")
@export var building_generator: BuildingSkylineGenerator
@export var world_root: Node2D
@export_group("Camera")
@export var camera_follow_x: bool = true
@export var camera_follow_y: bool = true

@export_group("Players")
@export var player_one: PlayerState = PlayerState.new()
@export var player_two: PlayerState = PlayerState.new()


## The gameplay resource of this controller. Created from GameplayDefaults when unset.
func gameplay_values() -> GameplayDefaults:
	if gameplay_settings == null:
		gameplay_settings = GameplayDefaults.new()
	return gameplay_settings


## The aim resource of this controller. Created from AimDefaults when unset.
func aim_values() -> AimDefaults:
	if aim_settings == null:
		aim_settings = AimDefaults.new()
	return aim_settings


## The impact resource of this controller. Created from ImpactDefaults when unset.
func impact_values() -> ImpactDefaults:
	if impact_settings == null:
		impact_settings = ImpactDefaults.new()
	return impact_settings


# Compatibility accessors: the values live in the settings resources above.
# They let older callers read and write by name; new code should use the resources.
## Rounds per match. Stored in gameplay_settings.
var round_count: int:
	get: return gameplay_values().round_count
	set(value):
		var settings := gameplay_values()
		settings.round_count = value
## Gravity in world units per second squared. Stored in gameplay_settings.
var gravity: float:
	get: return gameplay_values().gravity
	set(value):
		var settings := gameplay_values()
		settings.gravity = value
## Projectile speed multiplier. Stored in gameplay_settings.
var banana_speed: float:
	get: return gameplay_values().banana_speed
	set(value):
		var settings := gameplay_values()
		settings.banana_speed = value
## Camera zoom, clamped to 1.0 to 2.0 on write. Stored in gameplay_settings.
var camera_zoom: float:
	get: return gameplay_values().camera_zoom
	set(value):
		var settings := gameplay_values()
		settings.camera_zoom = clampf(value, 1.0, 2.0)
		if is_instance_valid(_camera) and _camera.zooms and _camera.is_inside_tree():
			_apply_camera_zoom()
var victory_pose_duration: float:
	get: return gameplay_values().victory_pose_duration
	set(value):
		var settings := gameplay_values()
		settings.victory_pose_duration = value
var victory_pose_count: int:
	get: return gameplay_values().victory_pose_count
	set(value):
		var settings := gameplay_values()
		settings.victory_pose_count = value
var turn_pause: float:
	get: return gameplay_values().turn_pause
	set(value):
		var settings := gameplay_values()
		settings.turn_pause = value
var round_pause: float:
	get: return gameplay_values().round_pause
	set(value):
		var settings := gameplay_values()
		settings.round_pause = value
var banana_frame_duration: float:
	get: return gameplay_values().banana_frame_duration
	set(value):
		var settings := gameplay_values()
		settings.banana_frame_duration = value
var idle_frame_duration: float:
	get: return gameplay_values().idle_frame_duration
	set(value):
		var settings := gameplay_values()
		settings.idle_frame_duration = value
## Launch angle limits and start values in degrees. Stored in aim_settings.
var aim_min: float:
	get: return aim_values().aim_min
	set(value):
		var settings := aim_values()
		settings.aim_min = value
var aim_max: float:
	get: return aim_values().aim_max
	set(value):
		var settings := aim_values()
		settings.aim_max = value
var aim_default: float:
	get: return aim_values().aim_default
	set(value):
		var settings := aim_values()
		settings.aim_default = value
## Launch velocity limits and start value. Stored in aim_settings.
var velocity_min: float:
	get: return aim_values().velocity_min
	set(value):
		var settings := aim_values()
		settings.velocity_min = value
var velocity_max: float:
	get: return aim_values().velocity_max
	set(value):
		var settings := aim_values()
		settings.velocity_max = value
var velocity_default: float:
	get: return aim_values().velocity_default
	set(value):
		var settings := aim_values()
		settings.velocity_default = value
## Held-key repeat timing in seconds. Stored in aim_settings.
var aim_repeat_initial_delay: float:
	get: return aim_values().repeat_initial_delay
	set(value):
		var settings := aim_values()
		settings.repeat_initial_delay = value
var aim_repeat_interval: float:
	get: return aim_values().repeat_interval
	set(value):
		var settings := aim_values()
		settings.repeat_interval = value
## Impact pause and step timing in seconds. Stored in impact_settings.
var impact_hold: float:
	get: return impact_values().hold
	set(value):
		var settings := impact_values()
		settings.hold = value
var impact_step_duration: float:
	get: return impact_values().step_duration
	set(value):
		var settings := impact_values()
		settings.step_duration = value

var menu_settings_applied: bool = false
var phase: Phase = Phase.AIMING
var confirmation: Confirmation = Confirmation.NONE
var match_seed: int = -1
var replay_available := true
var initial_seed: int = -1
var round_number: int = 1
var active_player_index: int = 0
var wind: int = 0
var gorilla_positions: Array[Vector2] = []
var _screen_size: Vector2
var _world_size: Vector2
var _explosion_radius: float

var state_controller: Node
var _visuals: GameVisuals
var _camera: GameplayCamera
var _camera_target: Vector2:
	get: return _camera.target
var _projectile_velocity: Vector2:
	get: return _visuals._banana.velocity
	set(value): _visuals._banana.velocity = value
var _projectile_elapsed: float:
	get: return _visuals._banana.elapsed
	set(value): _visuals._banana.elapsed = value
@onready var _shot_resolver = $ShotResolver
var _owner_was_cleared: bool:
	get: return _shot_resolver.owner_was_cleared
	set(value): _shot_resolver.owner_was_cleared = value
var shared_audio: AudioController
@onready var _audio: AudioController = shared_audio if shared_audio != null else $AudioController
var _aim = preload("res://core/match/rules/aim_controller.gd").new()
var _round := RoundController.new()


func _ready() -> void:
	_camera_target = Vector2(0, 0)
	_round.match_started.connect(_on_match_started)
	_round.round_started.connect(_begin_round)
	_round.shot_ended.connect(_on_shot_ended)
	_round.turn_changed.connect(_focus_active_player)
	_round.camera_moved.connect(_update_camera_wind)
	_round.state_changed.connect(_update_hud)
	_round.victory_pose_started.connect(victory_pose_started.emit)
	_aim.aim_changed.connect(_update_hud)
	_aim.shot_requested.connect(_on_shot_requested)
	# Running a mode directly skips the main scene and its shared state.
	if state_controller == null:
		state_controller = preload("res://core/match/rules/state_controller.gd").new()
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
	_screen_size = building_generator.layout.screen_size
	_world_size = building_generator.layout.world_size
	_explosion_radius = building_generator.layout.explosion_radius
	_visuals = world_root.get_node("RuntimeGameVisuals") as GameVisuals
	_shot_resolver.configure(_visuals, building_generator)
	_visuals.banana_frame_duration = gameplay_values().banana_frame_duration
	_visuals.idle_frame_duration = gameplay_values().idle_frame_duration
	_visuals.impact_step_duration = impact_values().step_duration
	_visuals.configure(world_root, _screen_size, _world_size.x * 0.5)
	_configure_camera()
	environment = _find_environment()
	environment.setup(self)
	_round.setup(self, _visuals, _camera)
	start_match(initial_seed)


## Makes sure all three settings resources exist, and gives this controller its own copies.
## Match setup and runtime overrides then change these copies, never the authored resources.
func _apply_resource_settings() -> void:
	aim_settings = aim_values().duplicate() as AimDefaults
	gameplay_settings = gameplay_values().duplicate() as GameplayDefaults
	impact_settings = impact_values().duplicate() as ImpactDefaults


func _process(delta: float) -> void:
	if is_instance_valid(_camera) and _camera.zooms and not _camera.zoom.is_equal_approx(Vector2.ONE * gameplay_values().camera_zoom):
		_apply_camera_zoom()
	_visuals._advance_impact(delta)
	environment.tick(delta)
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
	if phase == Phase.AIMING and event.is_action_pressed("help"):
		$InterfaceController.toggle_help()
		get_viewport().set_input_as_handled()
		return
	if environment.handle(event):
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
	if event.is_action_pressed("appearance") and not _visuals.bandanas.is_empty():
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


func replay_prompt() -> String:
	if phase != Phase.MATCH_OVER or confirmation != Confirmation.NONE:
		return ""
	return ("[T] SAME ROOFS  /  " if replay_available else "") + "[R] RESTART  /  [E] EXIT"


func _return_to_menu() -> void:
	get_tree().call_deferred("change_scene_to_file", ProjectSettings.get_setting("application/run/main_scene"))


func _on_match_started() -> void:
	environment.begin_match()
	if is_instance_valid(_audio):
		_audio.stop_all()


func _on_shot_ended() -> void:
	_reset_sun_after_shot()
	_visuals.set_projectile_visible(false)


func _begin_round() -> void:
	_aim.clear()
	var aim := aim_values()
	player_one.angle_degrees = clampf(aim.aim_default, aim.aim_min, aim.aim_max)
	player_two.angle_degrees = clampf(aim.aim_default, aim.aim_min, aim.aim_max)
	player_one.velocity = clampf(aim.velocity_default, aim.velocity_min, aim.velocity_max)
	player_two.velocity = clampf(aim.velocity_default, aim.velocity_min, aim.velocity_max)
	_visuals._reset_impact()
	phase = Phase.AIMING
	_reset_sun_after_shot()
	var round_seed: int = int((match_seed + (round_number - 1) * 7919) % 2147483647)
	building_generator.random_seed = round_seed
	building_generator.regenerate()
	wind = building_generator.wind
	_place_gorillas()
	environment.begin_round()
	if is_instance_valid(_visuals._banana):
		_visuals.set_projectile_visible(false)
	_update_hud()
	if is_instance_valid(_camera):
		_update_camera_wind()
	else:
		_visuals.wind_indicator.update_wind(wind, -1.0, _building_bottom())


func _find_environment() -> ModeEnvironment:
	for child: Node in world_root.get_children():
		if child is ModeEnvironment:
			return child
	push_error("The world scene has no ModeEnvironment; using the original sounds.")
	var fallback := ModeEnvironment.new()
	world_root.add_child(fallback)
	return fallback


func _configure_camera() -> void:
	_camera = world_root.get_node_or_null("GameplayCamera") as GameplayCamera
	if _camera == null:
		_camera = CAMERA_SCENE.instantiate() as GameplayCamera
		world_root.add_child(_camera)
	_camera.configure(_screen_size, _world_size)
	if _camera.zooms:
		_apply_camera_zoom()
	_set_camera_target(_screen_size.x * 0.5)


func _apply_camera_zoom() -> void:
	_camera.apply_zoom(gameplay_values().camera_zoom)
	_update_camera_wind()
	if environment:
		environment.update_camera_view()

## Places both gorillas on the skyline and focuses the active player.
func _place_gorillas() -> void:
	var positions := GorillaPlacer.place_gorillas(building_generator, _visuals)
	if positions.is_empty():
		return
	gorilla_positions = positions
	_visuals.place_gorillas(gorilla_positions)
	_focus_active_player()


## Lowest bottom edge of the generated buildings.
func _building_bottom() -> float:
	return GorillaPlacer.building_bottom(building_generator)


func _camera_half_view() -> Vector2:
	return _camera.half_view()


func _camera_center_for(target_x: float) -> float:
	return _camera.center_x(target_x)


func _camera_center_y_for(target_y: float) -> float:
	return _camera.center_y(target_y)


func _update_camera_wind() -> void:
	var center := _camera.position + _camera.offset
	var bottom := center.y + _camera_half_view().y if _camera.zooms else -1.0
	_visuals.wind_indicator.update_wind(wind, center.x, _building_bottom(), bottom)


func _set_camera_target(target_x: float, target_y: float = INF) -> void:
	if not is_instance_valid(_camera):
		return
	_camera.aim(target_x, target_y)
	_update_camera_wind()


func _focus_active_player() -> void:
	if gorilla_positions.size() <= active_player_index:
		return
	_camera.stop_tracking()
	_set_camera_target(gorilla_positions[active_player_index].x, gorilla_positions[active_player_index].y - _camera.subject_headroom)


## Standing position on top of a building, given the building and the next one along.
func _gorilla_position_for_building(building: Rect2i, next_building: Rect2i) -> Vector2:
	return GorillaPlacer.position_for_building(building_generator, _visuals, building, next_building)


func _fire_shot() -> void:
	_aim.clear()
	_reset_sun_after_shot()
	_round.shooter = active_player_index
	var state: PlayerState = _player(_round.shooter)
	_owner_was_cleared = false
	_visuals.start_projectile(_round.shooter, state.angle_degrees, state.velocity)
	_camera.begin_flight()
	phase = Phase.PROJECTILE
	environment.launch(state)
	_update_hud()


func _advance_projectile(delta: float) -> void:
	# One simulation step per source screen width, independent of window scaling.
	var steps := maxi(1, roundi(_screen_size.x / SOURCE_SCREEN_WIDTH))
	_visuals._banana.advance_spin(delta, _visuals.banana_frame_duration)
	for step: int in range(steps):
		_step_projectile(delta * gameplay_values().banana_speed)
		if phase != Phase.PROJECTILE:
			break


func _step_projectile(delta: float) -> void:
	var previous: Vector2 = _visuals._banana.position
	var settings := gameplay_values()
	var acceleration := Vector2(float(wind) / settings.wind_camera_divisor, settings.gravity)
	var ascending := _projectile_velocity.y < 0
	var next_position := _visuals._banana.integrate(delta, acceleration)
	if ascending and _projectile_velocity.y >= 0:
		environment.banana_apex()
	state_controller.capture(self)
	var collision: ProjectileCollision = _sample_projectile_segment(previous, next_position)
	if collision.gorilla_index >= 0:
		_resolve_gorilla_hit(collision.gorilla_index)
		return
	if collision.building_impact != null:
		environment.building_hit()
		_clear_crater(collision.building_impact)
		_visuals._start_impact(collision.building_impact)
		_visuals.set_projectile_visible(false)
		_reset_sun_after_shot()
		_round.begin_impact_pause(collision.building_impact, RoundController.ImpactResolution.MISS)
		return
	environment.banana_moved(previous, next_position)
	_visuals._banana.position = next_position
	if _projectile_left_world(next_position):
		_round.resolve_miss()
		return
	_follow_banana(next_position.x, next_position.y)


func _follow_banana(x: float, y: float = INF) -> void:
	var direction := 1.0 if _round.shooter == 0 else -1.0
	_camera.follow(Vector2(x, y), direction, _projectile_elapsed, camera_follow_x, camera_follow_y)
	_update_camera_wind()


func _projectile_left_world(position: Vector2) -> bool:
	return _shot_resolver.projectile_left_world(position, _world_size)


func _sample_projectile_segment(previous: Vector2, next_position: Vector2) -> ProjectileCollision:
	return _shot_resolver.sample_segment(previous, next_position, _round.shooter, gorilla_positions.size())


func _gorilla_at_sample(point: Vector2) -> int:
	return _shot_resolver.gorilla_at_sample(point, _round.shooter, gorilla_positions.size())


func _resolve_gorilla_hit(index: int) -> void:
	_audio.play_cue(AudioKeys.GAMEPLAY_GORILLA_HIT)
	_reset_sun_after_shot()
	_visuals.set_projectile_visible(false)
	var winner: int = _round.score_hit(index)
	_visuals.hide_gorilla(index)
	var center: Vector2 = _visuals.gorilla_collision_bounds(index).get_center()
	building_generator.clear_radius(center, _visuals.hit_burst_radius())
	_visuals.start_hit_burst(center)
	_round.begin_impact_pause(center, RoundController.ImpactResolution.GORILLA_HIT, winner)
	_update_hud()


func _clear_crater(center: Vector2) -> void:
	building_generator.clear_radius(center, _explosion_radius)


func _check_sun_sample(point: Vector2) -> void:
	_shot_resolver.check_sun_sample(point)


func _reset_sun_after_shot() -> void:
	_shot_resolver.reset_sun()


func _player(index: int) -> PlayerState:
	return player_one if index == 0 else player_two


func _update_hud() -> void:
	state_controller.capture(self)
	state_changed.emit()
