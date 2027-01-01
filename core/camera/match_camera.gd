class_name MatchCamera
extends RefCounted

## Points the gameplay camera at what matters in a match: the active player, or the banana.
## The wind arrow sits at the bottom of the view, so it is updated after every camera move.

const GameplayCamera = preload("res://core/camera/gameplay_camera.gd")
const CAMERA_SCENE = preload("res://core/camera/gameplay_camera.tscn")

## The camera node in the world scene. Set by setup().
var camera: GameplayCamera

var _game: GameController
var _visuals: GameVisuals


## Finds the camera of the world scene, or adds one, and centers it on the first screen.
func setup(game: GameController, visuals: GameVisuals, screen: Vector2, world: Vector2) -> void:
	_game = game
	_visuals = visuals
	camera = game.world_root.get_node_or_null("GameplayCamera") as GameplayCamera
	if camera == null:
		camera = CAMERA_SCENE.instantiate() as GameplayCamera
		game.world_root.add_child(camera)
	camera.configure(screen, world)
	if camera.zooms:
		apply_zoom()
	aim(screen.x * 0.5)


## Applies the zoom from the gameplay settings and lets the scenery follow.
func apply_zoom() -> void:
	camera.apply_zoom(_game.gameplay_values().camera_zoom)
	update_wind()
	if _game.environment:
		_game.environment.update_camera_view()


## Applies the zoom only when the camera does not show the one in the settings.
func refresh_zoom() -> void:
	if is_instance_valid(camera) and camera.zooms and not camera.zoom.is_equal_approx(Vector2.ONE * _game.gameplay_values().camera_zoom):
		apply_zoom()


## Moves the camera to a point. Without target_y it stays at the middle of the screen height.
func aim(target_x: float, target_y: float = INF) -> void:
	if not is_instance_valid(camera):
		return
	camera.aim(target_x, target_y)
	update_wind()


## Moves the camera to the gorilla whose turn it is.
func focus_active_player() -> void:
	if _game.gorilla_positions.size() <= _game.active_player_index:
		return
	camera.stop_tracking()
	var position := _game.gorilla_positions[_game.active_player_index]
	aim(position.x, position.y - camera.subject_headroom)


## Follows the banana in flight, which moves away from the player who threw it.
func follow_banana(point: Vector2, shooter: int) -> void:
	var direction := 1.0 if shooter == 0 else -1.0
	camera.follow(point, direction, _visuals._banana.elapsed, _game.camera_follow_x, _game.camera_follow_y)
	update_wind()


## Redraws the wind arrow for the current camera position.
func update_wind() -> void:
	var center := camera.position + camera.offset
	var bottom := center.y + camera.half_view().y if camera.zooms else -1.0
	_visuals.wind_indicator.update_wind(_game.wind, center.x, GorillaPlacer.building_bottom(_game.building_generator), bottom)
