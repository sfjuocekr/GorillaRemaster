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

## Authored values. Assigning one stores a copy, so changes made through this controller, before
## or after it enters the tree, never reach a shared resource. Null means the script defaults.
@export var aim_settings: AimDefaults:
	set(value): aim_settings = value.duplicate() as AimDefaults if value != null else null
@export var gameplay_settings: GameplayDefaults:
	set(value): gameplay_settings = value.duplicate() as GameplayDefaults if value != null else null
@export var impact_settings: ImpactDefaults:
	set(value): impact_settings = value.duplicate() as ImpactDefaults if value != null else null

const GameplayCamera = preload("res://core/camera/gameplay_camera.gd")
const CAMERA_TOP_FRACTION := GameplayCamera.TOP_FRACTION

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


## Sets the zoom of this match, clamped to 1.0 to 2.0, and applies it to a running camera at once.
func set_camera_zoom(value: float) -> void:
	gameplay_values().camera_zoom = clampf(value, 1.0, 2.0)
	if is_instance_valid(_camera) and _camera.zooms and _camera.is_inside_tree():
		_apply_camera_zoom()


var menu_settings_applied: bool = false
var phase: Phase = Phase.AIMING
var confirmation: Confirmation = Confirmation.NONE
var match_seed: int = -1
var replay_available := true
var initial_seed: int = -1
var round_number: int = 1
var active_player_index: int = 0
var wind: int = 0
var gusts := WindGusts.new()
var gorilla_positions: Array[Vector2] = []
var _screen_size: Vector2
var _world_size: Vector2
var _explosion_radius: float

var state_controller: Node
var _visuals: GameVisuals
var _match_camera := MatchCamera.new()
var _camera: GameplayCamera:
	get: return _match_camera.camera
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
var _flight := ProjectileFlight.new()


func _ready() -> void:
	_round.match_started.connect(_on_match_started)
	_round.round_started.connect(_begin_round)
	_round.shot_ended.connect(_on_shot_ended)
	_round.turn_changed.connect(_match_camera.focus_active_player)
	_round.camera_moved.connect(_match_camera.update_wind)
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
	_apply_resource_settings()
	# Players are mutable runtime state, never the authored resource itself.
	player_one = player_one.duplicate(true) as PlayerState
	player_two = player_two.duplicate(true) as PlayerState
	if state_controller.pending_match_setup:
		gameplay_values().round_count = state_controller.round_count
		gameplay_values().gravity = state_controller.gravity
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
	_visuals.timing = gameplay_values()
	_visuals.banana_frame_duration = gameplay_values().banana_frame_duration
	_visuals.idle_frame_duration = gameplay_values().idle_frame_duration
	_visuals.impact_step_duration = impact_values().step_duration
	_visuals.configure(world_root, _screen_size, _world_size.x * 0.5)
	_match_camera.setup(self, _visuals, _screen_size, _world_size)
	environment = _find_environment()
	environment.setup(self)
	_round.setup(self, _visuals, _camera)
	_flight.setup(self, _visuals, _shot_resolver, _round, _match_camera)
	start_match(initial_seed)


## Makes sure all three settings resources exist. Their setters already made them private copies.
func _apply_resource_settings() -> void:
	aim_values()
	gameplay_values()
	impact_values()


func _process(delta: float) -> void:
	_match_camera.refresh_zoom()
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
		_flight.advance(delta)
	else:
		_round.advance(delta)


func _input(event: InputEvent) -> void:
	_aim.release(event)


func _unhandled_input(event: InputEvent) -> void:
	if MatchInput.handle(event, self):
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
	gusts.configure(round_seed, building_generator.layout.gust_strength, building_generator.layout.gust_size)
	_place_gorillas()
	environment.begin_round()
	if is_instance_valid(_visuals._banana):
		_visuals.set_projectile_visible(false)
	_update_hud()
	_match_camera.update_wind()


func _find_environment() -> ModeEnvironment:
	for child: Node in world_root.get_children():
		if child is ModeEnvironment:
			return child
	push_error("The world scene has no ModeEnvironment; using the original sounds.")
	var fallback := ModeEnvironment.new()
	world_root.add_child(fallback)
	return fallback


func _apply_camera_zoom() -> void:
	_match_camera.apply_zoom()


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


func _set_camera_target(target_x: float, target_y: float = INF) -> void:
	_match_camera.aim(target_x, target_y)


func _focus_active_player() -> void:
	_match_camera.focus_active_player()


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
	_flight.advance(delta)


func _step_projectile(delta: float) -> void:
	_flight.step(delta)


func _projectile_left_world(position: Vector2) -> bool:
	return _shot_resolver.projectile_left_world(position, _world_size)


func _sample_projectile_segment(previous: Vector2, next_position: Vector2) -> ProjectileCollision:
	return _shot_resolver.sample_segment(previous, next_position, _round.shooter, gorilla_positions.size())


func _gorilla_at_sample(point: Vector2) -> int:
	return _shot_resolver.gorilla_at_sample(point, _round.shooter, gorilla_positions.size())


func _resolve_gorilla_hit(index: int) -> void:
	_flight.hit_gorilla(index)


func _clear_crater(center: Vector2) -> void:
	_flight.clear_crater(center)


func _check_sun_sample(point: Vector2) -> void:
	_shot_resolver.check_sun_sample(point)


func _reset_sun_after_shot() -> void:
	_shot_resolver.reset_sun()


func _player(index: int) -> PlayerState:
	return player_one if index == 0 else player_two


func _update_hud() -> void:
	state_controller.capture(self)
	state_changed.emit()
