class_name ProjectileFlight
extends RefCounted

## Moves the thrown banana and carries out what it hits.
## RoundController takes over once the shot has ended.

const ShotResolver = preload("res://core/match/rules/shot_resolver.gd")
## Width of BASIC's smallest screen. Wider worlds simulate proportionally more steps.
const SOURCE_SCREEN_WIDTH := 320.0

var _game: GameController
var _visuals: GameVisuals
var _shots: ShotResolver
var _round: RoundController
var _camera: MatchCamera


func setup(game: GameController, visuals: GameVisuals, shots: ShotResolver, rounds: RoundController, camera: MatchCamera) -> void:
	_game = game
	_visuals = visuals
	_shots = shots
	_round = rounds
	_camera = camera


## Runs one frame of flight. Stops early when the shot ends.
func advance(delta: float) -> void:
	# One simulation step per source screen width, independent of window scaling.
	var steps := maxi(1, roundi(_game._screen_size.x / SOURCE_SCREEN_WIDTH))
	_visuals._banana.advance_spin(delta, _visuals.banana_frame_duration)
	for index: int in range(steps):
		step(delta * _game.gameplay_values().banana_speed)
		if _game.phase != GameController.Phase.PROJECTILE:
			break


## Runs one simulation step. The snapshot is taken after the velocity changes but
## before the banana moves, so the order of these lines matters.
func step(delta: float) -> void:
	var banana := _visuals._banana
	var previous: Vector2 = banana.position
	var settings := _game.gameplay_values()
	# The middle of the step keeps the flight the same at any frame rate.
	var wind: float = _game.wind + _game.gusts.at(previous + banana.velocity * delta * 0.5)
	var acceleration := Vector2(wind / settings.wind_camera_divisor, settings.gravity)
	var ascending: bool = banana.velocity.y < 0
	var next_position: Vector2 = banana.integrate(delta, acceleration)
	if ascending and banana.velocity.y >= 0:
		_game.environment.banana_apex()
	_game.state_controller.capture(_game)
	var collision := _shots.sample_segment(previous, next_position, _round.shooter, _game.gorilla_positions.size())
	if collision.gorilla_index >= 0:
		hit_gorilla(collision.gorilla_index)
		return
	if collision.building_impact != null:
		_hit_building(collision.building_impact)
		return
	_game.environment.banana_moved(previous, next_position)
	banana.position = next_position
	if _shots.projectile_left_world(next_position, _game._world_size):
		_round.resolve_miss()
		return
	_camera.follow_banana(next_position, _round.shooter)


## Scores a hit on a gorilla and blows it up together with the roof below it.
func hit_gorilla(index: int) -> void:
	_game._audio.play_cue(AudioKeys.GAMEPLAY_GORILLA_HIT)
	_shots.reset_sun()
	_visuals.set_projectile_visible(false)
	var winner: int = _round.score_hit(index)
	_visuals.hide_gorilla(index)
	var center: Vector2 = _visuals.gorilla_collision_bounds(index).get_center()
	_game.building_generator.clear_radius(center, _visuals.hit_burst_radius())
	_visuals.start_hit_burst(center)
	_round.begin_impact_pause(center, RoundController.ImpactResolution.GORILLA_HIT, winner)
	_game._update_hud()


## Removes the part of the city inside an explosion.
func clear_crater(center: Vector2) -> void:
	_game.building_generator.clear_radius(center, _game._explosion_radius)


func _hit_building(point: Vector2) -> void:
	_game.environment.building_hit()
	clear_crater(point)
	_visuals._start_impact(point)
	_visuals.set_projectile_visible(false)
	_shots.reset_sun()
	_round.begin_impact_pause(point, RoundController.ImpactResolution.MISS)
